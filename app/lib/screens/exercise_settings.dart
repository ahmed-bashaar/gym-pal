import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../logic/number_format.dart';
import '../logic/units.dart';
import '../ui/app_scope.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

/// Rest, weight step and bar weight of one exercise: a line of text that opens into steppers.
class ExerciseSettings extends StatefulWidget {
  final Exercise exercise;

  const ExerciseSettings(this.exercise, {super.key});

  @override
  State<ExerciseSettings> createState() => _ExerciseSettingsState();
}

class _ExerciseSettingsState extends State<ExerciseSettings> {
  bool _isEditing = false;

  @override
  Widget build(BuildContext context) => _isEditing
      ? _Editor(widget.exercise, onDone: () => setState(() => _isEditing = false))
      : _Summary(widget.exercise, onEdit: () => setState(() => _isEditing = true));
}

bool _hasWeightStep(Exercise exercise) => exercise.type == SetType.weightReps;

double? _barKg(Exercise exercise) => exercise.equipment == Equipment.barbell ? exercise.barKg : null;

/// "Rest 2:00 · +2.5 kg · Bar 20 kg" with a pencil.
class _Summary extends StatelessWidget {
  final Exercise exercise;
  final VoidCallback onEdit;

  const _Summary(this.exercise, {required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    final units = AppScope.of(context).units;
    final barKg = _barKg(exercise);
    final summary = [
      'Rest ${formatSeconds(exercise.restSec)}',
      if (_hasWeightStep(exercise)) '+${formatWeightWithUnit(exercise.increment, units)}',
      if (barKg != null) 'Bar ${formatWeightWithUnit(barKg, units)}',
    ].join(' · ');
    return Semantics(
      button: true,
      label: '$summary. Edit',
      excludeSemantics: true,
      onTap: onEdit,
      child: InkWell(
        onTap: onEdit,
        borderRadius: BorderRadius.circular(radiusMd),
        child: Container(
          constraints: const BoxConstraints(minHeight: tapMin),
          padding: const EdgeInsets.symmetric(horizontal: space3, vertical: space2),
          decoration: BoxDecoration(color: colors.surface2, borderRadius: BorderRadius.circular(radiusMd)),
          child: Row(
            children: [
              Expanded(
                child: Text(summary, style: GpText.body.copyWith(color: colors.ink)),
              ),
              Icon(Icons.edit_outlined, color: colors.inkMuted, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _Editor extends StatelessWidget {
  final Exercise exercise;
  final VoidCallback onDone;

  const _Editor(this.exercise, {required this.onDone});

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final barKg = _barKg(exercise);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RestStepper(
          restSec: exercise.restSec,
          semantic: 'rest',
          onChanged: (restSec) => appState.setOverride(exercise.id, restSec: restSec),
        ),
        if (_hasWeightStep(exercise)) ...[const SizedBox(height: space2), _WeightStepStepper(exercise)],
        if (barKg != null) ...[const SizedBox(height: space2), _BarStepper(exerciseId: exercise.id, barKg: barKg)],
        Align(
          alignment: Alignment.centerRight,
          child: GpButton('Done', kind: BtnKind.ghost, onPressed: onDone),
        ),
      ],
    );
  }
}

/// Picks how much one press of the weight stepper adds, from a fixed list per unit.
class _WeightStepStepper extends StatelessWidget {
  static const _kgSteps = [0.5, 1.0, 1.25, 2.0, 2.5, 4.0, 5.0];
  static const _lbSteps = [1.0, 2.5, 5.0, 10.0];

  final Exercise exercise;

  const _WeightStepStepper(this.exercise);

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final units = appState.units;
    final steps = units == 'lb' ? _lbSteps : _kgSteps;
    final current = toDisplay(exercise.increment, units);
    // Nearest listed step, so an odd value still moves to a neighbour.
    final index = _nearestIndex(steps, current);

    void select(int newIndex) => appState.setOverride(exercise.id, increment: steps[newIndex]);

    return GpStepper(
      value: '+${formatKg(current)}',
      unit: '$units step',
      semantic: 'weight step',
      onMinus: index > 0 ? () => select(index - 1) : null,
      onPlus: index < steps.length - 1 ? () => select(index + 1) : null,
    );
  }
}

int _nearestIndex(List<double> values, double target) {
  var nearest = 0;
  for (var i = 1; i < values.length; i++) {
    if ((values[i] - target).abs() < (values[nearest] - target).abs()) nearest = i;
  }
  return nearest;
}

/// Bar weight, in the display unit: 5 to 32.5 kg, or 10 to 65 lb.
class _BarStepper extends StatelessWidget {
  static const _kgStep = 2.5;
  static const _lbStep = 5.0;
  static const _minSteps = 2;
  static const _maxSteps = 13;

  final String exerciseId;
  final double barKg;

  const _BarStepper({required this.exerciseId, required this.barKg});

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final units = appState.units;
    final step = units == 'lb' ? _lbStep : _kgStep;
    final current = toDisplay(barKg, units);

    void setBar(double newWeight) => appState.setOverride(exerciseId, barKg: fromDisplay(newWeight, units));

    return GpStepper(
      value: formatWeight(barKg, units),
      unit: '$units bar',
      semantic: 'bar weight',
      onMinus: current > step * _minSteps ? () => setBar(current - step) : null,
      onPlus: current < step * _maxSteps ? () => setBar(current + step) : null,
    );
  }
}
