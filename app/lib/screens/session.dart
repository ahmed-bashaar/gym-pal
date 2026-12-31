import 'package:material_ui/material_ui.dart';

import '../data/day.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../logic/day_labels.dart';
import '../logic/set_text.dart';
import '../ui/app_scope.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'exercise_detail.dart';
import 'save_as_routine.dart';
import 'session_set_editor.dart';
import 'shell.dart' show openWorkout;

/// One finished workout: every set, editable in place.
class SessionScreen extends StatefulWidget {
  final Workout workout;

  const SessionScreen({super.key, required this.workout});

  @override
  State<SessionScreen> createState() => _SessionScreenState();
}

enum _MenuAction { saveAsRoutine, deleteWorkout }

class _SessionScreenState extends State<SessionScreen> {
  /// The set whose editor is open, at most one on the screen.
  LoggedSet? _editing;

  Future<void> _repeat(AppState appState) async {
    final workout = widget.workout;
    final routine = appState.routines[workout.routineId];
    final plan = routine == null ? null : appState.plan(workout.planId);
    appState.startWorkout(plan: plan, routine: routine, repeat: true);
    if (routine == null) {
      appState.addExercises([
        for (final WorkoutExercise(:exerciseId, :logged) in workout.exercises)
          if (logged.isNotEmpty && appState.exercises.containsKey(exerciseId)) exerciseId,
      ]);
    }
    await openWorkout(context);
  }

  Future<void> _saveAsRoutine(AppState appState) async {
    final saved = await saveAsRoutineFlow(context, appState, () => widget.workout);
    if (saved && mounted) showGpSnack(context, 'Saved to a routine');
  }

  void _delete(AppState appState) {
    final deleted = appState.deleteWorkout(widget.workout);
    showGpSnack(context, 'Workout deleted', action: 'Undo', onAction: () => appState.restoreWorkout(deleted));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final colors = context.gp;
    final workout = widget.workout;
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(space1, space2, space1, 0),
              child: Row(
                children: [
                  GpIconButton(Icons.arrow_back, label: 'Back', onPressed: () => Navigator.pop(context)),
                  const SizedBox(width: space2),
                  Expanded(
                    child: Text(
                      workout.routineNameSnapshot.toUpperCase(),
                      style: GpText.titleLg.copyWith(color: colors.ink),
                    ),
                  ),
                  PopupMenuButton<_MenuAction>(
                    tooltip: 'More',
                    icon: Icon(Icons.more_vert, color: colors.ink),
                    onSelected: (action) => switch (action) {
                      _MenuAction.saveAsRoutine => _saveAsRoutine(appState),
                      _MenuAction.deleteWorkout => _delete(appState),
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: _MenuAction.saveAsRoutine, child: Text('Save to a routine')),
                      PopupMenuItem(value: _MenuAction.deleteWorkout, child: Text('Delete workout')),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(space4, space1, space4, space4),
                children: [
                  Text(_metaText(appState, workout), style: GpText.body.copyWith(color: colors.inkMuted)),
                  for (final workoutExercise in workout.exercises)
                    if (workoutExercise.logged.isNotEmpty) ...[
                      const SizedBox(height: space4),
                      _ExerciseCard(
                        workout: workout,
                        workoutExercise: workoutExercise,
                        editing: _editing,
                        onEditingChanged: (loggedSet) => setState(() => _editing = loggedSet),
                        onDeleteWorkout: () => _delete(appState),
                      ),
                    ],
                ],
              ),
            ),
            if (appState.active == null)
              Padding(
                padding: const EdgeInsets.all(space4),
                child: GpButton('Repeat this workout', xl: true, onPressed: () => _repeat(appState)),
              ),
          ],
        ),
      ),
    );
  }
}

/// "Gym · Fri 4 Dec · 52 min · 18 sets · 2 new bests"
String _metaText(AppState appState, Workout workout) {
  final setCount = workout.loggedSets;
  final bestCount = newBestCount(workout);
  return [
    ?workoutPlanName(appState, workout),
    historyDay(parseDay(workout.localDate), appState.today),
    '${workoutMinutes(workout)} min',
    '$setCount ${setCount == 1 ? 'set' : 'sets'}',
    if (bestCount > 0) '$bestCount new ${bestCount == 1 ? 'best' : 'bests'}',
  ].join(' · ');
}

