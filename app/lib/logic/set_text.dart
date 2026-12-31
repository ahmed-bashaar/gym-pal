import '../data/models.dart';
import 'best_set.dart';
import 'number_format.dart';
import 'units.dart';
import 'working_sets.dart';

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

/// The working sets of a session: "3 × 8 @ 80", "3 × 12", "3 × 10 + 10 kg", "3 × 0:45", "20:00 · 3.5 km".
/// [sets] must not be empty.
String formatSets(Exercise exercise, List<LoggedSet> sets, String units, {bool showsUnit = true}) {
  final working = workingSets(sets);
  final count = working.length;
  final weight = topWeight(sets);
  switch (exercise.type) {
    case SetType.weightReps:
      final weightText = showsUnit ? formatWeightWithUnit(weight, units) : formatWeight(weight, units);
      return '$count × ${fewestReps(working)} @ $weightText';
    case SetType.repsOnly:
      final addedWeight = weight > 0 ? ' + ${formatWeightWithUnit(weight, units)}' : '';
      return '$count × ${fewestReps(working)}$addedWeight';
    case SetType.hold:
      return '${sets.length} × ${formatSeconds(shortestSeconds(sets))}';
    case SetType.timeDistance:
      return formatSet(exercise, bestSet(exercise, sets), units);
  }
}
