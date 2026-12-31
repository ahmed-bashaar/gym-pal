import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../logic/set_text.dart';
import '../logic/workout_clock.dart';
import '../logic/workout_progress.dart';
import '../ui/app_scope.dart';
import '../ui/double_tap_guard.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'workout_alerts.dart';
import 'workout_session.dart';

/// How long the Go band stays after the rest is over.
const _goSeconds = 30;

const _restStep = Duration(seconds: 15);

bool isRestBandVisible(DateTime restEnd) => restEnd.difference(DateTime.now()).inSeconds >= -_goSeconds;

/// The rest countdown with its buttons, then "GO" once the rest is over.
class RestBand extends StatelessWidget {
  final Workout workout;
  final DateTime restEnd;

  /// Called after a button moved or ended the rest.
  final VoidCallback onChanged;

  const RestBand({super.key, required this.workout, required this.restEnd, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final left = restEnd.difference(DateTime.now());
    final isOver = left.inMilliseconds <= 0;
    if (isOver) return _GoBand(nextUp: _nextUp(appState, workout, isResting: false));

    final colors = context.gp;
    final restTotalSeconds = sessionFor(workout).restTotalSeconds;
    final shareLeft = restTotalSeconds == 0 ? 0.0 : left.inMilliseconds / (restTotalSeconds * 1000);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(space3, space3, space3, 0),
      decoration: BoxDecoration(color: colors.restSoft, borderRadius: BorderRadius.circular(radiusMd)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: space2,
            runSpacing: space2,
            children: [
              _Countdown(left: left, nextUp: _nextUp(appState, workout, isResting: true)),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _RestButton(
                    tooltip: 'Rest 15 seconds less',
                    onTap: () => _shortenRest(appState),
                    child: Text('−15', style: GpText.label.copyWith(color: colors.ink)),
                  ),
                  const SizedBox(width: space2),
                  _RestButton(
                    tooltip: 'Rest 15 seconds more',
                    onTap: () => _extendRest(appState),
                    child: Text('+15', style: GpText.label.copyWith(color: colors.ink)),
                  ),
                  const SizedBox(width: space2),
                  _RestButton(
                    tooltip: 'Skip rest',
                    onTap: () => _skipRest(context),
                    child: Icon(Icons.skip_next, color: colors.ink),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: space2),
          LinearProgressIndicator(
            value: shareLeft.clamp(0.0, 1.0),
            color: colors.rest,
            backgroundColor: Colors.transparent,
            minHeight: 4,
          ),
        ],
      ),
    );
  }

  void _shortenRest(AppState appState) {
    setRest(appState, workout, restEnd.subtract(_restStep));
    onChanged();
  }

  void _extendRest(AppState appState) {
    final totalSeconds = sessionFor(workout).restTotalSeconds + _restStep.inSeconds;
    setRest(appState, workout, restEnd.add(_restStep), totalSeconds: totalSeconds);
    onChanged();
  }

  void _skipRest(BuildContext context) {
    // The snackbar's Undo drops to where this button was.
    DoubleTapGuard.ignoreSecondTap(context);
    clearRest(workout);
    onChanged();
  }
}

/// What comes after the rest: "Next: 82.5 kg × 8" while resting, "82.5 kg × 8" once it is over.
String _nextUp(AppState appState, Workout workout, {required bool isResting}) {
  final exerciseIndex = currentExerciseIndex(workout);
  final workoutExercise = workout.exercises[exerciseIndex];

  if (!isExerciseDone(workoutExercise)) {
    final exercise = appState.exercise(workoutExercise.exerciseId);
    final draft = sessionFor(workout).draftFor(appState, workoutExercise);
    final nextSet = formatSet(exercise, draft, appState.units);
    return isResting ? 'Next: $nextSet' : nextSet;
  }

  final nextIndex = nextOpenExerciseIndex(workout, exerciseIndex);
  if (nextIndex == null) return 'Last one done';
  return 'Next: ${appState.exercise(workout.exercises[nextIndex].exerciseId).name}';
}

class _GoBand extends StatelessWidget {
  final String nextUp;

  const _GoBand({required this.nextUp});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(space3),
      decoration: BoxDecoration(color: colors.accent, borderRadius: BorderRadius.circular(radiusMd)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'GO',
            semanticsLabel: 'Rest over. Go',
            style: GpText.numLg.copyWith(color: colors.onAccent),
          ),
          Text(nextUp, style: GpText.caption.copyWith(color: colors.onAccent)),
        ],
      ),
    );
  }
}

class _Countdown extends StatelessWidget {
  final Duration left;
  final String nextUp;

  const _Countdown({required this.left, required this.nextUp});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    final timeLeft = formatRestLeft(left);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Overline('Rest', color: colors.rest),
        Semantics(
          label: 'Rest $timeLeft left',
          excludeSemantics: true,
          child: Text(timeLeft, style: GpText.numLg.copyWith(color: colors.ink)),
        ),
        Text(nextUp, style: GpText.caption.copyWith(color: colors.ink)),
      ],
    );
  }
}

class _RestButton extends StatelessWidget {
  final String tooltip;
  final VoidCallback onTap;
  final Widget child;

  const _RestButton({required this.tooltip, required this.onTap, required this.child});

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      color: context.gp.surface,
      borderRadius: BorderRadius.circular(radiusMd),
      child: InkWell(
        borderRadius: BorderRadius.circular(radiusMd),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: tapGym, minHeight: tapGym),
          child: Center(child: child),
        ),
      ),
    ),
  );
}
