import '../logic/personal_records.dart';
import '../logic/schedule.dart';
import '../logic/targets.dart';
import 'app_data.dart';
import 'day.dart';
import 'exercise_setup.dart';
import 'models.dart';

/// The workout in progress, from start to finish, and changes to finished ones.
mixin WorkoutActions on AppData, ExerciseSetup {
  // ---------- start and finish ----------

  /// [repeat]: Repeat from History, which never moves the rotation.
  Workout startWorkout({Plan? plan, Routine? routine, bool repeat = false}) {
    assert(active == null, 'only one workout at a time');
    final workout = Workout(
      id: newId('w'),
      planId: plan?.id,
      routineId: routine?.id,
      planNameSnapshot: plan?.name,
      routineNameSnapshot: routine?.name ?? 'Free workout',
      localDate: dayKey(today),
      startedAt: now,
      repeat: repeat,
      exercises: [
        for (final slot in routine?.exercises ?? const <RoutineExercise>[])
          WorkoutExercise(slot.exerciseId, planned: slot.sets),
      ],
    );
    active = workout;
    changed();
    return workout;
  }

  /// Saves the active workout. A workout with 0 logged sets is dropped.
  Workout? finishActive() {
    final workout = active;
    if (workout == null) return null;
    active = null;
    if (!workout.counts) {
      changed();
      return null;
    }

    workout.finishedAt = now;
    workout.exercises.removeWhere((workoutExercise) => workoutExercise.logged.isEmpty);
    workouts.add(workout);
    final trainedPlan = plan(workout.planId);
    if (trainedPlan != null) advanceRotation(trainedPlan, workout);
    changed();
    return workout;
  }

  /// "Not this one?" and Discard: drops the workout, changes nothing.
  void dropActive() {
    active = null;
    changed();
  }

  // ---------- targets ----------

  Target targetFor(String exerciseId, {RoutineExercise? slot, String? planId}) =>
      target(exercise(exerciseId), slot ?? RoutineExercise(exerciseId), workouts, planId: planId, units: units);

  Target activeTarget(WorkoutExercise workoutExercise) {
    final exerciseId = workoutExercise.exerciseId;
    return targetFor(exerciseId, slot: slotFor(active!, exerciseId), planId: active!.planId);
  }

  /// Routine slot for an exercise in the active workout (rep range, start weight).
  RoutineExercise slotFor(Workout workout, String exerciseId) {
    final slots = routines[workout.routineId]?.exercises ?? const <RoutineExercise>[];
    return slots.where((slot) => slot.exerciseId == exerciseId).firstOrNull ?? RoutineExercise(exerciseId);
  }

  // ---------- sets ----------

  /// Logs a set and returns it (pr is set).
  LoggedSet logSet(WorkoutExercise workoutExercise, LoggedSet loggedSet) {
    workoutExercise.logged.add(loggedSet);
    _remarkPrs(workoutExercise.exerciseId, active!);
    changed();
    return loggedSet;
  }

  /// [inWorkout]: the finished workout holding [loggedSet] (History edits); defaults to the active one.
  void editSet(
    WorkoutExercise workoutExercise,
    LoggedSet loggedSet, {
    double? weight,
    int? reps,
    int? seconds,
    Workout? inWorkout,
  }) {
    if (weight != null) loggedSet.weight = weight;
    if (reps != null) loggedSet.reps = reps;
    if (seconds != null) loggedSet.seconds = seconds;
    _remarkPrs(workoutExercise.exerciseId, (inWorkout ?? active)!);
    changed();
  }

  /// [inWorkout] as for [editSet].
  void deleteSet(WorkoutExercise workoutExercise, LoggedSet loggedSet, {Workout? inWorkout}) {
    workoutExercise.logged.remove(loggedSet); // the planned count stays, so the set re-opens
    loggedSet.pr = false;
    _remarkPrs(workoutExercise.exerciseId, (inWorkout ?? active)!);
    changed();
  }

  void addSet(WorkoutExercise workoutExercise) {
    workoutExercise.planned++;
    changed();
  }

  // ---------- exercises of the active workout ----------

  void addExercises(List<String> exerciseIds) {
    for (final id in exerciseIds) {
      active!.exercises.add(WorkoutExercise(id, planned: 3));
    }
    changed();
  }

  void skipExercise(WorkoutExercise workoutExercise) {
    workoutExercise.skipped = true;
    changed();
  }

  /// Replaces [workoutExercise] in the active workout with [newExerciseId] (same
  /// planned sets), and with [always] also in its routine. Only before a set is
  /// logged; returns false otherwise.
  bool swapExercise(WorkoutExercise workoutExercise, String newExerciseId, {bool always = false}) {
    final workout = active;
    if (workout == null || workoutExercise.logged.isNotEmpty) return false;
    final index = workout.exercises.indexOf(workoutExercise);
    if (index < 0) return false;

    workout.exercises[index] = WorkoutExercise(newExerciseId, planned: workoutExercise.planned);
    final routine = routines[workout.routineId];
    if (always && routine != null) _swapInRoutine(routine, workoutExercise.exerciseId, newExerciseId);
    changed();
    return true;
  }

  void _swapInRoutine(Routine routine, String oldExerciseId, String newExerciseId) {
    final index = routine.exercises.indexWhere((slot) => slot.exerciseId == oldExerciseId);
    if (index < 0) return;
    final oldSlot = routine.exercises[index];
    // The start weight belonged to the old exercise, so it is not carried over.
    routine.exercises[index] = RoutineExercise(
      newExerciseId,
      sets: oldSlot.sets,
      repsMin: oldSlot.repsMin,
      repsMax: oldSlot.repsMax,
    );
  }

  // ---------- finished workouts ----------

  /// Deletes a finished workout; returns it for Undo. Never moves the rotation.
  Workout deleteWorkout(Workout workout) {
    workouts.remove(workout);
    _remarkAllPrs(workout);
    changed();
    return workout;
  }

  void restoreWorkout(Workout workout) {
    workouts.add(workout);
    _remarkAllPrs(workout);
    changed();
  }

  void _remarkAllPrs(Workout workout) {
    final exerciseIds = {for (final workoutExercise in workout.exercises) workoutExercise.exerciseId};
    for (final id in exerciseIds) {
      _remarkPrs(id, workout);
    }
  }

  void _remarkPrs(String exerciseId, Workout workout) =>
      remarkPrs(exercise(exerciseId), changed: workout, finished: workouts, active: active);
}
