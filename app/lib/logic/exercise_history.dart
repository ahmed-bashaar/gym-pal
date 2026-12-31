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
/// [occurrence] picks one when that workout has the exercise more than once (heavy, then lighter sets).
List<LoggedSet>? lastSets(String exerciseId, List<Workout> workouts, {String? planId, int occurrence = 0}) {
  final sessions = history(exerciseId, workouts);
  final sessionsInPlan = sessions.where((session) => planId != null && session.$1.planId == planId);
  final lastSession = sessionsInPlan.firstOrNull ?? sessions.firstOrNull;
  if (lastSession == null) return null;

  final (lastWorkout, workoutExercise) = lastSession;
  final sameWorkout = sessions.where((session) => session.$1 == lastWorkout);
  return (sameWorkout.elementAtOrNull(occurrence)?.$2 ?? workoutExercise).logged;
}
