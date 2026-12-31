import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../logic/number_format.dart';
import '../logic/set_limits.dart';
import '../logic/units.dart';
import '../ui/app_scope.dart';
import '../ui/keypad.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

/// Under the row of the set being changed: steppers, Delete set, Done.
class SessionSetEditor extends StatelessWidget {
  final Workout workout;
  final WorkoutExercise workoutExercise;
  final LoggedSet loggedSet;
  final VoidCallback onClose;

  /// Deleting the last set deletes the workout (a 0-set workout never stays).
  final VoidCallback onDeleteWorkout;

  const SessionSetEditor({
    super.key,
    required this.workout,
    required this.workoutExercise,
    required this.loggedSet,
    required this.onClose,
    required this.onDeleteWorkout,
  });

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final exercise = appState.exercise(workoutExercise.exerciseId);

    void edit({double? weight, int? reps, int? seconds}) =>
        appState.editSet(workoutExercise, loggedSet, weight: weight, reps: reps, seconds: seconds, inWorkout: workout);

    void deleteSet() {
      onClose();
      if (workout.loggedSets == 1) return onDeleteWorkout();
      appState.deleteSet(workoutExercise, loggedSet, inWorkout: workout);
    }

    final weightStepper = _WeightStepper(
      exercise,
      weightKg: loggedSet.weight ?? 0,
      onChanged: (weight) => edit(weight: weight),
    );
    final repsStepper = _RepsStepper(
      reps: loggedSet.reps ?? 0,
      onChanged: (reps) => edit(reps: reps),
    );
    final timeStepper = _TimeStepper(
      exercise,
      seconds: loggedSet.seconds ?? 0,
      onChanged: (seconds) => edit(seconds: seconds),
    );
    const gap = SizedBox(height: space2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...switch (exercise.type) {
          SetType.weightReps => [weightStepper, gap, repsStepper],
          SetType.repsOnly => [repsStepper, gap, weightStepper],
          SetType.hold || SetType.timeDistance => [timeStepper],
        },
        gap,
        // Wrap: at large text Done drops below Delete set instead of overflowing.
        Wrap(
          spacing: space2,
          runSpacing: space2,
          children: [
            GpButton('Delete set', kind: BtnKind.dangerGhost, icon: Icons.delete_outline, onPressed: deleteSet),
            GpButton('Done', kind: BtnKind.ghost, onPressed: onClose),
          ],
        ),
      ],
    );
  }
}

class _WeightStepper extends StatelessWidget {
  final Exercise exercise;
  final double weightKg;
  final ValueChanged<double> onChanged;

  const _WeightStepper(this.exercise, {required this.weightKg, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final units = AppScope.of(context).units;
    final isWeightReps = exercise.type == SetType.weightReps;
    // Same rules as the workout: never below the bar; reps-only adds weight in plain steps.
    final hasBar = isWeightReps && exercise.equipment == Equipment.barbell;
    final minKg = hasBar ? exercise.barKg ?? 0.0 : 0.0;
    final plainStepKg = fromDisplay(units == 'lb' ? 5 : 2.5, units);
    final stepKg = isWeightReps ? exercise.increment : plainStepKg;

    Future<void> typeWeight() async {
      final typed = await showKeypad(context, 'Weight', toDisplay(weightKg, units), units, decimal: true);
      if (typed != null) onChanged(fromDisplay(typed, units).clamp(minKg, maxWeightKg));
    }

    return GpStepper(
      value: formatWeight(weightKg, units),
      unit: _unitLabel(units),
      semantic: 'weight',
      onMinus: weightKg > minKg ? () => onChanged(stepWeight(weightKg, -1, stepKg, units, minKg: minKg)) : null,
      onPlus: weightKg < maxWeightKg
          ? () => onChanged(math.min(stepWeight(weightKg, 1, stepKg, units), maxWeightKg))
          : null,
      onTapValue: typeWeight,
    );
  }

  String _unitLabel(String units) {
    if (exercise.type == SetType.repsOnly) return '+ $units (optional)';
    if (exercise.equipment == Equipment.dumbbell) return '$units per hand';
    return units;
  }
}

class _RepsStepper extends StatelessWidget {
  final int reps;
  final ValueChanged<int> onChanged;

  const _RepsStepper({required this.reps, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    Future<void> typeReps() async {
      final typed = await showKeypad(context, 'Reps', reps.toDouble(), 'reps');
      if (typed != null) onChanged(typed.round().clamp(1, maxReps));
    }

    return GpStepper(
      value: '$reps',
      unit: 'reps',
      semantic: 'reps',
      onMinus: reps > 1 ? () => onChanged(reps - 1) : null,
      onPlus: reps < maxReps ? () => onChanged(reps + 1) : null,
      onTapValue: typeReps,
    );
  }
}

class _TimeStepper extends StatelessWidget {
  static const _cardioStepSec = 30;

  final Exercise exercise;
  final int seconds;
  final ValueChanged<int> onChanged;

  const _TimeStepper(this.exercise, {required this.seconds, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final stepSec = exercise.type == SetType.hold ? exercise.increment.round() : _cardioStepSec;
    final maxSec = maxSeconds(exercise.type);

    Future<void> typeSeconds() async {
      final typed = await showKeypad(context, 'Seconds', seconds.toDouble(), 's');
      if (typed != null) onChanged(typed.round().clamp(1, maxSec));
    }

    return GpStepper(
      value: formatSeconds(seconds),
      unit: 'min:sec',
      semantic: 'time',
      onMinus: seconds > stepSec ? () => onChanged(seconds - stepSec) : null,
      onPlus: seconds < maxSec ? () => onChanged(math.min(seconds + stepSec, maxSec)) : null,
      onTapValue: typeSeconds,
    );
  }
}
