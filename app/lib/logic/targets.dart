import '../data/models.dart';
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

/// "82.5", "20", "1.25": at most two decimals, no trailing zeros.
String formatKg(double kg) => kg.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');

/// The working weight of a session: its heaviest set (a ramp 60, 70, 70 works at 70).
double topWeight(List<LoggedSet> sets) => sets.map((s) => s.weight ?? 0).reduce((a, b) => a > b ? a : b);

String formatSeconds(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

/// Finished workouts, newest first, that logged [exerciseId].
List<(Workout, WorkoutExercise)> history(String exerciseId, List<Workout> ws) {
  final out = <(Workout, WorkoutExercise)>[];
  for (final w in ws) {
    if (w.finishedAt == null) continue;
    for (final e in w.exercises) {
      if (e.exerciseId == exerciseId && e.logged.isNotEmpty) out.add((w, e));
    }
  }
  out.sort((a, b) => b.$1.startedAt.compareTo(a.$1.startedAt));
  return out;
}

/// target(exercise, planId?): last session in the same plan, falling back to
/// the global last session. Free workouts (planId null) use the global one.
/// Weights stay kg, rounded to what loads in [units].
Target target(Exercise ex, RoutineExercise slot, List<Workout> ws, {String? planId, String units = 'kg'}) {
  final h = history(ex.id, ws);
  final inPlan = planId == null ? null : h.where((x) => x.$1.planId == planId).firstOrNull;
  final last = inPlan ?? h.firstOrNull;
  if (last == null) {
    switch (ex.type) {
      case SetType.hold:
        return Target(seconds: (slot.start ?? 30).round(), firstTime: true);
      case SetType.repsOnly:
        return Target(reps: slot.repsMin, firstTime: true);
      case SetType.timeDistance:
        return Target(seconds: (slot.start ?? 600).round(), firstTime: true);
      case SetType.weightReps:
        return Target(
          weight: roundToLoadable(slot.start ?? ex.barKg ?? 10, units, ex.increment),
          reps: slot.repsMax,
          firstTime: true,
        );
    }
  }
  final sets = last.$2.logged;
  final top = sets.first;
  switch (ex.type) {
    case SetType.hold:
      final s = sets.map((x) => x.seconds ?? 0).reduce((a, b) => a < b ? a : b);
      final allHit = sets.length >= slot.sets && s >= (top.seconds ?? 0);
      final next = allHit ? s + 5 : s;
      return Target(
        seconds: next,
        firstTime: false,
        lastText: '${sets.length} × ${formatSeconds(s)}',
        upTo: next > s ? formatSeconds(next) : null,
      );
    case SetType.repsOnly:
      final r = sets.map((x) => x.reps ?? 0).reduce((a, b) => a < b ? a : b);
      return Target(reps: r + 1, firstTime: false, lastText: '${sets.length} × $r', upTo: '${r + 1} reps');
    case SetType.timeDistance:
      return Target(seconds: top.seconds, firstTime: false, lastText: formatSeconds(top.seconds ?? 0));
    case SetType.weightReps:
      // One rule: every set at the top of the range → +1 increment; else aim +1 rep.
      final w = topWeight(sets);
      // Judge only the working sets: a lighter warm-up or ramp set must not block progress.
      final work = sets.where((x) => (x.weight ?? 0) >= w).toList();
      final minReps = work.map((x) => x.reps ?? 0).reduce((a, b) => a < b ? a : b);
      final allTop = work.length >= slot.sets && work.every((x) => (x.reps ?? 0) >= slot.repsMax);
      final lastText = '${work.length} × $minReps @ ${formatWeightWithUnit(w, units)}';
      if (allTop) {
        final heavier = roundToLoadable(w + ex.increment, units, ex.increment);
        return Target(
          weight: heavier,
          reps: slot.repsMin,
          firstTime: false,
          lastText: lastText,
          upTo: formatWeightWithUnit(heavier, units),
        );
      }
      final reps = (minReps + 1).clamp(slot.repsMin, slot.repsMax);
      return Target(
        weight: roundToLoadable(w, units, ex.increment, down: true),
        reps: reps,
        firstTime: false,
        lastText: lastText,
        upTo: reps > minReps ? '$reps reps' : null,
      );
  }
}

/// Global best "score" for PR detection: heaviest weight, then most reps at it;
/// reps-only by reps; holds by seconds.
bool isPr(Exercise ex, LoggedSet s, List<Workout> ws, {Workout? current}) {
  final past = <LoggedSet>[
    for (final (_, e) in history(ex.id, ws)) ...e.logged,
    if (current != null)
      for (final e in current.exercises)
        if (e.exerciseId == ex.id) ...e.logged.where((x) => !identical(x, s)),
  ];
  if (past.isEmpty) return false; // no PR on the first-ever log
  switch (ex.type) {
    case SetType.weightReps:
      final w = s.weight ?? 0;
      final r = s.reps ?? 0;
      return past.every((p) => (p.weight ?? 0) < w || ((p.weight ?? 0) == w && (p.reps ?? 0) < r));
    case SetType.repsOnly:
      return past.every((p) => (p.reps ?? 0) < (s.reps ?? 0));
    case SetType.hold:
      return past.every((p) => (p.seconds ?? 0) < (s.seconds ?? 0));
    case SetType.timeDistance:
      return false;
  }
}
