import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../logic/number_format.dart';
import '../logic/set_text.dart';
import '../logic/workout_clock.dart';
import '../logic/workout_progress.dart';
import '../platform/notifications.dart';
import '../ui/app_scope.dart';
import '../ui/large_text.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'exercise_picker.dart';
import 'finish.dart';
import 'rest_band.dart';
import 'swap_sheet.dart';
import 'workout_alerts.dart';
import 'workout_exercise_card.dart';
import 'workout_session.dart';

/// A hold that ran this far past its target (app in the background) is not logged by itself.
const _holdGraceSeconds = 30;

const _shortScreenHeight = 480.0;

/// The rest band's buttons need half of this.
const _minWidthForSideBySide = 480.0;

/// True on a phone held sideways and in split screen.
bool _isShortScreen(BuildContext context) => MediaQuery.sizeOf(context).height < _shortScreenHeight;

/// The one confirm for throwing away the workout in progress (Train and Workout).
Future<bool> confirmDeleteWorkout(BuildContext context) => showGpConfirm(
  context,
  title: 'Discard this workout?',
  text: 'The sets you logged will be lost.',
  action: 'Discard',
  danger: true,
);

/// The workout in progress, one exercise at a time (focus mode).
class WorkoutScreen extends StatefulWidget {
  const WorkoutScreen({super.key});

  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen> {
  Timer? _ticker;

  /// The logged set the steppers change; null while they set up the next one.
  LoggedSet? _editingSet;

  /// A hold that ended before this is not logged by itself either (minimized, killed): nobody saw it end.
  final _openedAt = DateTime.now();

  final _scrollController = ScrollController();

  /// Two for a moment when Resume is tapped while the minimized screen is still sliding away:
  /// closing that one must not let the phone's screen go off.
  static int _openScreens = 0;

  @override
  void initState() {
    super.initState();
    _openScreens++;
    // The web build is a preview only; its wakelock loader throws uncaught JS errors.
    if (!kIsWeb && AppScope.read(context).keepScreenOn) {
      WakelockPlus.enable().catchError((_) {});
    }
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _askForNotificationsOnce();
      if (mounted) await _pickFirstExercises();
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _scrollController.dispose();
    _openScreens--;
    if (!kIsWeb && _openScreens == 0) WakelockPlus.disable().catchError((_) {});
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final colors = context.gp;
    final workout = appState.active;
    // Dropped or finished: the route is about to pop.
    if (workout == null || workout.exercises.isEmpty) return Scaffold(backgroundColor: colors.bg);

    final exerciseIndex = currentExerciseIndex(workout);
    final workoutExercise = workout.exercises[exerciseIndex];
    final draft = sessionFor(workout).draftFor(appState, workoutExercise);
    final isEditingThisExercise = workoutExercise.logged.contains(_editingSet);
    syncOngoingNotification(appState, workout);

    // A header that stays on top would leave too little room for the exercise.
    final headerScrolls = _isShortScreen(context) || usesLargeText(context);
    final header = _WorkoutHeader(
      workout: workout,
      exerciseIndex: exerciseIndex,
      onFinish: () => _finish(workout),
      onDiscard: () => _discard(appState, workout),
    );

    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            if (!headerScrolls) header,
            Expanded(
              child: ListView(
                controller: _scrollController,
                padding: const EdgeInsets.only(bottom: space6),
                children: [
                  if (headerScrolls) header,
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: space4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (workout.loggedSets == 0) ...[
                          GpButton(
                            'Not this one?',
                            semantic: 'Not this one? Back to Train',
                            kind: BtnKind.ghost,
                            onPressed: () => _dropWorkout(appState),
                          ),
                          const SizedBox(height: space2),
                        ],
                        WorkoutExerciseCard(
                          workout: workout,
                          workoutExercise: workoutExercise,
                          draft: draft,
                          editing: isEditingThisExercise ? _editingSet : null,
                          onSwap: () => _swap(appState, workout, workoutExercise),
                          onValuesChanged: () => setState(() {}),
                          onTapLoggedSet: (loggedSet) => _toggleEditing(workout, loggedSet),
                          onStopEditing: () => setState(() => _editingSet = null),
                        ),
                        const SizedBox(height: space4),
                        for (final (i, other) in workout.exercises.indexed)
                          if (i != exerciseIndex) ...[
                            _CollapsedExercise(other, onTap: () => _showExercise(workout, i)),
                            const SizedBox(height: space2),
                          ],
                        GpButton(
                          'Add exercise',
                          kind: BtnKind.ghost,
                          icon: Icons.add,
                          onPressed: () => _addExercises(appState),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _PinnedPanel(
        workout: workout,
        mainAction: _mainAction(appState, workout, exerciseIndex),
        onRestChanged: () => setState(() {}),
      ),
    );
  }

  /// The pinned button: Log set → Next exercise → Finish workout.
  _MainAction _mainAction(AppState appState, Workout workout, int exerciseIndex) {
    final workoutExercise = workout.exercises[exerciseIndex];
    if (sessionFor(workout).holdStart != null) {
      return _MainAction(
        'Stop hold',
        icon: Icons.close,
        onPressed: () => _stopHold(appState, workout, workoutExercise),
      );
    }

    if (!isExerciseDone(workoutExercise)) {
      final setCount = '${workoutExercise.logged.length + 1} of ${workoutExercise.planned}';
      final isHold = appState.exercise(workoutExercise.exerciseId).type == SetType.hold;
      if (isHold) {
        return _MainAction('Start hold · $setCount', icon: Icons.play_arrow, onPressed: () => _startHold(workout));
      }
      return _MainAction('Log set $setCount', onPressed: () => _logSet(appState, workout, workoutExercise));
    }

    final nextIndex = nextOpenExerciseIndex(workout, exerciseIndex);
    if (nextIndex != null) {
      return _MainAction('Next exercise', onPressed: () => _showExercise(workout, nextIndex));
    }
    return _MainAction('Finish workout', onPressed: () => _finish(workout));
  }

  // Opening the screen

  /// Once ever, at the first workout: a plain reason before the system ask.
  /// Denied or not now: the rest timer still works in the app.
  Future<void> _askForNotificationsOnce() async {
    if (await reminderSync.shouldAskOnce() && mounted) {
      final isAllowed = await showGpConfirm(
        context,
        title: 'Show your rest timer on the lock screen?',
        text: 'One notification while you work out. Nothing else.',
        action: 'Allow',
        cancel: 'Not now',
      );
      await reminderSync.markAsked();
      if (isAllowed) await reminderSync.requestPermission();
    }

    // Its own once-only marker: also reached when notifications were allowed earlier.
    if (!await reminderSync.shouldAskOnTimeOnce() || !mounted) return;
    final wantsOnTime = await showGpConfirm(
      context,
      title: 'Buzz right when rest ends?',
      text: 'Turn on “Alarms & reminders” so it’s on time with the phone locked.',
      action: 'Open setting',
      cancel: 'Not now',
    );
    if (wantsOnTime) await reminderSync.requestOnTimeAlerts();
  }

  /// A free workout starts empty: opens the picker, and drops the workout when nothing is picked.
  Future<void> _pickFirstExercises() async {
    final appState = AppScope.read(context);
    final workout = appState.active;
    if (workout == null || workout.exercises.isNotEmpty) return;

    final pickedIds = await showExercisePicker(context);
    final activeNow = appState.active;
    if (!mounted || activeNow == null) return;

    if (pickedIds != null && pickedIds.isNotEmpty) {
      appState.addExercises(pickedIds);
    } else if (activeNow.exercises.isEmpty) {
      appState.dropActive();
      Navigator.pop(context);
    }
  }

  // Every second

  void _onTick() {
    if (!mounted) return;
    final appState = AppScope.read(context);
    final workout = appState.active;
    if (workout == null) return;

    checkRestAlert(appState, workout);
    _checkHoldEnd(appState, workout);
    setState(() {});
  }

  void _checkHoldEnd(AppState appState, Workout workout) {
    final session = sessionFor(workout);
    final holdStart = session.holdStart;
    final heldSeconds = session.heldSeconds;
    if (holdStart == null || heldSeconds == null || workout.exercises.isEmpty) return;

    final workoutExercise = workout.exercises[currentExerciseIndex(workout)];
    final targetSeconds = session.draftFor(appState, workoutExercise).seconds ?? 0;
    if (heldSeconds < targetSeconds) return;

    final holdEnd = holdStart.add(holdGetReady + Duration(seconds: targetSeconds));
    final endedUnseen = holdEnd.isBefore(_openedAt) || heldSeconds >= targetSeconds + _holdGraceSeconds;
    if (endedUnseen) {
      _askToLogHold(appState, workout, workoutExercise, targetSeconds);
    } else {
      _logHold(appState, workout, workoutExercise, targetSeconds);
    }
  }

  // Holds

  void _setHoldStart(Workout workout, DateTime? holdStart) {
    final session = sessionFor(workout);
    if (session.holdStart == holdStart) return;
    session.holdStart = holdStart;
    saveSession(workout);
  }

  /// For what the user opens instead of holding on: the hold must not log itself behind it.
  void _cancelHold(Workout workout) => setState(() => _setHoldStart(workout, null));

  void _startHold(Workout workout) => setState(() {
    _editingSet = null;
    // The hold started early: a "rest over" alert in the middle of it would only disturb.
    if (sessionFor(workout).restEnd != null) clearRest(workout);
    _setHoldStart(workout, DateTime.now());
  });

  void _stopHold(AppState appState, Workout workout, WorkoutExercise workoutExercise) {
    final session = sessionFor(workout);
    final heldSeconds = session.heldSeconds ?? 0;
    final targetSeconds = session.draftFor(appState, workoutExercise).seconds ?? 0;
    if (heldSeconds > 0) {
      // Back from the background past the target, before the next tick noticed.
      _logHold(appState, workout, workoutExercise, math.min(heldSeconds, targetSeconds));
    } else {
      _cancelHold(workout);
    }
  }

  void _logHold(AppState appState, Workout workout, WorkoutExercise workoutExercise, int heldSeconds) {
    _setHoldStart(workout, null);
    _logSet(appState, workout, workoutExercise, heldSeconds: heldSeconds);
  }

  /// Back after a hold ended unseen (minimized, backgrounded, app killed):
  /// whether it was really held is unknown, so ask before logging the target.
  Future<void> _askToLogHold(
    AppState appState,
    Workout workout,
    WorkoutExercise workoutExercise,
    int targetSeconds,
  ) async {
    _setHoldStart(workout, null);
    final shouldLog = await showGpConfirm(
      context,
      title: 'Log the hold? ${formatSeconds(targetSeconds)}',
      text: 'The hold ended while Gym Pal was away.',
      action: 'Log',
      cancel: 'Discard',
    );
    if (!shouldLog || !mounted) return;

    final isStillInWorkout = appState.active == workout && workout.exercises.contains(workoutExercise);
    if (isStillInWorkout) _logSet(appState, workout, workoutExercise, heldSeconds: targetSeconds);
  }

  // Sets and exercises

  /// Logs the draft, with [heldSeconds] in place of its time after a hold, and starts the rest.
  void _logSet(AppState appState, Workout workout, WorkoutExercise workoutExercise, {int? heldSeconds}) {
    final exercise = appState.exercise(workoutExercise.exerciseId);
    final draft = sessionFor(workout).draftFor(appState, workoutExercise);
    final hasDistance = (draft.distanceKm ?? 0) > 0;
    final loggedSet = appState.logSet(
      workoutExercise,
      LoggedSet(
        weight: draft.weight,
        reps: draft.reps,
        seconds: heldSeconds ?? draft.seconds,
        distanceKm: hasDistance ? draft.distanceKm : null,
      ),
    );

    final isWorkoutDone = workout.exercises.every(isExerciseDone);
    if (exercise.type == SetType.timeDistance || isWorkoutDone) {
      clearRest(workout);
    } else {
      final restEnd = DateTime.now().add(Duration(seconds: exercise.restSec));
      setRest(appState, workout, restEnd, totalSeconds: exercise.restSec);
    }

    showGpSnack(
      context,
      loggedSet.pr
          ? 'New best · ${formatSet(exercise, loggedSet, appState.units)}'
          : 'Set ${workoutExercise.logged.length} logged',
      action: 'Undo',
      onAction: () {
        // The snackbar can outlive the workout (discarded from Train) or the set (Delete set).
        if (appState.active != workout || !workoutExercise.logged.contains(loggedSet)) return;
        appState.deleteSet(workoutExercise, loggedSet);
        clearRest(workout);
      },
    );
    setState(() => _editingSet = null);
  }

  void _toggleEditing(Workout workout, LoggedSet loggedSet) => setState(() {
    _setHoldStart(workout, null);
    _editingSet = identical(_editingSet, loggedSet) ? null : loggedSet;
  });

  void _showExercise(Workout workout, int exerciseIndex) {
    setState(() {
      _editingSet = null;
      sessionFor(workout)
        ..exerciseIndex = exerciseIndex
        ..holdStart = null;
      saveSession(workout);
    });
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
  }

  Future<void> _addExercises(AppState appState) async {
    final pickedIds = await showExercisePicker(context);
    if (pickedIds != null && pickedIds.isNotEmpty && appState.active != null) appState.addExercises(pickedIds);
  }

  Future<void> _swap(AppState appState, Workout workout, WorkoutExercise workoutExercise) async {
    _cancelHold(workout);
    final choice = await showSwapSheet(context, workoutExercise);
    if (!mounted || choice == null || appState.active != workout) return;

    final replacementId = choice.exerciseId;
    if (replacementId == null) {
      _skipExercise(appState, workout, workoutExercise);
    } else {
      _replaceExercise(appState, workout, workoutExercise, replacementId, always: choice.always);
    }
  }

  void _skipExercise(AppState appState, Workout workout, WorkoutExercise workoutExercise) {
    appState.skipExercise(workoutExercise);

    final nextIndex = nextOpenExerciseIndex(workout, workout.exercises.indexOf(workoutExercise));
    if (nextIndex != null) {
      _showExercise(workout, nextIndex);
    } else {
      clearRest(workout);
    }

    showGpSnack(
      context,
      '${appState.exercise(workoutExercise.exerciseId).name} skipped',
      action: 'Undo',
      onAction: () {
        if (appState.active != workout || !workout.exercises.contains(workoutExercise)) return;
        unskipExercise(appState, workoutExercise);
        if (mounted) _showExercise(workout, workout.exercises.indexOf(workoutExercise));
      },
    );
  }

  void _replaceExercise(
    AppState appState,
    Workout workout,
    WorkoutExercise workoutExercise,
    String replacementId, {
    required bool always,
  }) {
    appState.swapExercise(workoutExercise, replacementId, always: always);
    saveSession(workout); // the saved draft was for the old exercise

    final name = appState.exercise(replacementId).name;
    final changedRoutine = always ? appState.routines[workout.routineId] : null;
    showGpSnack(context, changedRoutine == null ? '$name for today' : '$name is now in ${changedRoutine.name}');
  }

  // Leaving the workout

  Future<void> _finish(Workout workout) async {
    _cancelHold(workout);
    final isSaved = await showFinishSheet(context);
    if (!isSaved || !mounted) return;
    cancelWorkoutNotifications();
    _close();
  }

  Future<void> _discard(AppState appState, Workout workout) async {
    _cancelHold(workout);
    final isConfirmed = await confirmDeleteWorkout(context);
    if (isConfirmed && mounted) _dropWorkout(appState);
  }

  void _dropWorkout(AppState appState) {
    cancelWorkoutNotifications();
    appState.dropActive();
    _close();
  }

  void _close() {
    // A set's Undo must not outlive the workout it belongs to.
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    Navigator.pop(context);
  }
}

class _MainAction {
  final String label;
  final IconData? icon;
  final VoidCallback onPressed;

  const _MainAction(this.label, {this.icon, required this.onPressed});
}

/// Minimize, the elapsed time and routine name, Finish and the More menu.
class _WorkoutHeader extends StatelessWidget {
  final Workout workout;
  final int exerciseIndex;
  final VoidCallback onFinish;
  final VoidCallback onDiscard;

  const _WorkoutHeader({
    required this.workout,
    required this.exerciseIndex,
    required this.onFinish,
    required this.onDiscard,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    final elapsed = formatClock(DateTime.now().difference(workout.startedAt));

    final minimize = GpIconButton(
      Icons.keyboard_arrow_down,
      label: 'Minimize',
      onPressed: () => Navigator.pop(context),
    );
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Overline('$elapsed · ${exerciseIndex + 1} of ${workout.exercises.length}'),
        Text(workout.routineNameSnapshot, style: GpText.title.copyWith(color: colors.ink)),
      ],
    );
    final actions = [
      // A node of its own, or a screen reader reads the title as part of the button.
      Semantics(
        container: true,
        child: GpButton('Finish', kind: BtnKind.ghost, onPressed: onFinish),
      ),
      PopupMenuButton<int>(
        tooltip: 'More',
        icon: Icon(Icons.more_vert, color: colors.ink),
        // Not onSelected: turning the phone moves this button, and its answer would be lost.
        itemBuilder: (_) => [PopupMenuItem(onTap: onDiscard, child: const Text('Discard workout'))],
      ),
    ];

    // At large text the title gets its own line; squeezed between the buttons it grows too tall.
    return Padding(
      padding: const EdgeInsets.fromLTRB(space1, space2, space1, space2),
      child: usesLargeText(context)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [minimize, const Spacer(), ...actions]),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: space3),
                  child: title,
                ),
              ],
            )
          : Row(
              children: [
                minimize,
                Expanded(child: title),
                ...actions,
              ],
            ),
    );
  }
}

