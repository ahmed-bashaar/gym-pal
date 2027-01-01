import '../data/builder_exercises.dart';
import '../data/exercise_library.dart';
import '../data/models.dart';
import '../data/starter_plans.dart';
import 'builder_answers.dart';
import 'first_session_start.dart';
import 'plan_splits.dart';
import 'routine_slots.dart';

/// Builds a draft plan from [answers]. Deterministic; add it with AppState.addStarter.
Starter buildPlan(BuilderAnswers answers) {
  final dayCount = answers.daysPerWeek.clamp(BuilderAnswers.minDaysPerWeek, BuilderAnswers.maxDaysPerWeek);
  final draft = _draftWeek(answers, dayCount);

  final longestSession = BuilderAnswers.minutesChoices.last;
  final minutes = answers.sessionMinutes == longestSession ? '$longestSession+' : '${answers.sessionMinutes}';
  return Starter(
    '${draft.split.name} · $dayCount days',
    '$dayCount days · $minutes min',
    _kitFor(answers.gear),
    [for (final day in draft.days) (day.splitDay.name, day.exercises)],
    family: 'builder',
    aim: dayCount,
  );
}

Kit _kitFor(Set<Gear> gear) {
  const gymGear = {Gear.barbell, Gear.rack, Gear.cable, Gear.machines};
  const handWeights = {Gear.dumbbells, Gear.kettlebells};
  if (gear.any(gymGear.contains)) return Kit.gym;
  if (gear.any(handWeights.contains)) return Kit.dumbbells;
  return Kit.none;
}

// ---------- choosing the split ----------

class _DraftDay {
  final SplitDay splitDay;
  final List<RoutineExercise> exercises;

  const _DraftDay(this.splitDay, this.exercises);

  /// The gear could not fill the day: it got more core work than its patterns have.
  bool get isThin {
    final exerciseMoves = exercises.map((slot) => builderMeta[slot.exerciseId]!.move);
    return _countCore(exerciseMoves) > _countCore(splitDay.kind.moves);
  }

  static int _countCore(Iterable<Move> moves) => moves.where((move) => move == Move.core).length;
}

class _DraftWeek {
  final Split split;
  final List<_DraftDay> days;

  const _DraftWeek(this.split, this.days);

  bool get isThin => days.any((day) => day.isThin);
}

/// The first split the gear can fill, else the last one tried.
_DraftWeek _draftWeek(BuilderAnswers answers, int dayCount) {
  final drafts = [
    for (final split in splitsFor(dayCount))
      _DraftWeek(split, [for (final day in split.days) _DraftDay(day, _exercisesFor(day, answers))]),
  ];
  return drafts.firstWhere((draft) => !draft.isThin, orElse: () => drafts.last);
}

// ---------- filling a day ----------

/// The first exercises of a routine; experienced lifters do an extra set of their compounds, given the time.
const _mainExerciseCount = 2;

/// Full-body days fall back on these before core work when their own patterns run out.
const _fullBodyFallback = [
  Move.squat,
  Move.hinge,
  Move.lunge,
  Move.horizontalPush,
  Move.horizontalPull,
  Move.verticalPush,
  Move.legIso,
  Move.triceps,
  Move.calves,
];

/// Without gear to press overhead or pull down, a full-body day still trains the upper body.
const _fullBodySubstitute = {Move.verticalPush: Move.horizontalPush, Move.verticalPull: Move.horizontalPull};

const _compoundMoves = {
  Move.squat,
  Move.hinge,
  Move.lunge,
  Move.horizontalPush,
  Move.verticalPush,
  Move.horizontalPull,
  Move.verticalPull,
};

/// As many exercises as come closest to the time asked for, at most one per pattern of the day.
List<RoutineExercise> _exercisesFor(SplitDay day, BuilderAnswers answers) {
  final moves = day.kind.moves;
  // Patterns with nothing left fall through to the next one; bodyweight core always fills up.
  final movesToTry = [
    ...moves,
    ...moves.where((move) => move != Move.core),
    if (day.kind.isFullBody) ..._fullBodyFallback,
    ...List.filled(moves.length, Move.core),
  ];

  final cardioSlot = answers.goal == Goal.fitness ? _cardioSlot(answers) : null;
  var minutesLeft = answers.sessionMinutes - (cardioSlot == null ? 0.0 : _minutesOf(cardioSlot));
  final exercises = <RoutineExercise>[];
  final usedIds = <String>{};
  for (final move in movesToTry) {
    if (exercises.length == moves.length) break;
    String? pick(Move move) => _pickExercise(move, answers, usedIds: usedIds, variant: day.variant);
    final substitute = day.kind.isFullBody ? _fullBodySubstitute[move] : null;
    final id = pick(move) ?? (substitute == null ? null : pick(substitute));
    if (id == null) continue;

    final slot = _slotFor(id, answers, isMain: exercises.length < _mainExerciseCount);
    final minutesLeftAfter = minutesLeft - _minutesOf(slot);
    final isCloserWithout = -minutesLeftAfter > minutesLeft;
    if (isCloserWithout) break;

    minutesLeft = minutesLeftAfter;
    usedIds.add(id);
    exercises.add(slot);
  }
  return [...exercises, ?cardioSlot];
}

Exercise _exercise(String id) => library.firstWhere((exercise) => exercise.id == id);

double _minutesOf(RoutineExercise slot) => slotMinutes(slot, _exercise(slot.exerciseId).type);

/// The id of the best exercise for [move] that is not in [usedIds], shifted by
/// [variant]. New lifters only get beginner exercises. Null when none is left.
String? _pickExercise(Move move, BuilderAnswers answers, {required Set<String> usedIds, required int variant}) {
  final beginnerOnly = answers.experience == Experience.newbie;
  final candidateIds = [
    for (final MapEntry(key: id, value: meta) in builderMeta.entries)
      if (meta.move == move && meta.fits(answers.gear) && !usedIds.contains(id) && (meta.beginner || !beginnerOnly)) id,
  ];
  return candidateIds.isEmpty ? null : candidateIds[variant % candidateIds.length];
}

RoutineExercise _slotFor(String exerciseId, BuilderAnswers answers, {required bool isMain}) {
  final exercise = _exercise(exerciseId);
  final isCompound = _compoundMoves.contains(builderMeta[exerciseId]!.move);
  final isNewbie = answers.experience == Experience.newbie;

  final (sets, repsMin, repsMax) = switch (answers.goal) {
    Goal.strength when isCompound => isNewbie ? (3, 5, 8) : (4, 3, 6),
    Goal.strength => (3, 8, 12),
    Goal.muscle when isCompound => (3, 8, 12),
    Goal.muscle => (3, 10, 15),
    Goal.fitness => (2, 10, 15),
  };
  final isShort = answers.sessionMinutes == BuilderAnswers.minutesChoices.first;
  final getsExtraSet = isMain && isCompound && !isNewbie && !isShort;
  return RoutineExercise(
    exerciseId,
    sets: getsExtraSet ? sets + 1 : sets,
    repsMin: repsMin,
    repsMax: repsMax,
    start: firstSessionStart(exercise, isCompound: isCompound),
  );
}

/// The one timed set that ends a fitness session.
RoutineExercise _cardioSlot(BuilderAnswers answers) {
  final id = _pickExercise(Move.cardio, answers, usedIds: const {}, variant: 0)!; // outdoor-run needs nothing
  final seconds = answers.sessionMinutes <= 30 ? 10 * 60 : 15 * 60;
  return RoutineExercise(id, sets: 1, start: seconds.toDouble());
}
