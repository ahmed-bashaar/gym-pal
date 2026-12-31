import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../logic/number_format.dart';
import '../logic/targets.dart';
import '../logic/units.dart';
import '../ui/app_scope.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

const _bold = TextStyle(fontWeight: FontWeight.w700);

/// The lines above the steppers: last time and today's target, the plates to load, a warm-up.
class SetHints extends StatelessWidget {
  final WorkoutExercise workoutExercise;

  /// The set the steppers show.
  final LoggedSet values;

  /// [values] is a logged set being changed, not the next one.
  final bool isEditing;

  const SetHints({super.key, required this.workoutExercise, required this.values, required this.isEditing});

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final units = appState.units;
    final exercise = appState.exercise(workoutExercise.exerciseId);
    final target = appState.activeTarget(workoutExercise);

    final hints = <Widget>[];
    if (target.firstTime && exercise.type == SetType.weightReps) {
      hints.add(const _FirstTimeHint());
    } else if (target.lastText != null) {
      hints.add(_LastTimeHint(target));
    }

    final barKg = exercise.barKg;
    final weightKg = values.weight;
    if (exercise.equipment == Equipment.barbell && barKg != null && weightKg != null) {
      final plates = platesPerSide(weightKg, barKg, units);
      if (plates != null) hints.add(_PlatesHint(plates));

      // Warm-up for heavy lifts, until the first set is logged; never logged itself.
      final isBeforeFirstSet = workoutExercise.logged.isEmpty && !isEditing;
      final isHeavy = weightKg >= 2 * barKg;
      if (isBeforeFirstSet && isHeavy) hints.add(_WarmUpHint(formatWeightWithUnit(warmUpKg(weightKg, units), units)));
    }

    return Column(
      children: [
        for (final hint in hints) ...[hint, const SizedBox(height: space2)],
      ],
    );
  }
}

class _FirstTimeHint extends StatelessWidget {
  const _FirstTimeHint();

  @override
  Widget build(BuildContext context) => const HintLine(
    icon: Icons.track_changes,
    target: true,
    text: Text.rich(
      TextSpan(
        children: [
          TextSpan(text: 'First time: ', style: _bold),
          TextSpan(text: 'start light'),
        ],
      ),
    ),
  );
}

class _LastTimeHint extends StatelessWidget {
  final Target target;

  const _LastTimeHint(this.target);

  @override
  Widget build(BuildContext context) => HintLine(
    icon: Icons.history,
    target: true,
    text: Text.rich(
      semanticsLabel: 'Last time ${target.lastText}${target.up ? ', today ${target.upTo}' : ''}',
      TextSpan(
        children: [
          TextSpan(text: target.lastText),
          if (target.up) TextSpan(text: ' → ${target.upTo}', style: _bold),
        ],
      ),
    ),
  );
}

class _PlatesHint extends StatelessWidget {
  final List<double> platesPerSide;

  const _PlatesHint(this.platesPerSide);

  @override
  Widget build(BuildContext context) => HintLine(
    icon: Icons.fitness_center,
    text: Text.rich(
      TextSpan(
        children: [
          if (platesPerSide.isEmpty)
            const TextSpan(text: 'Just the bar')
          else ...[
            TextSpan(text: platesPerSide.map(formatKg).join(' + '), style: _bold),
            const TextSpan(text: ' per side'),
          ],
        ],
      ),
    ),
  );
}

class _WarmUpHint extends StatelessWidget {
  final String middleWeight;

  const _WarmUpHint(this.middleWeight);

  @override
  Widget build(BuildContext context) =>
      HintLine(icon: Icons.whatshot_outlined, text: Text('Warm-up: bar × 10 · $middleWeight × 5'));
}
