import '../data/models.dart';

/// Nothing left to log: every planned set is logged, or the exercise is skipped.
bool isExerciseDone(WorkoutExercise workoutExercise) => workoutExercise.skipped || hasLoggedAllSets(workoutExercise);

bool hasLoggedAllSets(WorkoutExercise workoutExercise) => workoutExercise.logged.length >= workoutExercise.planned;

/// Index of the next unfinished exercise after [currentIndex], wrapping round; null when all are done.
int? nextOpenExerciseIndex(Workout workout, int currentIndex) {
  final exerciseCount = workout.exercises.length;
  for (var step = 1; step <= exerciseCount; step++) {
    final index = (currentIndex + step) % exerciseCount;
    if (!isExerciseDone(workout.exercises[index])) return index;
  }
  return null;
}
