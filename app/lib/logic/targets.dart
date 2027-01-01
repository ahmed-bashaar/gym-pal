import '../data/models.dart';
import 'exercise_history.dart';
import 'number_format.dart';
import 'set_text.dart';
import 'units.dart';
import 'working_sets.dart';

/// Today's prefilled values for one exercise, plus the hint line.
class Target {
  final double? weight;
  final int? reps;
  final int? seconds;
  final double? distanceKm;
  final bool firstTime;

  /// Last session's sets, "3 × 8 @ 80 kg" (null on first time).
  final String? lastText;

  /// What goes up today, "82.5 kg" or "9 reps" (null when nothing does).
  final String? upTo;

  bool get up => upTo != null;

  const Target({
    this.weight,
    this.reps,
    this.seconds,
    this.distanceKm,
    required this.firstTime,
    this.lastText,
    this.upTo,
  });
}

/// What to aim for today, from the last session in the same plan, falling back to
/// the global last session. One-time workouts ([planId] null) use the global one.
/// [occurrence] as in [lastSets]. Weights stay kg, rounded to what loads in [units].
Target target(
  Exercise exercise,
  RoutineExercise slot,
  List<Workout> workouts, {
  String? planId,
  int occurrence = 0,
  String units = 'kg',
}) {
  final sets = lastSets(exercise.id, workouts, planId: planId, occurrence: occurrence);
  if (sets == null) return _firstTarget(exercise, slot, units);

  return switch (exercise.type) {
    SetType.weightReps => _nextWeightTarget(exercise, slot, sets, units),
    SetType.repsOnly => _nextRepsTarget(exercise, sets, units),
    SetType.hold => _nextHoldTarget(exercise, slot, sets, units),
    SetType.timeDistance => _sameCardioTarget(exercise, sets, units),
  };
}

const _firstHoldSeconds = 30;
const _firstCardioSeconds = 600;
const _firstWeightKg = 10.0;

Target _firstTarget(Exercise exercise, RoutineExercise slot, String units) {
  switch (exercise.type) {
    case SetType.weightReps:
      final startKg = slot.start ?? exercise.barKg ?? _firstWeightKg;
      return Target(weight: roundToLoadable(startKg, units, exercise.increment), reps: slot.repsMax, firstTime: true);
    case SetType.repsOnly:
      return Target(reps: slot.repsMin, firstTime: true);
    case SetType.hold:
      return Target(seconds: (slot.start ?? _firstHoldSeconds).round(), firstTime: true);
    case SetType.timeDistance:
      return Target(seconds: (slot.start ?? _firstCardioSeconds).round(), firstTime: true);
  }
}

/// One rule: every set at the top of the rep range → one increment more weight; else aim for one more rep.
Target _nextWeightTarget(Exercise exercise, RoutineExercise slot, List<LoggedSet> sets, String units) {
  final lastWeight = topWeight(sets);
  final working = workingSets(sets);
  final lastReps = fewestReps(working);
  final lastText = formatSets(exercise, sets, units);

  final reachedTop = working.length >= slot.sets && lastReps >= slot.repsMax;
  if (reachedTop) {
    final heavier = roundToLoadable(lastWeight + exercise.increment, units, exercise.increment);
    return Target(
      weight: heavier,
      reps: slot.repsMin,
      firstTime: false,
      lastText: lastText,
      upTo: formatWeightWithUnit(heavier, units),
    );
  }

  final reps = (lastReps + 1).clamp(slot.repsMin, slot.repsMax);
  return Target(
    weight: roundToLoadable(lastWeight, units, exercise.increment, down: true),
    reps: reps,
    firstTime: false,
    lastText: lastText,
    upTo: reps > lastReps ? '$reps reps' : null,
  );
}

/// One more rep with the same added weight.
Target _nextRepsTarget(Exercise exercise, List<LoggedSet> sets, String units) {
  final addedKg = topWeight(sets);
  final reps = fewestReps(workingSets(sets)) + 1;
  return Target(
    weight: addedKg > 0 ? addedKg : null,
    reps: reps,
    firstTime: false,
    lastText: formatSets(exercise, sets, units),
    upTo: '$reps reps',
  );
}

Target _nextHoldTarget(Exercise exercise, RoutineExercise slot, List<LoggedSet> sets, String units) {
  const secondsStep = 5;
  final shortest = shortestSeconds(sets);
  final heldEverySet = sets.length >= slot.sets && shortest >= (sets.first.seconds ?? 0);
  final seconds = heldEverySet ? shortest + secondsStep : shortest;
  return Target(
    seconds: seconds,
    firstTime: false,
    lastText: formatSets(exercise, sets, units),
    upTo: heldEverySet ? formatSeconds(seconds) : null,
  );
}

Target _sameCardioTarget(Exercise exercise, List<LoggedSet> sets, String units) {
  final lastSet = sets.first;
  return Target(
    seconds: lastSet.seconds,
    distanceKm: lastSet.distanceKm,
    firstTime: false,
    lastText: formatSet(exercise, lastSet, units),
  );
}
