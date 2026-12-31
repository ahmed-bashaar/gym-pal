import 'package:flutter/foundation.dart';

import '../logic/builder_answers.dart';
import '../logic/routine_slots.dart';
import '../logic/schedule.dart';
import 'day.dart';
import 'exercise_library.dart';
import 'models.dart';

/// Everything Gym Pal knows, with the lookups over it. The mixins next to this
/// file add the actions that change it; AppState (store.dart) adds saving.
abstract class AppData extends ChangeNotifier {
  AppData({required this.units, DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  /// The library plus the user's custom exercises, by id.
  final Map<String, Exercise> exercises = {for (final exercise in library) exercise.id: exercise};
  final List<Plan> plans = [];
  final Map<String, Routine> routines = {};

  /// Finished workouts.
  final List<Workout> workouts = [];

  /// The workout in progress.
  Workout? active;

  /// Exercise detail settings per exercise id: 'restSec', the bar per unit
  /// 'barKg_kg' / 'barKg_lb' (in kg) and the weight step per unit, 'inc_kg' /
  /// 'inc_lb' (in that unit), so a 2.5 kg step never turns into 5.5 lb. Read
  /// through ExerciseSetup.exercise.
  final Map<String, Map<String, num>> overrides = {};

  /// Settings › Default rest, seconds per category ('big', 'small', 'bodyweight').
  /// Only categories the user changed are stored; others keep each exercise's own rest.
  final Map<String, int> defaultRest = {};

  /// Theme choice: 'system', 'light' or 'dark' (ThemeMode names).
  String theme = 'system';

  /// Rest-over alert: 'vibrate', 'sound' or 'both'.
  String restAlert = 'both';

  /// Keep the screen awake during workouts.
  bool keepScreenOn = true;

  /// 'kg' or 'lb'. Stored values stay kg; this only picks the display unit.
  String units;

  /// Day of the last file backup, "yyyy-mm-dd".
  String? lastBackupOn;

  /// The plan builder's last answers, to prefill it next time.
  BuilderAnswers builderAnswers = BuilderAnswers.defaults;

  /// Locale's first weekday as a mask index (Mon = 0, Sun = 6). Not saved.
  int weekFirstDay = 0;

  DateTime get now => _clock();
  DateTime get today => dayOf(now);

  /// Tells the widgets and saves. Every action ends with it.
  @protected
  void changed();

  int _createdIdCount = 0;

  /// A new unique id; [prefix] says what it is for ('p' plan, 'r' routine, 'w' workout, 'x' exercise).
  @protected
  String newId(String prefix) {
    final time = now.microsecondsSinceEpoch.toRadixString(36);
    final count = _createdIdCount.toRadixString(36);
    _createdIdCount++;
    return '$prefix$time$count';
  }

  // ---------- lookups ----------

  Plan? plan(String? id) => id == null ? null : plans.where((plan) => plan.id == id).firstOrNull;
  List<Routine> routinesOf(Plan plan) => [for (final id in plan.routineIds) routines[id]!];
  Routine nextRoutine(Plan plan) => routines[plan.nextRoutineId]!;

  /// Which of the workout's entries of the same exercise this one is: 0 for the first.
  /// A routine can hold an exercise twice (heavy, then lighter sets).
  int occurrenceOf(WorkoutExercise workoutExercise, Workout workout) =>
      workoutExercise.occurrence ??
      workout.exercises
          .where((other) => other.exerciseId == workoutExercise.exerciseId)
          .toList()
          .indexOf(workoutExercise);

  /// The routine slot for the given occurrence of an exercise, else its first one. Null when it has none.
  RoutineExercise? slotIn(Routine? routine, String exerciseId, {int occurrence = 0}) {
    final slots = routine?.exercises.where((slot) => slot.exerciseId == exerciseId) ?? const <RoutineExercise>[];
    return slots.elementAtOrNull(occurrence) ?? slots.firstOrNull;
  }

  PlanStatus status(Plan plan) => planStatus(plan, workouts, today, weekFirstDay: weekFirstDay);

  /// "Next: Sun · Pull day"
  String nextLineFor(Plan plan) => nextLine(plan, status(plan), today, nextRoutine(plan).name);

  /// Latest finished workout of this plan today (for the done state).
  Workout? doneTodayWorkout(Plan plan) {
    final todayKey = dayKey(today);
    Workout? latest;
    for (final workout in workouts) {
      // A later day (the clock moved back) counts as today, as in planStatus.
      final isToday = workout.localDate.compareTo(todayKey) >= 0;
      final isDoneToday = workout.planId == plan.id && workout.counts && isToday;
      if (!isDoneToday) continue;
      if (latest == null || workout.startedAt.isAfter(latest.startedAt)) latest = workout;
    }
    return latest;
  }

  /// Approximate minutes for a routine.
  int estimateMinutes(Routine routine) {
    var minutes = 0.0;
    for (final slot in routine.exercises) {
      minutes += slot.sets * _minutesPerSet(slot);
    }
    return minutes.round().clamp(5, 180);
  }

  double _minutesPerSet(RoutineExercise slot) {
    const strengthSetMinutes = 2.5; // including rest
    final isCardio = exercises[slot.exerciseId]?.type == SetType.timeDistance;
    return isCardio ? (slot.start ?? defaultCardioSeconds) / 60 : strengthSetMinutes;
  }
}