/// The plan's name now, or as it was when the plan has been deleted since.
String? workoutPlanName(AppState appState, Workout workout) =>
    appState.plan(workout.planId)?.name ?? workout.planNameSnapshot;

/// Duration in whole minutes, at least 1.
int workoutMinutes(Workout workout) {
  final finishedAt = workout.finishedAt ?? workout.startedAt;
  final minutes = (finishedAt.difference(workout.startedAt).inSeconds / 60).round();
  return minutes < 1 ? 1 : minutes;
}

int newBestCount(Workout workout) =>
    workout.exercises.expand((workoutExercise) => workoutExercise.logged).where((loggedSet) => loggedSet.pr).length;

/// Exercise name over its sets, with the editor under the set being changed.
class _ExerciseCard extends StatelessWidget {
  final Workout workout;
  final WorkoutExercise workoutExercise;
  final LoggedSet? editing;
  final ValueChanged<LoggedSet?> onEditingChanged;
  final VoidCallback onDeleteWorkout;

  const _ExerciseCard({
    required this.workout,
    required this.workoutExercise,
    required this.editing,
    required this.onEditingChanged,
    required this.onDeleteWorkout,
  });

  @override
  Widget build(BuildContext context) {
    final exercise = AppScope.of(context).exercise(workoutExercise.exerciseId);
    return GpCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ExerciseName(exercise),
          for (final (i, loggedSet) in workoutExercise.logged.indexed) ...[
            const SizedBox(height: space2),
            _SetRow(
              exercise: exercise,
              loggedSet: loggedSet,
              setNumber: i + 1,
              isEditing: loggedSet == editing,
              onTap: () => onEditingChanged(loggedSet == editing ? null : loggedSet),
            ),
            if (loggedSet == editing) ...[
              const SizedBox(height: space2),
              SessionSetEditor(
                workout: workout,
                workoutExercise: workoutExercise,
                loggedSet: loggedSet,
                onClose: () => onEditingChanged(null),
                onDeleteWorkout: onDeleteWorkout,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// Opens the Exercise detail sheet.
class _ExerciseName extends StatelessWidget {
  final Exercise exercise;

  const _ExerciseName(this.exercise);

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: InkWell(
      onTap: () => showExerciseDetail(context, exercise.id),
      borderRadius: BorderRadius.circular(radiusSm),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: tapMin),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(exercise.name, style: GpText.titleSm.copyWith(color: context.gp.ink)),
        ),
      ),
    ),
  );
}

class _SetRow extends StatelessWidget {
  final Exercise exercise;
  final LoggedSet loggedSet;
  final int setNumber;
  final bool isEditing;
  final VoidCallback onTap;

  const _SetRow({
    required this.exercise,
    required this.loggedSet,
    required this.setNumber,
    required this.isEditing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    final setText = formatSet(exercise, loggedSet, AppScope.of(context).units);
    return Semantics(
      button: true,
      selected: isEditing,
      label: 'Set $setNumber, $setText${loggedSet.pr ? ', new best' : ''}. Edit',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: colors.doneSoft,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSm),
          side: isEditing ? BorderSide(color: colors.ink, width: 2) : BorderSide.none,
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(radiusSm),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: tapGym),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: space3, vertical: space2),
              child: Row(
                children: [
                  // minWidth, not width: at 200% text "10" must not split in two.
                  Container(
                    constraints: const BoxConstraints(minWidth: 28),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: Text(
                      '$setNumber',
                      textAlign: TextAlign.center,
                      style: GpText.numMd.copyWith(color: colors.ink, fontSize: 18),
                    ),
                  ),
                  const SizedBox(width: space3),
                  Expanded(
                    child: Text(setText, style: GpText.numMd.copyWith(color: colors.ink)),
                  ),
                  if (loggedSet.pr) ...[
                    const GpBadge('PR', pr: true, icon: Icons.emoji_events_outlined),
                    const SizedBox(width: space2),
                  ],
                  Icon(Icons.check, color: colors.done),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
