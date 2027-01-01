import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../logic/set_text.dart';
import '../logic/workout_progress.dart';
import '../platform/notifications.dart';
import '../ui/widgets.dart';
import 'workout_session.dart';

/// Rest that ended longer ago than this ended while the app was in the background.
const _lateAlertSeconds = 5;

/// Starts or moves the rest countdown and keeps the background alert in step.
void setRest(AppState appState, Workout workout, DateTime restEnd, {int? totalSeconds}) {
  _storeRestEnd(workout, restEnd, totalSeconds: totalSeconds);
  reminderSync.scheduleRest(restEnd, appState.restAlert);
}

/// Ends the rest countdown and its background alert.
void clearRest(Workout workout) {
  _storeRestEnd(workout, null);
  reminderSync.cancelRest();
}

void _storeRestEnd(Workout workout, DateTime? restEnd, {int? totalSeconds}) {
  final session = sessionFor(workout);
  session.restEnd = restEnd;
  session.restAlertHandled = false;
  if (totalSeconds != null) session.restTotalSeconds = totalSeconds;
  saveSession(workout);
}

/// In-app rest-over alert; called by every visible workout ticker (screen,
/// Resume bar, Resume card) so it also fires while minimized.
void checkRestAlert(AppState appState, Workout workout) {
  final session = sessionFor(workout);
  syncOngoingNotification(appState, workout);

  final restEnd = session.restEnd;
  if (restEnd == null || session.restAlertHandled || DateTime.now().isBefore(restEnd)) return;
  session.restAlertHandled = true;

  // Back from the background long after: the notification already did the job.
  if (DateTime.now().difference(restEnd).inSeconds > _lateAlertSeconds) return;
  _alertRestOver(appState.restAlert);
}

Future<void> _alertRestOver(String restAlert) async {
  // The notification carries the sound and vibration, once; vibrate here only when it can't.
  final alerted = await reminderSync.restOverNow(restAlert);
  if (!alerted && restAlert != 'sound') HapticFeedback.heavyImpact();
}

/// Offers Android's "Alarms & reminders" switch, without which rest alerts can be late.
Future<void> askForOnTimeAlerts(BuildContext context) async {
  unawaited(reminderSync.markAskedOnTime());
  final wantsOnTime = await showGpConfirm(
    context,
    title: 'Buzz right when rest ends?',
    text: 'Turn on “Alarms & reminders” so it’s on time with the phone locked.',
    action: 'Open setting',
    cancel: 'Not now',
  );
  if (wantsOnTime) await reminderSync.requestOnTimeAlerts();
}

/// Keeps the ongoing workout notification in step (deduped, so cheap per tick).
void syncOngoingNotification(AppState appState, Workout workout) {
  if (workout.exercises.isEmpty) return;
  final session = sessionFor(workout);
  final exerciseIndex = currentExerciseIndex(workout);
  reminderSync.showOngoing(
    routine: workout.routineNameSnapshot,
    exercise: exerciseIndex + 1,
    total: workout.exercises.length,
    startedAt: workout.startedAt,
    restEnd: session.restEnd,
    next: _nextUp(appState, workout, exerciseIndex),
  );
}

/// The next set of the current exercise, or the next exercise's name once it is done; null when all are done.
String? _nextUp(AppState appState, Workout workout, int exerciseIndex) {
  final workoutExercise = workout.exercises[exerciseIndex];
  if (!isExerciseDone(workoutExercise)) {
    final draft = sessionFor(workout).currentDraft(appState, workoutExercise) ?? nextDraft(appState, workoutExercise);
    return formatSet(appState.exercise(workoutExercise.exerciseId), draft, appState.units);
  }

  final nextIndex = nextOpenExerciseIndex(workout, exerciseIndex);
  if (nextIndex == null) return null;
  return appState.exercise(workout.exercises[nextIndex].exerciseId).name;
}

/// Takes down the rest alert and the ongoing notification when the workout ends.
void cancelWorkoutNotifications() {
  reminderSync.cancelRest();
  reminderSync.cancelOngoing();
}
