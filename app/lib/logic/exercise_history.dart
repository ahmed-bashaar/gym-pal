import '../data/models.dart';

/// One exercise as it was logged in a finished workout.
typedef LoggedExercise = (Workout workout, WorkoutExercise workoutExercise);

/// Finished workouts, newest first, that logged [exerciseId].
List<LoggedExercise> history(String exerciseId, List<Workout> workouts) {
  final newestFirst = workouts.where((workout) => workout.finishedAt != null).toList()
    ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
  return [
    for (final workout in newestFirst)
      for (final workoutExercise in workout.exercises)
        if (workoutExercise.exerciseId == exerciseId && workoutExercise.logged.isNotEmpty) (workout, workoutExercise),
  ];
}

/// The sets [exerciseId] had in the last workout of [planId], else in the last one anywhere.
/// [occurrence] picks one where workouts have the exercise more than once (heavy, then lighter sets): its own
/// last sets, however long ago, before those of another one.
List<LoggedSet>? lastSets(String exerciseId, List<Workout> workouts, {String? planId, int occurrence = 0}) {
  final sessions = history(exerciseId, workouts);
  final sessionsInPlan = sessions.where((session) => planId != null && session.$1.planId == planId).toList();
  final candidates = sessionsInPlan.isEmpty ? sessions : sessionsInPlan;

  final own = candidates.where((session) => _occurrenceOf(session, sessions) == occurrence).firstOrNull;
  return (own ?? candidates.firstOrNull)?.$2.logged;
}

/// The one noted when [session] was done, else its place among the [sessions] of the same workout.
int _occurrenceOf(LoggedExercise session, List<LoggedExercise> sessions) {
  final (workout, workoutExercise) = session;
  final sameWorkout = [
    for (final (otherWorkout, other) in sessions)
      if (otherWorkout == workout) other,
  ];
  return workoutExercise.occurrence ?? sameWorkout.indexOf(workoutExercise);
}
