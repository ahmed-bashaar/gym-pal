import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../data/workout_actions.dart';
import '../ui/app_scope.dart';
import '../ui/form_preview.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'exercise_detail.dart';
import 'hold_ring.dart';
import 'set_hints.dart';
import 'set_list.dart';
import 'set_steppers.dart';
import 'workout_session.dart';

/// The current exercise of the workout: how to do it, the values of the set
/// being logged (or of a logged one being changed) and all its sets.
class WorkoutExerciseCard extends StatelessWidget {
  final Workout workout;
  final WorkoutExercise workoutExercise;

  /// Values of the next set.
  final LoggedSet draft;

  /// The logged set being changed, if any.
  final LoggedSet? editing;

  final VoidCallback onSwap;

  /// Called after the steppers changed a value.
  final VoidCallback onValuesChanged;

  final ValueChanged<LoggedSet> onTapLoggedSet;
  final VoidCallback onStopEditing;

  const WorkoutExerciseCard({
    super.key,
    required this.workout,
    required this.workoutExercise,
    required this.draft,
    required this.editing,
    required this.onSwap,
    required this.onValuesChanged,
    required this.onTapLoggedSet,
    required this.onStopEditing,
  });

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final exercise = appState.exercise(workoutExercise.exerciseId);
    final session = sessionFor(workout);
    final holdStart = session.holdStart;
    final editing = this.editing;
    final values = editing ?? draft;
    final isHolding = exercise.type == SetType.hold && holdStart != null && editing == null;

    return GpCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ExerciseHeader(exercise: exercise, isPreviewPaused: session.isResting, onSwap: onSwap),
          const SizedBox(height: space3),
          SetHints(workoutExercise: workoutExercise, values: values, isEditing: editing != null),
          if (isHolding)
            HoldRing(
              holdStart: holdStart,
              targetSeconds: values.seconds ?? 0,
              label: 'Set ${workoutExercise.logged.length + 1} of ${workoutExercise.planned}',
            )
          else
            SetSteppers(
              exercise: exercise,
              values: values,
              units: appState.units,
              onChange: (change) => _changeValues(appState, change),
            ),
          if (editing != null) ...[
            const SizedBox(height: space2),
            _EditingActions(onDelete: () => _deleteSet(context, appState, editing), onDone: onStopEditing),
          ],
          const SizedBox(height: space3),
          SetList(workoutExercise: workoutExercise, draft: draft, editing: editing, onTapLogged: onTapLoggedSet),
          // On a skipped exercise it brings the exercise back instead.
          GpButton('Add set', kind: BtnKind.ghost, icon: Icons.add, onPressed: () => _addSet(appState)),
        ],
      ),
    );
  }

  void _changeValues(AppState appState, SetChange change) {
    final editing = this.editing;
    if (editing == null) {
      change(draft);
      saveSession(workout);
    } else {
      appState.editSet(workoutExercise, editing, change);
    }
    onValuesChanged();
  }

  void _deleteSet(BuildContext context, AppState appState, LoggedSet loggedSet) {
    final undo = appState.deleteSet(workoutExercise, loggedSet);
    showGpSnack(context, 'Set deleted', action: 'Undo', onAction: undo);
    onStopEditing();
  }

  void _addSet(AppState appState) {
    if (workoutExercise.skipped) {
      unskipExercise(appState, workoutExercise);
    } else {
      appState.addSet(workoutExercise);
    }
  }
}

/// Brings a skipped exercise back with its planned sets.
/// shortcut: AppState has no unskip, so addSet saves it (planned net unchanged); add AppState.unskipExercise when store.dart is next touched.
void unskipExercise(AppState appState, WorkoutExercise workoutExercise) {
  workoutExercise.skipped = false;
  workoutExercise.planned -= 1;
  appState.addSet(workoutExercise);
}

class _ExerciseHeader extends StatelessWidget {
  final Exercise exercise;
  final bool isPreviewPaused;
  final VoidCallback onSwap;

  const _ExerciseHeader({required this.exercise, required this.isPreviewPaused, required this.onSwap});

  @override
  Widget build(BuildContext context) {
    void showDetail() => showExerciseDetail(context, exercise.id);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Name opens the Exercise detail sheet.
              Semantics(
                button: true,
                child: InkWell(
                  onTap: showDetail,
                  borderRadius: BorderRadius.circular(radiusSm),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: tapMin),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      widthFactor: 1,
                      child: Text(exercise.name, style: GpText.title.copyWith(color: context.gp.ink)),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  GpIconButton(Icons.info_outline, label: 'How to', flush: true, onPressed: showDetail),
                  GpIconButton(Icons.swap_horiz, label: 'Can’t do this? Swap', flush: true, onPressed: onSwap),
                ],
              ),
            ],
          ),
        ),
        // Small looping form; tap opens the detail sheet with the big one.
        FormPreview(exercise, size: 72, paused: isPreviewPaused, onTap: showDetail),
      ],
    );
  }
}

/// Under the steppers while they change a logged set.
class _EditingActions extends StatelessWidget {
  final VoidCallback onDelete;
  final VoidCallback onDone;

  const _EditingActions({required this.onDelete, required this.onDone});

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: space2,
    children: [
      GpButton('Delete set', kind: BtnKind.dangerGhost, icon: Icons.delete_outline, onPressed: onDelete),
      GpButton('Done', kind: BtnKind.ghost, onPressed: onDone),
    ],
  );
}
