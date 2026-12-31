import '../data/models.dart';

/// Where a new plan suggests to start [exercise], like the starters do: kg, or
/// seconds for holds. Null for reps-only and cardio, and for barbells (they start at the bar).
double? firstSessionStart(Exercise exercise, {required bool isCompound}) => switch (exercise.type) {
  SetType.hold => _holdSeconds[exercise.id] ?? 30,
  SetType.weightReps => _startKg[exercise.id] ?? _equipmentStartKg(exercise.equipment, isCompound: isCompound),
  SetType.repsOnly || SetType.timeDistance => null,
};

double? _equipmentStartKg(Equipment equipment, {required bool isCompound}) => switch (equipment) {
  Equipment.dumbbell || Equipment.kettlebell => isCompound ? 8 : 5,
  Equipment.cable || Equipment.machine => isCompound ? 20 : 10,
  Equipment.barbell || Equipment.bodyweight => null,
};

const _holdSeconds = {'side-plank': 20.0, 'hollow-hold': 20.0};

/// Exercises where the equipment's start would be off.
const _startKg = {
  'leg-press': 60.0,
  'lat-pulldown': 25.0,
  'seated-row': 25.0,
  'machine-row': 25.0,
  'face-pull': 15.0,
  'triceps-pushdown': 15.0,
  'goblet-squat': 10.0,
  'db-row': 10.0,
  'db-rdl': 10.0,
  'db-curl': 6.0,
  'hammer-curl': 6.0,
  'kb-swing': 12.0,
  'kb-goblet-squat': 12.0,
  'calf-raise': 20.0,
};
