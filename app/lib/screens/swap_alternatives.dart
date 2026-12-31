import '../data/models.dart';
import '../data/seed.dart' show musclesOf;
import '../data/store.dart';

const _maxAlternatives = 3;

/// Kit picked with the Swap sheet's chip, for one workout only.
String? _pickedForWorkoutId;
Kit? _pickedKit;

/// The kit [workout]'s alternatives are filtered by: the chip's pick for this
/// workout, else the plan's kit. Free workouts use the latest plan workout's kit, else Full gym.
Kit swapKit(AppState appState, Workout workout) {
  final pickedKit = _pickedKit;
  if (_pickedForWorkoutId == workout.id && pickedKit != null) return pickedKit;

  final planId = workout.planId ?? _latestPlanId(appState);
  return appState.plan(planId)?.kit ?? Kit.gym;
}

String? _latestPlanId(AppState appState) =>
    appState.workouts.where((workout) => workout.planId != null).lastOrNull?.planId;

void pickSwapKit(Workout workout, Kit kit) {
  _pickedForWorkoutId = workout.id;
  _pickedKit = kit;
}

/// Up to 3 alternatives for [exercise]: same area and set family, allowed by the
/// kit, not already in [workout]. Best match first.
List<Exercise> swapAlternatives(AppState appState, Workout workout, Exercise exercise) {
  final kit = swapKit(appState, workout);
  final takenIds = {for (final workoutExercise in workout.exercises) workoutExercise.exerciseId};

  bool isAlternative(Exercise other) =>
      other.area == exercise.area &&
      _setFamily(other.type) == _setFamily(exercise.type) &&
      _isInKit(other.equipment, kit) &&
      !takenIds.contains(other.id);

  final alternatives = appState.exercises.values.where(isAlternative).toList();
  alternatives.sort((a, b) => _compareAsReplacement(a, b, exercise));
  return alternatives.take(_maxAlternatives).toList();
}

/// Reps and weight × reps swap with each other; holds and cardio only with their own kind.
SetType _setFamily(SetType type) => type == SetType.repsOnly ? SetType.weightReps : type;

bool _isInKit(Equipment equipment, Kit kit) => switch (kit) {
  Kit.gym => true,
  // shortcut: kettlebells share the home free-weights kit; split it if users ask.
  Kit.dumbbells =>
    equipment == Equipment.dumbbell || equipment == Equipment.kettlebell || equipment == Equipment.bodyweight,
  Kit.none => equipment == Equipment.bodyweight,
};

/// "Same muscles, different equipment": most shared muscles first, then other equipment,
/// then names sharing a word (bench press → dumbbell bench press).
int _compareAsReplacement(Exercise a, Exercise b, Exercise original) {
  final byMuscles = _sharedMuscleCount(b, original).compareTo(_sharedMuscleCount(a, original));
  if (byMuscles != 0) return byMuscles;

  final aHasSameEquipment = a.equipment == original.equipment;
  final bHasSameEquipment = b.equipment == original.equipment;
  if (aHasSameEquipment != bHasSameEquipment) return aHasSameEquipment ? 1 : -1;

  final byName = _sharedWordCount(b, original).compareTo(_sharedWordCount(a, original));
  if (byName != 0) return byName;

  return a.name.compareTo(b.name);
}

int _sharedMuscleCount(Exercise a, Exercise b) => musclesOf(a.id).toSet().intersection(musclesOf(b.id).toSet()).length;

int _sharedWordCount(Exercise a, Exercise b) => _nameWords(a).intersection(_nameWords(b)).length;

const _equipmentWords = {'barbell', 'dumbbell', 'cable', 'machine'};

/// The words that name the movement: no equipment and nothing as short as "to" or "up".
Set<String> _nameWords(Exercise exercise) {
  final words = exercise.name.toLowerCase().split(RegExp('[^a-z]+'));
  return words.where((word) => word.length > 2 && !_equipmentWords.contains(word)).toSet();
}