/// An exercise that is not on screen: its name and how far it is. Tapping it opens it.
class _CollapsedExercise extends StatelessWidget {
  final WorkoutExercise workoutExercise;
  final VoidCallback onTap;

  const _CollapsedExercise(this.workoutExercise, {required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    final exercise = AppScope.of(context).exercise(workoutExercise.exerciseId);
    final isSkipped = workoutExercise.skipped;
    final isComplete = !isSkipped && hasLoggedAllSets(workoutExercise);

    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(radiusMd),
      child: InkWell(
        borderRadius: BorderRadius.circular(radiusMd),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: tapGym),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: space4, vertical: space2),
            child: Row(
              children: [
                Expanded(
                  child: Text(exercise.name, style: GpText.body.copyWith(color: colors.ink)),
                ),
                Text(
                  isSkipped ? 'Skipped' : '${workoutExercise.logged.length}/${workoutExercise.planned}',
                  style: GpText.numMd.copyWith(color: isComplete ? colors.done : colors.inkMuted, fontSize: 18),
                ),
                if (isComplete) ...[
                  const SizedBox(width: space2),
                  Icon(Icons.check, color: colors.done, semanticLabel: 'Done'),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The bottom panel: the rest band while there is one, and the main button.
class _PinnedPanel extends StatelessWidget {
  final Workout workout;
  final _MainAction mainAction;
  final VoidCallback onRestChanged;

  const _PinnedPanel({required this.workout, required this.mainAction, required this.onRestChanged});

  @override
  Widget build(BuildContext context) {
    final restEnd = sessionFor(workout).restEnd;
    final restBand = restEnd == null || !isRestBandVisible(restEnd)
        ? null
        : SingleChildScrollView(
            child: RestBand(workout: workout, restEnd: restEnd, onChanged: onRestChanged),
          );
    final isSideBySide = _isShortScreen(context) && MediaQuery.sizeOf(context).width >= _minWidthForSideBySide;
    final button = GpButton(mainAction.label, xl: true, icon: mainAction.icon, onPressed: mainAction.onPressed);

    return Material(
      color: context.gp.surface,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(space4, space3, space4, space4),
          // At large text the rest band scrolls inside a capped panel so the set card keeps room.
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .45),
            child: isSideBySide
                ? Row(
                    children: [
                      // Stays without a rest too, so the button is not moved from under a double tap.
                      Expanded(child: restBand ?? const SizedBox()),
                      const SizedBox(width: space3),
                      // The scroll view keeps the button at its own height, not the panel's.
                      Expanded(child: SingleChildScrollView(child: button)),
                    ],
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (restBand != null) ...[Flexible(child: restBand), const SizedBox(height: space3)],
                      button,
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
