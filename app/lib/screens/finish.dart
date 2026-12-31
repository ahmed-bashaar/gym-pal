import 'dart:math';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../data/day.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../logic/compare_to_last.dart';
import '../logic/exercise_history.dart';
import '../logic/number_format.dart';
import '../logic/schedule.dart';
import '../logic/set_text.dart';
import '../logic/targets.dart';
import '../logic/units.dart';
import '../logic/workout_clock.dart';
import '../ui/app_scope.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'save_as_routine.dart';

/// Shows the Finish summary sheet over the workout. Returns true when the
/// workout was saved (the caller then pops the workout route), false on Keep going / back.
Future<bool> showFinishSheet(BuildContext context) async {
  final isSaved = await showGpSheet<bool>(context, builder: (_) => const _FinishSheet());
  return isSaved ?? false;
}

/// "3 × 8 @ 82.5 kg", "3 × 10", "3 × 10 + 10 kg", "3 × 0:45", "20:00".
String finishSetsLine(Exercise exercise, List<LoggedSet> sets, [String units = 'kg']) {
  switch (exercise.type) {
    case SetType.weightReps:
      return '${sets.length} × ${_fewestReps(sets)} @ ${formatWeightWithUnit(topWeight(sets), units)}';
    case SetType.repsOnly:
      final addedKg = sets.first.weight ?? 0;
      final addedWeight = addedKg > 0 ? ' + ${formatWeightWithUnit(addedKg, units)}' : '';
      return '${sets.length} × ${_fewestReps(sets)}$addedWeight';
    case SetType.hold:
      final shortestSeconds = sets.map((loggedSet) => loggedSet.seconds ?? 0).reduce(min);
      return '${sets.length} × ${formatSeconds(shortestSeconds)}';
    case SetType.timeDistance:
      return formatSet(exercise, sets.first, units);
  }
}

int _fewestReps(List<LoggedSet> sets) => sets.map((loggedSet) => loggedSet.reps ?? 0).reduce(min);

class _FinishSheet extends StatelessWidget {
  const _FinishSheet();

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final colors = context.gp;
    final workout = appState.active;
    if (workout == null) return const SizedBox();

    final plan = appState.plan(workout.planId);
    final loggedExercises = [
      for (final workoutExercise in workout.exercises)
        if (workoutExercise.logged.isNotEmpty) workoutExercise,
    ];
    final openExercises = [
      for (final workoutExercise in workout.exercises)
        if (!workoutExercise.skipped && workoutExercise.planned > workoutExercise.logged.length) workoutExercise,
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(space4, 0, space4, space4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (openExercises.isNotEmpty) ...[_UnloggedNotice(openExercises), const SizedBox(height: space4)],
                Text('${workout.routineNameSnapshot} done', style: GpText.title.copyWith(color: colors.ink)),
                const SizedBox(height: space3),
                _Totals(workout: workout, exerciseCount: loggedExercises.length),
                if (plan != null) ...[const SizedBox(height: space4), _PlanProgress(plan: plan, workout: workout)],
                const SizedBox(height: space4),
                if (loggedExercises.isNotEmpty) _ExerciseResults(loggedExercises, planId: workout.planId),
              ],
            ),
          ),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(space4, 0, space4, space4), child: _SaveButtons(workout)),
      ],
    );
  }
}

/// "2 sets not logged on Squat", with the way back to the workout.
class _UnloggedNotice extends StatelessWidget {
  final List<WorkoutExercise> openExercises;

  const _UnloggedNotice(this.openExercises);

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final colors = context.gp;

