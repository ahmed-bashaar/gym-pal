import 'app_data.dart';
import 'day.dart';
import 'models.dart';
import 'starter_plans.dart';

/// One routine of an edited plan (see [PlanActions.savePlan]). [id] is null for a new routine.
typedef EditedRoutine = (String? id, String name, List<RoutineExercise> exercises);

/// Adding, changing and removing plans and their routines.
mixin PlanActions on AppData {
  // ---------- plans ----------

  Plan addStarter(Starter starter) {
    final planId = newId('p');
    final routineIds = <String>[];
    for (final (name, exercises) in starter.routines) {
      final routine = Routine(id: newId('r'), planId: planId, name: name, exercises: [...exercises]);
      routines[routine.id] = routine;
      routineIds.add(routine.id);
    }

    final plan = Plan(
      id: planId,
      name: uniquePlanName(starter.name),
      kit: starter.kit,
      when: starter.when,
      everyN: starter.everyN,
      weeklyAim: starter.aim,
      routineIds: routineIds,
      nextRoutineId: routineIds.first,
      createdOn: dayKey(today),
      whenChangedOn: dayKey(today),
    );
    plans.add(plan);
    changed();
    return plan;
  }

  /// An empty In order plan for "Save to a routine"; give it a routine right away
  /// (load drops plans without routines).
  Plan createPlan(String name) {
    final plan = Plan(
      id: newId('p'),
      name: uniquePlanName(name.trim()),
      kit: Kit.gym,
      when: When.inOrder,
      routineIds: [],
      nextRoutineId: '',
      createdOn: dayKey(today),
      whenChangedOn: dayKey(today),
    );
    plans.add(plan);
    changed();
    return plan;
  }

  /// [base], or "[base] 2" and so on when a plan already has that name.
  String uniquePlanName(String base, {Plan? except}) {
    if (!_isPlanNameTaken(base, except: except)) return base;
    var number = 2;
    while (_isPlanNameTaken('$base $number', except: except)) {
      number++;
    }
    return '$base $number';
  }

  /// Returns false if [name] is empty or taken by another plan.
  bool renamePlan(Plan plan, String name) {
    final newName = name.trim();
    if (newName.isEmpty || _isPlanNameTaken(newName, except: plan)) return false;
    plan.name = newName;
    changed();
    return true;
  }

  /// Applies the Plan sheet's When on Done.
  void setWhen(Plan plan, When when, {int? days, int? everyN, int? aim}) {
    assert(when != When.setDays || (days ?? 0) != 0, 'empty day mask is never saved');
    final isNewRule =
        plan.when != when || (days != null && days != plan.days) || (everyN != null && everyN != plan.everyN);

    plan.when = when;
    if (days != null) plan.days = days;
    if (everyN != null) plan.everyN = everyN;
    if (when == When.inOrder) plan.weeklyAim = aim;
    if (isNewRule) plan.whenChangedOn = dayKey(today);
    changed();
  }

  void setReminder(Plan plan, {bool? on, int? minutes}) {
    if (on != null) plan.reminderOn = on;
    if (minutes != null) plan.reminderMinutes = minutes;
    changed();
  }

  void removePlan(Plan plan) {
    plan.routineIds.forEach(routines.remove);
    plans.remove(plan);
    changed();
  }

  /// Saves a whole edited plan in one go: [name] and the [edited] routines in order.
  /// Routines of [plan] left out are deleted; if next was one of them, next moves to
  /// the following surviving routine. Returns false (and changes nothing) when
  /// the name is empty or taken, [edited] is empty, or it leaves out the
  /// routine of the workout in progress (like the Plan sheet's Delete).
  bool savePlan(Plan plan, String name, List<EditedRoutine> edited) {
    final newName = name.trim();
    if (newName.isEmpty || edited.isEmpty || _isPlanNameTaken(newName, except: plan)) return false;
    if (_leavesOutActiveRoutine(plan, edited)) return false;

    final oldIds = [...plan.routineIds];
    final newIds = <String>[];
    for (final (id, routineName, exercises) in edited) {
      final isExisting = id != null && oldIds.contains(id) && !newIds.contains(id);
      final existing = isExisting ? routines[id] : null;
      final routine = existing ?? Routine(id: newId('r'), planId: plan.id, name: 'Workout', exercises: []);
      if (routineName.trim().isNotEmpty) routine.name = routineName.trim();
      routine.exercises = _validExercises(exercises);
      routines[routine.id] = routine;
      newIds.add(routine.id);
    }

    final nextRoutineId = _nextAfterEdit(plan.nextRoutineId, oldIds: oldIds, newIds: newIds);
    oldIds.where((id) => !newIds.contains(id)).forEach(routines.remove);
    plan
      ..name = newName
      ..routineIds = newIds
      ..nextRoutineId = nextRoutineId;
    changed();
    return true;
  }

  // ---------- routines ----------

  /// "Gym workout 3", counting on past names the plan already uses.
  String newRoutineName(Plan plan) {
    final takenNames = {for (final routine in routinesOf(plan)) routine.name.toLowerCase()};
    var number = plan.routineIds.length + 1;
    while (takenNames.contains('${plan.name} workout $number'.toLowerCase())) {
      number++;
    }
    return '${plan.name} workout $number';
  }

  void renameRoutine(Routine routine, String name) {
    if (name.trim().isEmpty) return;
    routine.name = name.trim();
    changed();
  }

  /// Delete is hidden on a plan's last routine.
  void deleteRoutine(Routine routine) {
    final owner = plan(routine.planId)!;
    final routineIds = owner.routineIds;
    if (routineIds.length < 2) return;

    final index = routineIds.indexOf(routine.id);
    if (owner.nextRoutineId == routine.id) owner.nextRoutineId = routineIds[(index + 1) % routineIds.length];
    routineIds.removeAt(index);
    routines.remove(routine.id);
    changed();
  }

  /// "Save to a routine" from Finish or History: the workout joins [plan] and counts
  /// in it, unless [claim] is false (a past workout that already has a plan).
  Routine saveAsRoutine(Workout workout, Plan plan, String name, {bool claim = true}) {
    final routine = Routine(
      id: newId('r'),
      planId: plan.id,
      name: name,
      exercises: [
        for (final workoutExercise in workout.exercises)
          if (workoutExercise.logged.isNotEmpty && exercises.containsKey(workoutExercise.exerciseId))
            RoutineExercise(workoutExercise.exerciseId, sets: _clampSets(workoutExercise.logged.length)),
      ],
    );
    routines[routine.id] = routine;
    plan.routineIds.add(routine.id);
    if (plan.nextRoutineId.isEmpty) plan.nextRoutineId = routine.id; // a plan from createPlan
    if (claim) {
      workout
        ..planId = plan.id
        ..routineId = routine.id
        ..planNameSnapshot = plan.name
        ..routineNameSnapshot = name;
    }
    changed();
    return routine;
  }

  /// "Update routine" from Finish, before the [workout] is saved: the routine takes its
  /// [Workout.keptExercises], with the settings of those it already had.
  void updateRoutine(Routine routine, Workout workout) {
    routine.exercises = [
      for (final workoutExercise in workout.keptExercises) _slotAfter(workoutExercise, routine, workout),
    ];
    changed();
  }

  // ---------- helpers ----------

  /// The slot [workoutExercise] came from, or a new one for an exercise added today.
  RoutineExercise _slotAfter(WorkoutExercise workoutExercise, Routine routine, Workout workout) {
    final slot = slotIn(routine, workoutExercise.exerciseId, occurrence: occurrenceOf(workoutExercise, workout));
    return slot ?? RoutineExercise(workoutExercise.exerciseId, sets: _clampSets(workoutExercise.planned));
  }

  bool _isPlanNameTaken(String name, {Plan? except}) =>
      plans.any((plan) => plan != except && plan.name.toLowerCase() == name.toLowerCase());

  bool _leavesOutActiveRoutine(Plan plan, List<EditedRoutine> edited) {
    final activeRoutineId = active?.routineId;
    if (!plan.routineIds.contains(activeRoutineId)) return false;
    return !edited.any((routine) {
      final (id, _, _) = routine;
      return id == activeRoutineId;
    });
  }

  /// The first of [oldIds] from [nextId] on, wrapping around, that is still in the plan.
  String _nextAfterEdit(String nextId, {required List<String> oldIds, required List<String> newIds}) {
    final index = oldIds.indexOf(nextId);
    if (index < 0) return newIds.first;
    final fromNextOn = [...oldIds.skip(index), ...oldIds.take(index)];
    return fromNextOn.where(newIds.contains).firstOrNull ?? newIds.first;
  }

  /// Drops unknown exercise ids and keeps sets and reps in range.
  List<RoutineExercise> _validExercises(List<RoutineExercise> slots) => [
    for (final slot in slots)
      if (exercises.containsKey(slot.exerciseId)) _inRange(slot),
  ];

  RoutineExercise _inRange(RoutineExercise slot) {
    final repsMin = slot.repsMin.clamp(1, RoutineExercise.maxReps);
    return RoutineExercise(
      slot.exerciseId,
      sets: _clampSets(slot.sets),
      repsMin: repsMin,
      repsMax: slot.repsMax.clamp(repsMin, RoutineExercise.maxReps),
      start: slot.start,
    );
  }

  int _clampSets(int sets) => sets.clamp(1, RoutineExercise.maxSets);
}
