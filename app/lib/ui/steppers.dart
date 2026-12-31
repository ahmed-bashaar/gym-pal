import 'package:material_ui/material_ui.dart';

import '../logic/number_format.dart';
import 'theme.dart';

/// − value + stepper, 64dp. Tapping the value calls [onTapValue] (keypad).
class GpStepper extends StatelessWidget {
  final String value;
  final String unit;
  final VoidCallback? onMinus, onPlus, onTapValue;
  final String semantic;

  const GpStepper({
    super.key,
    required this.value,
    required this.unit,
    this.onMinus,
    this.onPlus,
    this.onTapValue,
    required this.semantic,
  });

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: tapXl),
    decoration: BoxDecoration(color: context.gp.surface2, borderRadius: BorderRadius.circular(radiusMd)),
    child: Row(
      children: [
        _StepButton(Icons.remove, label: 'Less $semantic', onPressed: onMinus),
        Expanded(
          child: Semantics(
            label: '$semantic $value $unit',
            button: onTapValue != null,
            excludeSemantics: true,
            onTap: onTapValue,
            child: InkWell(
              onTap: onTapValue,
              child: _StepperValue(value: value, unit: unit),
            ),
          ),
        ),
        _StepButton(Icons.add, label: 'More $semantic', onPressed: onPlus),
      ],
    ),
  );
}

class _StepButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  const _StepButton(this.icon, {required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: tapXl,
    height: tapXl,
    child: IconButton(icon: Icon(icon, size: 28), tooltip: label, onPressed: onPressed, color: context.gp.ink),
  );
}

class _StepperValue extends StatelessWidget {
  final String value;
  final String unit;

  const _StepperValue({required this.value, required this.unit});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: space2),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.end,
        children: [
          // Scales down instead of breaking "102.5" across lines at 200% text.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, maxLines: 1, softWrap: false, style: GpText.numLg.copyWith(color: colors.ink)),
          ),
          const SizedBox(width: space1),
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(unit, style: GpText.body.copyWith(color: colors.inkMuted)),
          ),
        ],
      ),
    );
  }
}

/// Stepper for a rest time: 15 seconds a press, from 0:15 to 10:00.
class RestStepper extends StatelessWidget {
  static const _stepSec = 15;
  static const _minSec = 15;
  static const _maxSec = 600;

  final int restSec;
  final String semantic;
  final ValueChanged<int> onChanged;

  const RestStepper({super.key, required this.restSec, required this.semantic, required this.onChanged});

  @override
  Widget build(BuildContext context) => GpStepper(
    value: formatSeconds(restSec),
    unit: 'rest',
    semantic: semantic,
    onMinus: restSec > _minSec ? () => onChanged(restSec - _stepSec) : null,
    onPlus: restSec < _maxSec ? () => onChanged(restSec + _stepSec) : null,
  );
}
