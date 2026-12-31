import '../data/models.dart';
import 'exercise_history.dart';

/// Whether [loggedSet] beats every set in [workouts]: heaviest weight, then most
/// reps at it; reps-only by reps; holds by seconds. [current] adds the other
/// sets of a workout in progress.
bool isPr(Exercise exercise, LoggedSet loggedSet, List<Workout> workouts, {Workout? current}) {
  final pastSets = <LoggedSet>[
    for (final (_, workoutExercise) in history(exercise.id, workouts)) ...workoutExercise.logged,
    if (current != null)
      for (final workoutExercise in current.exercises)
        if (workoutExercise.exerciseId == exercise.id)
          ...workoutExercise.logged.where((other) => !identical(other, loggedSet)),
  ];
  if (pastSets.isEmpty) return false; // no PR on the first-ever log

  final weight = loggedSet.weight ?? 0;
  final reps = loggedSet.reps ?? 0;
  final seconds = loggedSet.seconds ?? 0;
  switch (exercise.type) {
    case SetType.weightReps:
      return pastSets.every((past) {
        final pastWeight = past.weight ?? 0;
        return pastWeight < weight || (pastWeight == weight && (past.reps ?? 0) < reps);
      });
    case SetType.repsOnly:
      return pastSets.every((past) => (past.reps ?? 0) < reps);
    case SetType.hold:
      return pastSets.every((past) => (past.seconds ?? 0) < seconds);
    case SetType.timeDistance:
      return false;
  }
}

/// Sets every pr mark of [exercise] again after its sets in [changed] changed.
/// A set's pr means "best ever when it was logged", so for a finished workout
/// (History edits, delete, undo) every later one is marked again, then the
/// [active] one. [finished] is in save order.
void remarkPrs(
  Exercise exercise, {
  required Workout changed,
  required List<Workout> finished,
  required Workout? active,
}) {
  /// Equal start times go by save order.
  bool startedBefore(Workout a, Workout b) {
    if (a.startedAt == b.startedAt) return finished.indexOf(a) < finished.indexOf(b);
    return a.startedAt.isBefore(b.startedAt);
  }

  final affected = <Workout>[];
  if (changed != active) {
    affected.addAll(finished.where((workout) => !workout.startedAt.isBefore(changed.startedAt)));
    affected.sort((a, b) => startedBefore(a, b) ? -1 : 1);
  }
  if (active != null) affected.add(active);

  for (final workout in affected) {
    final earlier = [
      for (final other in finished)
        if (other != workout && (workout == active || startedBefore(other, workout))) other,
    ];
    _markBestSet(exercise, workout, earlier);
  }
}

/// Only the best set of [exercise] in [workout] keeps pr, and only if it beats every [earlier] workout.
void _markBestSet(Exercise exercise, Workout workout, List<Workout> earlier) {
  final sets = [
    for (final workoutExercise in workout.exercises)
      if (workoutExercise.exerciseId == exercise.id) ...workoutExercise.logged,
  ];
  if (sets.isEmpty) return;

  for (final loggedSet in sets) {
    loggedSet.pr = false;
  }
  // The first set wins a tie.
  final best = sets.reduce((a, b) => _score(exercise.type, b) > _score(exercise.type, a) ? b : a);
  best.pr = isPr(exercise, best, earlier);
}

/// Orders sets like [isPr]: weight, then reps.
num _score(SetType type, LoggedSet loggedSet) {
  const weightFactor = 100000; // more than any rep count
  return switch (type) {
    SetType.weightReps => (loggedSet.weight ?? 0) * weightFactor + (loggedSet.reps ?? 0),
    SetType.repsOnly => loggedSet.reps ?? 0,
    SetType.hold => loggedSet.seconds ?? 0,
    SetType.timeDistance => 0,
  };
}
