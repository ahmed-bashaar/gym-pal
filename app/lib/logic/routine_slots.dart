import '../data/models.dart';

/// Seconds a timed slot asks for when the plan does not say.
const defaultHoldSeconds = 30.0;
const defaultCardioSeconds = 600.0;

/// One set and the rest after it.
const _setMinutes = 2.5;

/// Getting to an exercise, setting it up and warming up.
const _setupMinutes = 2.0;

/// A fresh slot for an exercise added to a routine by hand.
RoutineExercise newSlot(Exercise exercise) => switch (exercise.type) {
  SetType.hold => RoutineExercise(exercise.id, start: defaultHoldSeconds),
  SetType.timeDistance => RoutineExercise(exercise.id, sets: 1, start: defaultCardioSeconds),
  SetType.weightReps || SetType.repsOnly => RoutineExercise(exercise.id),
};

/// About how long [slot] takes, for an exercise of [type].
double slotMinutes(RoutineExercise slot, SetType? type) => type == SetType.timeDistance
    ? slot.sets * (slot.start ?? defaultCardioSeconds) / 60
    : _setupMinutes + slot.sets * _setMinutes;

/// "3 × 8–12", "3 × 30 s", "1 × 10 min": what a slot asks for, by set type.
String slotLabel(Exercise exercise, RoutineExercise slot) {
  final target = switch (exercise.type) {
    SetType.hold => '${(slot.start ?? defaultHoldSeconds).round()} s',
    SetType.timeDistance => '${((slot.start ?? defaultCardioSeconds) / 60).round()} min',
    SetType.weightReps || SetType.repsOnly => _repRange(slot),
  };
  return '${slot.sets} × $target';
}

String _repRange(RoutineExercise slot) =>
    slot.repsMin == slot.repsMax ? '${slot.repsMin}' : '${slot.repsMin}–${slot.repsMax}';

/// "1 exercise", "5 exercises".
String exerciseCountLabel(Routine routine) {
  final count = routine.exercises.length;
  return count == 1 ? '1 exercise' : '$count exercises';
}
