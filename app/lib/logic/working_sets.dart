import 'dart:math';

import '../data/models.dart';

/// The working weight of a session: its heaviest set (a ramp 60, 70, 70 works at 70).
double topWeight(Iterable<LoggedSet> sets) => sets.map((loggedSet) => loggedSet.weight ?? 0).reduce(max);

/// The sets at the working weight. Progress is judged by these: a lighter warm-up or ramp set must not block it.
List<LoggedSet> workingSets(List<LoggedSet> sets) {
  final workingWeight = topWeight(sets);
  return sets.where((loggedSet) => (loggedSet.weight ?? 0) >= workingWeight).toList();
}

int fewestReps(Iterable<LoggedSet> sets) => sets.map((loggedSet) => loggedSet.reps ?? 0).reduce(min);

int shortestSeconds(Iterable<LoggedSet> sets) => sets.map((loggedSet) => loggedSet.seconds ?? 0).reduce(min);
