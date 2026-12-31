import 'package:material_ui/material_ui.dart';

import '../data/day.dart';
import '../data/models.dart';
import '../data/muscle_map.dart';
import '../logic/best_set.dart';
import '../logic/day_labels.dart';
import '../logic/exercise_history.dart';
import '../logic/exercise_labels.dart';
import '../logic/number_format.dart';
import '../logic/set_text.dart';
import '../logic/units.dart';
import '../ui/app_scope.dart';
import '../ui/form_preview.dart';
import '../ui/muscle_thumb.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'exercise_settings.dart';

/// Exercise detail, the same sheet everywhere: how-to, target, best set, the
/// last 5 sessions and the per-exercise settings row.
Future<void> showExerciseDetail(BuildContext context, String exerciseId) =>
    showGpSheet<void>(context, full: true, builder: (_) => _ExerciseDetail(exerciseId));

class _ExerciseDetail extends StatelessWidget {
  final String exerciseId;

  const _ExerciseDetail(this.exerciseId);

  @override
  Widget build(BuildContext context) {
    final exercise = AppScope.of(context).exercise(exerciseId);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(space4, 0, space4, space6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SheetTitleRow(exercise.name, overline: equipmentLabel[exercise.equipment]),
            Center(child: FormPreview(exercise, size: 200)),
            const SizedBox(height: space3),
            if (exercise.cues.isNotEmpty) _HowTo(exercise),
            if (exercise.type != SetType.timeDistance) ...[const SizedBox(height: space4), ExerciseSettings(exercise)],
            const SizedBox(height: space6),
            _PastSessions(exercise),
          ],
        ),
      ),
    );
  }
}

/// Numbered cues, the common mistake and the muscles worked.
class _HowTo extends StatelessWidget {
  static const _maxCues = 3;

  final Exercise exercise;

  const _HowTo(this.exercise);

  @override
  Widget build(BuildContext context) {
    final textStyle = GpText.body.copyWith(color: context.gp.ink);
    final muscles = musclesOf(exercise.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Overline('How to'),
        const SizedBox(height: space2),
        for (final (i, cue) in exercise.cues.take(_maxCues).indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: space2),
            child: Text('${i + 1}. $cue', style: textStyle),
          ),
        if (exercise.mistake != null)
          Text.rich(
            TextSpan(
              style: textStyle,
              children: [
                const TextSpan(
                  text: 'Common mistake: ',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: exercise.mistake),
              ],
            ),
          ),
        if (muscles.isNotEmpty) ...[const SizedBox(height: space3), _MusclesWorked(muscles)],
      ],
    );
  }
}

class _MusclesWorked extends StatelessWidget {
  final List<String> muscles;

  const _MusclesWorked(this.muscles);

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    return Semantics(
      label: 'Works: ${muscles.join(', ')}',
      excludeSemantics: true,
      child: Row(
        children: [
          FocusThumb(muscles, size: 64),
          const SizedBox(width: space3),
          Expanded(
            child: Wrap(
              spacing: space2,
              runSpacing: space2,
              children: [
                for (final muscle in muscles)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: space2, vertical: space1),
                    decoration: BoxDecoration(
                      border: Border.all(color: colors.lineStrong, width: 1.5),
                      borderRadius: BorderRadius.circular(radiusSm),
                    ),
                    child: Text(muscle, style: GpText.caption.copyWith(color: colors.ink)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Next target, best set and the last sessions.
class _PastSessions extends StatelessWidget {
  static const _maxShown = 5;

  final Exercise exercise;

  const _PastSessions(this.exercise);

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final colors = context.gp;
    final sessions = history(exercise.id, appState.workouts);
    if (sessions.isEmpty) {
      return Center(
        child: Text('Not done yet', style: GpText.titleSm.copyWith(color: colors.ink)),
      );
    }

    final numberStyle = GpText.numMd.copyWith(color: colors.ink);
    final best = bestSet(exercise, sessions.expand((session) => session.$2.logged));
    final (lastWorkout, _) = sessions.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (exercise.type != SetType.timeDistance) ...[
          const Overline('Next target'),
          Text(_nextTargetText(context, lastWorkout), style: numberStyle),
          const SizedBox(height: space4),
        ],
        const Overline('Best set'),
        Text(formatSet(exercise, best, appState.units), style: numberStyle),
        const SizedBox(height: space4),
        const Overline('Last sessions'),
        const SizedBox(height: space2),
        // Sheets are already surface, so the list sits on surface2.
        Container(
          decoration: BoxDecoration(color: colors.surface2, borderRadius: BorderRadius.circular(radiusLg)),
          child: Column(
            children: [
              for (final (i, (workout, session)) in sessions.take(_maxShown).indexed) ...[
                if (i > 0) Divider(height: 1, thickness: 1, color: colors.line),
                _SessionRow(
                  exercise,
                  workout: workout,
                  session: session,
                  sessionBefore: sessions.elementAtOrNull(i + 1)?.$2,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// Uses the last session's slot and plan, so this matches what the workout prefills.
  String _nextTargetText(BuildContext context, Workout lastWorkout) {
    final appState = AppScope.of(context);
    final target = appState.targetFor(
      exercise.id,
      slot: appState.slotFor(lastWorkout, exercise.id),
      planId: lastWorkout.planId,
    );
    return switch (exercise.type) {
      SetType.weightReps => '${formatWeightWithUnit(target.weight ?? 0, appState.units)} × ${target.reps}',
      SetType.repsOnly => formatSet(exercise, LoggedSet(reps: target.reps, weight: target.weight), appState.units),
      SetType.hold || SetType.timeDistance => formatSeconds(target.seconds ?? 0),
    };
  }
}

/// Day, sets and whether the best set was better than in [sessionBefore].
class _SessionRow extends StatelessWidget {
  final Exercise exercise;
  final Workout workout;
  final WorkoutExercise session;
  final WorkoutExercise? sessionBefore;

  const _SessionRow(this.exercise, {required this.workout, required this.session, required this.sessionBefore});

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final colors = context.gp;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: tapGym),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: space4, vertical: space2),
        child: Row(
          children: [
            Expanded(
              child: Text(
                historyDay(parseDay(workout.localDate), appState.today),
                style: GpText.bodyStrong.copyWith(color: colors.ink),
              ),
            ),
            const SizedBox(width: space2),
            Flexible(
              child: Text(
                formatSets(exercise, session.logged, appState.units, showsUnit: false),
                textAlign: TextAlign.end,
                style: GpText.numMd.copyWith(color: colors.ink),
              ),
            ),
            SizedBox(
              width: space6,
              child: Align(alignment: Alignment.centerRight, child: _progressIcon(colors.ink)),
            ),
          ],
        ),
      ),
    );
  }

  /// Nothing for the first session, one worse than the time before, or cardio (see [compareToLast]).
  Widget? _progressIcon(Color color) {
    final before = sessionBefore;
    if (before == null || exercise.type == SetType.timeDistance) return null;

    final progress = compareSets(exercise, bestSet(exercise, session.logged), bestSet(exercise, before.logged));
    if (progress < 0) return null;
    if (progress == 0) {
      return Icon(Icons.drag_handle, size: 20, color: color, semanticLabel: 'Same as the time before');
    }
    return Icon(Icons.arrow_upward, size: 20, color: color, semanticLabel: 'Better than the time before');
  }
}