    var setCount = 0;
    for (final workoutExercise in openExercises) {
      setCount += workoutExercise.planned - workoutExercise.logged.length;
    }
    final setWord = setCount == 1 ? 'set' : 'sets';
    final onExercise = openExercises.length == 1 ? ' on ${appState.exercise(openExercises.first.exerciseId).name}' : '';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(space3),
      decoration: BoxDecoration(color: colors.surface2, borderRadius: BorderRadius.circular(radiusMd)),
      // Wrap: at large text "Keep going" drops below the line instead of overflowing.
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: space2,
        runSpacing: space2,
        children: [
          Text('$setCount $setWord not logged$onExercise', style: GpText.bodyStrong.copyWith(color: colors.ink)),
          GpButton('Keep going', kind: BtnKind.secondary, onPressed: () => Navigator.pop(context, false)),
        ],
      ),
    );
  }
}

/// Time, exercises and sets.
class _Totals extends StatelessWidget {
  final Workout workout;
  final int exerciseCount;

  const _Totals({required this.workout, required this.exerciseCount});

  @override
  Widget build(BuildContext context) {
    final duration = AppScope.of(context).now.difference(workout.startedAt);

    return Wrap(
      runSpacing: space2,
      children: [
        _Total(formatClock(duration), 'time'),
        _Total('$exerciseCount', exerciseCount == 1 ? 'exercise' : 'exercises'),
        _Total('${workout.loggedSets}', workout.loggedSets == 1 ? 'set' : 'sets'),
      ],
    );
  }
}

class _Total extends StatelessWidget {
  final String value;
  final String label;

  const _Total(this.value, this.label);

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;

    return Padding(
      padding: const EdgeInsets.only(right: space8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: GpText.numMd.copyWith(color: colors.ink)),
          Text(label, style: GpText.caption.copyWith(color: colors.inkMuted)),
        ],
      ),
    );
  }
}

/// The plan's week count and what comes next, as they will be once [workout] is saved.
class _PlanProgress extends StatelessWidget {
  final Plan plan;
  final Workout workout;

  const _PlanProgress({required this.plan, required this.workout});

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final colors = context.gp;

    final savedWorkout = _asSaved(workout, appState.now);
    final allWorkouts = [...appState.workouts, savedWorkout];
    // A workout belongs to the day it started, even if Finish is after midnight.
    final startDay = parseDay(workout.localDate);
    final weekCount = weekCountLabel(plan, allWorkouts, startDay, weekFirstDay: appState.weekFirstDay);

