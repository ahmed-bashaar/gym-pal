import '../data/builder_exercises.dart';

/// What one training day works: movement patterns in order, compounds first.
/// A session takes as many as fit its length.
enum DayKind {
  fullBodyA([
    Move.squat,
    Move.horizontalPush,
    Move.horizontalPull,
    Move.hinge,
    Move.shoulderIso,
    Move.triceps,
    Move.core,
  ]),
  fullBodyB([Move.hinge, Move.verticalPush, Move.verticalPull, Move.lunge, Move.biceps, Move.legIso, Move.core]),
  fullBodyC([Move.lunge, Move.horizontalPush, Move.verticalPull, Move.squat, Move.chestIso, Move.biceps, Move.core]),
  upperA([
    Move.horizontalPush,
    Move.horizontalPull,
    Move.verticalPush,
    Move.verticalPull,
    Move.shoulderIso,
    Move.triceps,
    Move.biceps,
  ]),
  upperB([
    Move.verticalPush,
    Move.verticalPull,
    Move.horizontalPush,
    Move.horizontalPull,
    Move.chestIso,
    Move.biceps,
    Move.triceps,
  ]),
  lowerA([Move.squat, Move.hinge, Move.lunge, Move.legIso, Move.calves, Move.core, Move.core]),
  lowerB([Move.hinge, Move.squat, Move.lunge, Move.legIso, Move.calves, Move.core, Move.core]),
  push([
    Move.horizontalPush,
    Move.verticalPush,
    Move.horizontalPush,
    Move.chestIso,
    Move.shoulderIso,
    Move.triceps,
    Move.triceps,
  ]),
  pull([
    Move.verticalPull,
    Move.horizontalPull,
    Move.horizontalPull,
    Move.verticalPull,
    Move.rearShoulder,
    Move.biceps,
    Move.biceps,
  ]),
  legs([Move.squat, Move.hinge, Move.lunge, Move.legIso, Move.legIso, Move.calves, Move.core]);

  final List<Move> moves;
  const DayKind(this.moves);

  bool get isFullBody => const {fullBodyA, fullBodyB, fullBodyC}.contains(this);
}

/// One routine of a [Split].
class SplitDay {
  final String name;
  final DayKind kind;

  /// Picks a different alternative per pattern, so A and B routines differ when they can.
  final int variant;

  const SplitDay(this.name, this.kind, {this.variant = 0});
}

/// How a week's work is divided over its routines.
class Split {
  final String name;
  final List<SplitDay> days;

  const Split(this.name, this.days);
}

/// The splits to try for [dayCount] (2 to 6) days a week, preferred first.
List<Split> splitsFor(int dayCount) => [
  _preferredSplits[dayCount]!,
  ?_thinGearSplits[dayCount],
  if (dayCount > 3) _fullBodySplit(dayCount),
];

const _preferredSplits = <int, Split>{
  2: Split('Full body', [
    SplitDay('Full body A', DayKind.fullBodyA),
    SplitDay('Full body B', DayKind.fullBodyB, variant: 1),
  ]),
  3: Split('Full body', [
    SplitDay('Full body A', DayKind.fullBodyA),
    SplitDay('Full body B', DayKind.fullBodyB, variant: 1),
    SplitDay('Full body C', DayKind.fullBodyC, variant: 2),
  ]),
  4: Split('Upper / Lower', [
    SplitDay('Upper A', DayKind.upperA),
    SplitDay('Lower A', DayKind.lowerA),
    SplitDay('Upper B', DayKind.upperB, variant: 1),
    SplitDay('Lower B', DayKind.lowerB, variant: 1),
  ]),
  5: Split('Upper / Lower + Push / Pull / Legs', [
    SplitDay('Upper', DayKind.upperA),
    SplitDay('Lower', DayKind.lowerA),
    SplitDay('Push', DayKind.push, variant: 1),
    SplitDay('Pull', DayKind.pull, variant: 1),
    SplitDay('Legs', DayKind.legs, variant: 1),
  ]),
  6: Split('Push / Pull / Legs', [
    SplitDay('Push A', DayKind.push),
    SplitDay('Pull A', DayKind.pull),
    SplitDay('Legs A', DayKind.legs),
    SplitDay('Push B', DayKind.push, variant: 1),
    SplitDay('Pull B', DayKind.pull, variant: 1),
    SplitDay('Legs B', DayKind.legs, variant: 1),
  ]),
};

/// For 5 and 6 days when the gear can't fill the preferred split's days (they would
/// fall through to extra core work): upper and lower days instead.
const _thinGearSplits = <int, Split>{
  5: Split('Upper / Lower + Full body', [
    SplitDay('Upper A', DayKind.upperA),
    SplitDay('Lower A', DayKind.lowerA),
    SplitDay('Upper B', DayKind.upperB, variant: 1),
    SplitDay('Lower B', DayKind.lowerB, variant: 1),
    SplitDay('Full body', DayKind.fullBodyA, variant: 2),
  ]),
  6: Split('Upper / Lower', [
    SplitDay('Upper A', DayKind.upperA),
    SplitDay('Lower A', DayKind.lowerA),
    SplitDay('Upper B', DayKind.upperB, variant: 1),
    SplitDay('Lower B', DayKind.lowerB, variant: 1),
    SplitDay('Upper C', DayKind.upperA, variant: 2),
    SplitDay('Lower C', DayKind.lowerB, variant: 2),
  ]),
};

/// The last resort when the gear can't fill the other splits either.
Split _fullBodySplit(int dayCount) {
  const letters = 'ABCDEF';
  const kinds = [DayKind.fullBodyA, DayKind.fullBodyB, DayKind.fullBodyC];
  return Split('Full body', [
    for (var i = 0; i < dayCount; i++) SplitDay('Full body ${letters[i]}', kinds[i % kinds.length], variant: i),
  ]);
}
