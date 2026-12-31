import 'dart:math';

import '../data/models.dart';
import 'best_set.dart';
import 'number_format.dart';
import 'units.dart';

/// One set: "60 kg × 8", "135 lb × 8", "12 reps", "12 reps + 10 kg", "0:45", "20:00 · 3.2 km".
String formatSet(Exercise exercise, LoggedSet loggedSet, String units) {
  final weight = loggedSet.weight ?? 0;
  final reps = loggedSet.reps ?? 0;
  final time = formatSeconds(loggedSet.seconds ?? 0);
  final distanceKm = loggedSet.distanceKm ?? 0;
  switch (exercise.type) {
    case SetType.weightReps:
      return '${formatWeightWithUnit(weight, units)} × $reps';
    case SetType.repsOnly:
      return weight > 0 ? '$reps reps + ${formatWeightWithUnit(weight, units)}' : '$reps reps';
    case SetType.hold:
      return time;
    case SetType.timeDistance:
      return distanceKm > 0 ? '$time · ${formatKg(distanceKm)} km' : time;
  }
}

/// A whole session of one exercise: "3 × 8 @ 80", "3 × 12", "3 × 0:45", "20:00 · 3.5 km".
String formatSession(Exercise exercise, WorkoutExercise session, String units) {
  final setCount = session.logged.length;
  final best = bestSet(exercise, session.logged);
  final bestTime = formatSeconds(best.seconds ?? 0);
  final distanceKm = best.distanceKm;
  switch (exercise.type) {
    case SetType.weightReps:
      final fewestReps = session.logged.map((loggedSet) => loggedSet.reps ?? 0).reduce(min);
      return '$setCount × $fewestReps @ ${formatWeight(best.weight ?? 0, units)}';
    case SetType.repsOnly:
      return '$setCount × ${best.reps ?? 0}';
    case SetType.hold:
      return '$setCount × $bestTime';
    case SetType.timeDistance:
      return distanceKm == null ? bestTime : '$bestTime · ${formatKg(distanceKm)} km';
  }
}