    // A copy: the real plan only moves on when the workout is saved.
    final planAfter = Plan.fromJson(plan.toJson());
    advanceRotation(planAfter, savedWorkout);
    final statusAfter = planStatus(planAfter, allWorkouts, startDay, weekFirstDay: appState.weekFirstDay);
    final nextRoutineName = appState.routines[planAfter.nextRoutineId]!.name;
    // Counted from the start day, but "Today"/"Tomorrow" is said from the real today.
    final next = nextLine(planAfter, statusAfter, appState.today, nextRoutineName);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(space3),
      decoration: BoxDecoration(color: colors.surface2, borderRadius: BorderRadius.circular(radiusMd)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(kitIcon(plan.kit), size: 20, color: colors.ink),
          const SizedBox(width: space2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${plan.name} · $weekCount', style: GpText.bodyStrong.copyWith(color: colors.ink)),
                Text(next, style: GpText.body.copyWith(color: colors.ink)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static Workout _asSaved(Workout workout, DateTime finishedAt) => Workout(
    id: workout.id,
    planId: workout.planId,
    routineId: workout.routineId,
    routineNameSnapshot: workout.routineNameSnapshot,
    localDate: workout.localDate,
    startedAt: workout.startedAt,
    finishedAt: finishedAt,
    exercises: workout.exercises,
    repeat: workout.repeat,
  );
}

/// One row per logged exercise: its sets and how they compare with last time.
class _ExerciseResults extends StatelessWidget {
  final List<WorkoutExercise> loggedExercises;
  final String? planId;

  const _ExerciseResults(this.loggedExercises, {required this.planId});

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final colors = context.gp;

    return Container(
      decoration: BoxDecoration(color: colors.surface2, borderRadius: BorderRadius.circular(radiusMd)),
      child: Column(
        children: [
          for (final (i, workoutExercise) in loggedExercises.indexed) ...[
            if (i > 0) Divider(height: 1, color: colors.line),
            _ExerciseRow(workoutExercise, lastSets: _lastSets(appState, workoutExercise.exerciseId)),
          ],
        ],
      ),
    );
  }

  /// The last session's sets the target is based on (same plan, else global).
  List<LoggedSet>? _lastSets(AppState appState, String exerciseId) {
    final sessions = history(exerciseId, appState.workouts);
    for (final (workout, workoutExercise) in sessions) {
      if (planId != null && workout.planId == planId) return workoutExercise.logged;
    }
    return sessions.firstOrNull?.$2.logged;
  }
}

class _ExerciseRow extends StatelessWidget {
  final WorkoutExercise workoutExercise;
  final List<LoggedSet>? lastSets;

  const _ExerciseRow(this.workoutExercise, {required this.lastSets});

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final colors = context.gp;
    final exercise = appState.exercise(workoutExercise.exerciseId);
    final vsLast = compareToLast(exercise, workoutExercise.logged, lastSets);
    final hasPr = workoutExercise.logged.any((loggedSet) => loggedSet.pr);
    final setsLine = finishSetsLine(exercise, workoutExercise.logged, appState.units);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: space3, vertical: space2),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(exercise.name, style: GpText.bodyStrong.copyWith(color: colors.ink)),
                Text(
                  vsLast == VsLast.first ? '$setsLine · First time' : setsLine,
                  style: GpText.caption.copyWith(color: colors.inkMuted),
                ),
              ],
            ),
          ),
          if (hasPr) ...[
            const GpBadge('PR', pr: true, icon: Icons.emoji_events_outlined),
            const SizedBox(width: space2),
          ],
          // The icon's label carries the comparison for screen readers.
          if (vsLast == VsLast.better)
            Icon(Icons.arrow_upward, color: colors.ink, semanticLabel: 'Better than last time'),
          if (vsLast == VsLast.same) Icon(Icons.drag_handle, color: colors.ink, semanticLabel: 'Same as last time'),
        ],
      ),
    );
  }
}

/// Save workout, and the ways to keep its exercises as a routine that apply to it.
class _SaveButtons extends StatelessWidget {
  final Workout workout;

  const _SaveButtons(this.workout);

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final routine = appState.routines[workout.routineId];
    final keptExercises = AppState.keptExercises(workout);
    final isRoutineChanged = routine != null && !_hasSameExercises(routine, keptExercises);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GpButton('Save workout', xl: true, onPressed: () => _save(context, appState)),
        if (isRoutineChanged) ...[
          const SizedBox(height: space2),
          GpButton(
            'Update routine',
            kind: BtnKind.secondary,
            block: true,
            onPressed: workout.counts ? () => _updateRoutine(context, appState, routine, keptExercises) : null,
          ),
        ],
        if (workout.planId == null) ...[
          const SizedBox(height: space2),
          GpButton(
            'Save as routine',
            kind: BtnKind.secondary,
            block: true,
            onPressed: workout.counts ? () => _saveAsRoutine(context, appState) : null,
          ),
        ],
      ],
    );
  }

  static bool _hasSameExercises(Routine routine, List<WorkoutExercise> keptExercises) => listEquals(
    [for (final workoutExercise in keptExercises) workoutExercise.exerciseId],
    [for (final slot in routine.exercises) slot.exerciseId],
  );

  void _save(BuildContext context, AppState appState) {
    appState.finishActive();
    Navigator.pop(context, true);
  }

  void _updateRoutine(BuildContext context, AppState appState, Routine routine, List<WorkoutExercise> keptExercises) {
    final savedWorkout = appState.finishActive();
    if (savedWorkout != null) appState.updateRoutine(routine, keptExercises);
    Navigator.pop(context, true);
  }

  Future<void> _saveAsRoutine(BuildContext context, AppState appState) async {
    final isSaved = await saveAsRoutineFlow(context, appState, appState.finishActive);
    if (isSaved && context.mounted) Navigator.pop(context, true);
  }
}
