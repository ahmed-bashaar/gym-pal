import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/workout_actions.dart';
import '../logic/number_format.dart';
import '../logic/set_limits.dart';
import '../logic/units.dart';
import '../ui/keypad.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

const _minHoldSeconds = 5;
const _timeStepSeconds = 60;
const _distanceStepKm = .5;

/// The steppers for one set, by how [exercise] is logged. Tapping a value opens the keypad.
class SetSteppers extends StatelessWidget {
  final Exercise exercise;
  final LoggedSet values;
  final String units;

  /// Must apply the change to [values].
  final ValueChanged<SetChange> onChange;

  const SetSteppers({
    super.key,
    required this.exercise,
    required this.values,
    required this.units,
    required this.onChange,
  });

  @override
  Widget build(BuildContext context) => Column(
    children: switch (exercise.type) {
      SetType.weightReps => [_weight(context), const SizedBox(height: space2), _reps(context)],
      SetType.repsOnly => [_reps(context), const SizedBox(height: space2), _addedWeight(context)],
      SetType.hold => [_holdTime(context)],
      SetType.timeDistance => [_time(context), const SizedBox(height: space2), _distance(context)],
    },
  );

  Widget _weight(BuildContext context) {
    final isBarbell = exercise.equipment == Equipment.barbell;
    final isDumbbell = exercise.equipment == Equipment.dumbbell;
    final minKg = isBarbell ? (exercise.barKg ?? 0.0) : 0.0;
    final weightKg = values.weight ?? 0;

    return GpStepper(
      value: formatWeight(weightKg, units),
      unit: isDumbbell ? '$units per hand' : units,
      semantic: 'weight',
      onMinus: weightKg > minKg ? () => _stepWeight(-1, exercise.increment, minKg: minKg) : null,
      onPlus: weightKg < maxWeightKg ? () => _stepWeight(1, exercise.increment) : null,
      onTapValue: () async {
        final typed = await showKeypad(context, 'Weight', toDisplay(weightKg, units), units, decimal: true);
        if (typed != null) onChange((set) => set.weight = fromDisplay(typed, units).clamp(minKg, maxWeightKg));
      },
    );
  }

  /// Optional added weight (vest, belt); 0 = bodyweight only.
  Widget _addedWeight(BuildContext context) {
    final stepKg = fromDisplay(units == 'lb' ? 5 : 2.5, units);
    final weightKg = values.weight ?? 0;

    return GpStepper(
      value: formatWeight(weightKg, units),
      unit: '+ $units (optional)',
      semantic: 'added weight',
      onMinus: weightKg > 0 ? () => _stepWeight(-1, stepKg) : null,
      onPlus: weightKg < maxWeightKg ? () => _stepWeight(1, stepKg) : null,
      onTapValue: () async {
        final typed = await showKeypad(context, 'Added weight', toDisplay(weightKg, units), units, decimal: true);
        if (typed != null) onChange((set) => set.weight = fromDisplay(typed, units).clamp(0.0, maxWeightKg));
      },
    );
  }

  void _stepWeight(int direction, double stepKg, {double minKg = 0}) => onChange((set) {
    final stepped = stepWeight(set.weight ?? 0, direction, stepKg, units, minKg: minKg);
    set.weight = math.min(stepped, maxWeightKg);
  });

  Widget _reps(BuildContext context) {
    final reps = values.reps ?? 0;

    return GpStepper(
      value: '$reps',
      unit: 'reps',
      semantic: 'reps',
      onMinus: reps > 1 ? () => onChange((set) => set.reps = reps - 1) : null,
      onPlus: reps < maxReps ? () => onChange((set) => set.reps = (set.reps ?? 0) + 1) : null,
      onTapValue: () async {
        final typed = await showKeypad(context, 'Reps', reps.toDouble(), 'reps');
        if (typed != null) onChange((set) => set.reps = typed.round().clamp(1, maxReps));
      },
    );
  }

  Widget _holdTime(BuildContext context) {
    final seconds = values.seconds ?? 0;
    final stepSeconds = exercise.increment.round();
    final maxHold = maxSeconds(SetType.hold);

    return GpStepper(
      value: formatSeconds(seconds),
      unit: 'hold',
      semantic: 'hold time',
      onMinus: seconds > _minHoldSeconds
          ? () => onChange((set) => set.seconds = math.max(seconds - stepSeconds, _minHoldSeconds))
          : null,
      onPlus: seconds < maxHold
          ? () => onChange((set) => set.seconds = math.min((set.seconds ?? 0) + stepSeconds, maxHold))
          : null,
      onTapValue: () async {
        final typed = await showKeypad(context, 'Hold seconds', seconds.toDouble(), 's');
        if (typed != null) onChange((set) => set.seconds = typed.round().clamp(_minHoldSeconds, maxHold));
      },
    );
  }

  Widget _time(BuildContext context) {
    final seconds = values.seconds ?? 0;
    final maxTime = maxSeconds(SetType.timeDistance);

    return GpStepper(
      value: formatSeconds(seconds),
      unit: 'time',
      semantic: 'time',
      onMinus: seconds > _timeStepSeconds
          ? () => onChange((set) => set.seconds = math.max(seconds - _timeStepSeconds, _timeStepSeconds))
          : null,
      onPlus: seconds < maxTime
          ? () => onChange((set) => set.seconds = math.min((set.seconds ?? 0) + _timeStepSeconds, maxTime))
          : null,
      onTapValue: () async {
        // Decimal minutes, so 20.5 logs 20:30.
        final minutes = await showKeypad(context, 'Minutes', seconds / 60, 'min', decimal: true);
        if (minutes != null) onChange((set) => set.seconds = (minutes * 60).round().clamp(1, maxTime));
      },
    );
  }

  Widget _distance(BuildContext context) {
    final distanceKm = values.distanceKm ?? 0;

    return GpStepper(
      value: formatKg(distanceKm),
      unit: 'km (optional)',
      semantic: 'distance',
      onMinus: distanceKm > 0
          ? () => onChange((set) => set.distanceKm = math.max(distanceKm - _distanceStepKm, 0))
          : null,
      onPlus: distanceKm < maxDistanceKm
          ? () => onChange((set) => set.distanceKm = math.min((set.distanceKm ?? 0) + _distanceStepKm, maxDistanceKm))
          : null,
      onTapValue: () async {
        final typed = await showKeypad(context, 'Distance', distanceKm, 'km', decimal: true);
        if (typed != null) onChange((set) => set.distanceKm = typed.clamp(0.0, maxDistanceKm));
      },
    );
  }
}
