import '../data/models.dart';

/// One exercise as it was logged in a finished workout.
typedef LoggedExercise = (Workout workout, WorkoutExercise workoutExercise);

/// Finished workouts, newest first, that logged [exerciseId].
List<LoggedExercise> history(String exerciseId, List<Workout> workouts) {
  final entries = <LoggedExercise>[];
  for (final workout in workouts) {
    if (workout.finishedAt == null) continue;
    for (final workoutExercise in workout.exercises) {
      final isLogged = workoutExercise.exerciseId == exerciseId && workoutExercise.logged.isNotEmpty;
      if (isLogged) entries.add((workout, workoutExercise));
    }
  }
  entries.sort((a, b) {
    final (workoutA, _) = a;
    final (workoutB, _) = b;
    return workoutB.startedAt.compareTo(workoutA.startedAt);
  });
  return entries;
}
