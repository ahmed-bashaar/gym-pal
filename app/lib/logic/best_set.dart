import '../data/models.dart';

/// The set to beat: the first of the best ones in [sets], which must not be empty.
LoggedSet bestSet(Exercise exercise, Iterable<LoggedSet> sets) =>
    sets.reduce((best, candidate) => compareSets(exercise, candidate, best) > 0 ? candidate : best);

/// Positive when [a] is the better set: weight first, then reps; reps-only by reps; holds by time;
/// cardio by distance, then the shorter time over it, or the longer one without a distance.
int compareSets(Exercise exercise, LoggedSet a, LoggedSet b) {
  switch (exercise.type) {
    case SetType.weightReps:
      final byWeight = (a.weight ?? 0).compareTo(b.weight ?? 0);
      return byWeight != 0 ? byWeight : _compareReps(a, b);
    case SetType.repsOnly:
      return _compareReps(a, b);
    case SetType.hold:
      return _compareSeconds(a, b);
    case SetType.timeDistance:
      final distanceKm = a.distanceKm ?? 0;
      final byDistance = distanceKm.compareTo(b.distanceKm ?? 0);
      if (byDistance != 0) return byDistance;
      return distanceKm > 0 ? -_compareSeconds(a, b) : _compareSeconds(a, b);
  }
}

int _compareSeconds(LoggedSet a, LoggedSet b) => (a.seconds ?? 0).compareTo(b.seconds ?? 0);

int _compareReps(LoggedSet a, LoggedSet b) => (a.reps ?? 0).compareTo(b.reps ?? 0);
