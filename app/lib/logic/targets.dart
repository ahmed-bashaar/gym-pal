import 'dart:math' as math;

import '../data/models.dart';
import 'exercise_history.dart';
import 'number_format.dart';
import 'units.dart';

/// Today's prefilled values for one exercise, plus the hint line.
class Target {
  final double? weight;
  final int? reps;
  final int? seconds;
  final bool firstTime;

  /// Last session's sets, "3 × 8 @ 80 kg" (null on first time).
  final String? lastText;

  /// What goes up today, "82.5 kg" or "9 reps" (null when nothing does).
  final String? upTo;

  bool get up => upTo != null;

  const Target({this.weight, this.reps, this.seconds, required this.firstTime, this.lastText, this.upTo});
}

/// What to aim for today, from the last session in the same plan, falling back to
/// the global last session. Free workouts ([planId] null) use the global one.
/// Weights stay kg, rounded to what loads in [units].
Target target(Exercise exercise, RoutineExercise slot, List<Workout> workouts, {String? planId, String units = 'kg'}) {
  final sessions = history(exercise.id, workouts);
  final sessionsInPlan = sessions.where((session) {
    final (workout, _) = session;
    return planId != null && workout.planId == planId;
  });
  final lastSession = sessionsInPlan.firstOrNull ?? sessions.firstOrNull;
  if (lastSession == null) return _firstTarget(exercise, slot, units);

  final (_, workoutExercise) = lastSession;
  final sets = workoutExercise.logged;
  return switch (exercise.type) {
    SetType.weightReps => _nextWeightTarget(exercise, slot, sets, units),
    SetType.repsOnly => _nextRepsTarget(sets),
    SetType.hold => _nextHoldTarget(slot, sets),
    SetType.timeDistance => _sameTimeTarget(sets),
  };
}

/// The working weight of a session: its heaviest set (a ramp 60, 70, 70 works at 70).
double topWeight(List<LoggedSet> sets) => sets.map((loggedSet) => loggedSet.weight ?? 0).reduce(math.max);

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
  // Judge only the working sets: a lighter warm-up or ramp set must not block progress.
  final workingSets = sets.where((loggedSet) => (loggedSet.weight ?? 0) >= lastWeight).toList();
  final fewestReps = _fewestReps(workingSets);
  final lastText = '${workingSets.length} × $fewestReps @ ${formatWeightWithUnit(lastWeight, units)}';

  final reachedTop = workingSets.length >= slot.sets && fewestReps >= slot.repsMax;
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

  final reps = (fewestReps + 1).clamp(slot.repsMin, slot.repsMax);
  return Target(
    weight: roundToLoadable(lastWeight, units, exercise.increment, down: true),
    reps: reps,
    firstTime: false,
    lastText: lastText,
    upTo: reps > fewestReps ? '$reps reps' : null,
  );
}

Target _nextRepsTarget(List<LoggedSet> sets) {
  final fewestReps = _fewestReps(sets);
  final reps = fewestReps + 1;
  return Target(reps: reps, firstTime: false, lastText: '${sets.length} × $fewestReps', upTo: '$reps reps');
}

Target _nextHoldTarget(RoutineExercise slot, List<LoggedSet> sets) {
  const secondsStep = 5;
  final shortest = sets.map((loggedSet) => loggedSet.seconds ?? 0).reduce(math.min);
  final heldEverySet = sets.length >= slot.sets && shortest >= (sets.first.seconds ?? 0);
  final seconds = heldEverySet ? shortest + secondsStep : shortest;
  return Target(
    seconds: seconds,
    firstTime: false,
    lastText: '${sets.length} × ${formatSeconds(shortest)}',
    upTo: heldEverySet ? formatSeconds(seconds) : null,
  );
}

Target _sameTimeTarget(List<LoggedSet> sets) {
  final seconds = sets.first.seconds;
  return Target(seconds: seconds, firstTime: false, lastText: formatSeconds(seconds ?? 0));
}

int _fewestReps(List<LoggedSet> sets) => sets.map((loggedSet) => loggedSet.reps ?? 0).reduce(math.min);
