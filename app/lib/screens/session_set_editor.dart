import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../ui/app_scope.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'set_steppers.dart';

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

    void deleteSet() {
      onClose();
      if (workout.loggedSets == 1) return onDeleteWorkout();
      final undo = appState.deleteSet(workoutExercise, loggedSet, inWorkout: workout);
      showGpSnack(context, 'Set deleted', action: 'Undo', onAction: undo);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SetSteppers(
          exercise: appState.exercise(workoutExercise.exerciseId),
          values: loggedSet,
          units: appState.units,
          onChange: (change) => appState.editSet(workoutExercise, loggedSet, change, inWorkout: workout),
        ),
        const SizedBox(height: space2),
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
