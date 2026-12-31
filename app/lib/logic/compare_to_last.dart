import 'dart:math';

import '../data/models.dart';
import 'targets.dart' show topWeight;

/// How today's sets compare with the last session of the same exercise.
/// [other] covers worse and not comparable: neither is pointed out.
enum VsLast { first, better, same, other }

/// Weight × reps compares the heaviest set, then total reps; reps only total reps; holds the longest one.
VsLast compareToLast(Exercise exercise, List<LoggedSet> today, List<LoggedSet>? last) {
  if (last == null || last.isEmpty) return VsLast.first;

  final byReps = _compare(_totalReps(today), _totalReps(last));
  switch (exercise.type) {
    case SetType.weightReps:
      final byWeight = _compare(topWeight(today), topWeight(last));
      return byWeight == VsLast.same ? byReps : byWeight;
    case SetType.repsOnly:
      return byReps;
    case SetType.hold:
      return _compare(_longestSeconds(today), _longestSeconds(last));
    case SetType.timeDistance:
      return VsLast.other;
  }
}

VsLast _compare(num today, num last) {
  if (today > last) return VsLast.better;
  if (today == last) return VsLast.same;
  return VsLast.other;
}

int _totalReps(List<LoggedSet> sets) => sets.fold(0, (total, loggedSet) => total + (loggedSet.reps ?? 0));

int _longestSeconds(List<LoggedSet> sets) => sets.map((loggedSet) => loggedSet.seconds ?? 0).reduce(max);
