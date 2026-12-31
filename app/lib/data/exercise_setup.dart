import '../logic/units.dart';
import 'app_data.dart';
import 'models.dart';

/// Rest seconds per category until the user changes them in Settings.
const restBaseline = {'big': 120, 'small': 90, 'bodyweight': 60};

/// Big lifts are the library's 2-minute lifts; reps-only, holds and bodyweight share one.
String restCategory(Exercise exercise) {
  final isBodyweight =
      exercise.type == SetType.hold || exercise.type == SetType.repsOnly || exercise.equipment == Equipment.bodyweight;
  if (isBodyweight) return 'bodyweight';
  return exercise.restSec >= _bigLiftRestSeconds ? 'big' : 'small';
}

int clampRestSeconds(int seconds) => seconds.clamp(15, 600);

const _bigLiftRestSeconds = 120;
const _defaultIncrementLb = 5.0;

/// Exercises as the user set them up: rest, weight step, bar and custom exercises.
mixin ExerciseSetup on AppData {
  /// The exercise with its Exercise detail settings applied; in lb the weight
  /// step defaults to 5 lb and a 20 kg bar is 45 lb.
  Exercise exercise(String id) {
    final base = exercises[id] ?? _removedExercise(id);
    final settings = overrides[id] ?? const <String, num>{};
    return base.copyWith(
      restSec: settings['restSec']?.toInt() ?? _changedDefaultRest(base),
      increment: _incrementOf(base, settings),
      barKg: _barKgOf(base, settings),
    );
  }

  /// Sets Exercise detail settings; [increment] is in the current unit.
  void setOverride(String id, {int? restSec, double? increment, double? barKg}) {
    final settings = overrides.putIfAbsent(id, () => {});
    if (restSec != null) settings['restSec'] = restSec;
    if (increment != null) settings['inc_$units'] = increment;
    if (barKg != null) settings['barKg_$units'] = barKg;
    changed();
  }

  int restDefault(String category) => defaultRest[category] ?? restBaseline[category]!;

  void setDefaultRest(String category, int seconds) {
    defaultRest[category] = clampRestSeconds(seconds);
    changed();
  }

  /// A user-made exercise: only a name and a set type are asked for.
  Exercise addCustomExercise(String name, SetType type, Area area) {
    final isWeighted = type == SetType.weightReps;
    final exercise = Exercise(
      id: newId('x'),
      name: name.trim(),
      type: type,
      area: area,
      equipment: isWeighted ? Equipment.machine : Equipment.bodyweight,
      restSec: isWeighted ? 90 : 60,
      increment: type == SetType.hold ? 5 : 2.5,
      custom: true,
    );
    exercises[exercise.id] = exercise;
    changed();
    return exercise;
  }

  /// An id no longer in the library (an old backup) still shows in History.
  Exercise _removedExercise(String id) => Exercise(
    id: id,
    name: 'Removed exercise',
    type: SetType.weightReps,
    area: Area.push,
    equipment: Equipment.machine,
    restSec: 90,
    custom: true,
  );

  /// Null keeps the exercise's own rest.
  int? _changedDefaultRest(Exercise base) {
    if (base.type == SetType.timeDistance) return null;
    return defaultRest[restCategory(base)];
  }

  /// In kg; null keeps the exercise's own step.
  double? _incrementOf(Exercise base, Map<String, num> settings) {
    if (base.type != SetType.weightReps) return null;
    final increment = settings['inc_$units']?.toDouble();
    if (units == 'lb') return fromDisplay(increment ?? _defaultIncrementLb, units);
    return increment;
  }

  /// Per unit, so a 20 kg bar never shows as 44.1 lb. Null keeps the exercise's own bar.
  double? _barKgOf(Exercise base, Map<String, num> settings) {
    final barKg = settings['barKg_$units']?.toDouble();
    if (barKg != null) return barKg;
    final baseKg = base.barKg;
    if (units == 'lb' && baseKg != null) {
      // The pound bar nearest to the kg one: 20 kg → 45 lb, 10 kg → 20 lb.
      return roundToLoadable(baseKg, units, fromDisplay(_defaultIncrementLb, units));
    }
    return settings['barKg']?.toDouble(); // the key from before bars were kept per unit
  }
}
