import 'package:flutter/foundation.dart' show visibleForTesting;

import '../data/models.dart';
import '../data/store.dart';
import '../logic/workout_progress.dart';
import '../platform/session_file.dart';

/// Time to get into position between "Start hold" and the hold itself.
const holdGetReady = Duration(seconds: 3);

/// Where the user is in the workout in progress. Lives outside the widget so
/// minimizing keeps the current exercise, the rest countdown (an end time, not
/// a ticking counter), a running hold and the next-set draft.
class WorkoutSession {
  WorkoutSession(this.workoutId);

  final String workoutId;

  /// Null until [currentExerciseIndex] picks one.
  int? exerciseIndex;

  DateTime? restEnd;
  int restTotalSeconds = 0;

  /// The in-app alert for the current rest was given, or is not needed.
  bool restAlertHandled = false;

  /// When "Start hold" was tapped; the hold itself starts [holdGetReady] later.
  DateTime? holdStart;

  /// Draft of the next set and the exercise it belongs to.
  WorkoutExercise? _draftOwner;
  LoggedSet? _draft;

  /// The units the weight of [_draft] is for: another unit has other weights that load.
  String? _draftUnits;

  bool get isResting => restEnd != null && restEnd!.isAfter(DateTime.now());

  /// Seconds held so far, negative while getting ready; null when no hold is running.
  int? get heldSeconds {
    final start = holdStart;
    if (start == null) return null;
    return DateTime.now().difference(start).inSeconds - holdGetReady.inSeconds;
  }

  /// The values Log set will log for [workoutExercise]: kept while the user stays on it, else started afresh.
  LoggedSet draftFor(AppState appState, WorkoutExercise workoutExercise) {
    final current = currentDraft(appState, workoutExercise);
    if (current != null) return current;

    final draft = nextDraft(appState, workoutExercise);
    _draftOwner = workoutExercise;
    _draft = draft;
    _draftUnits = appState.units;
    return draft;
  }

  /// The draft already begun for [workoutExercise], if any.
  LoggedSet? currentDraft(AppState appState, WorkoutExercise workoutExercise) {
    final draft = _draft;
    if (draft == null || !identical(_draftOwner, workoutExercise)) return null;

    if (_draftUnits != appState.units) {
      if (draft.weight != null) draft.weight = nextDraft(appState, workoutExercise).weight;
      _draftUnits = appState.units;
    }
    return draft;
  }

  Map<String, Object?> toJson(Workout workout) => {
    'workoutId': workoutId,
    'index': exerciseIndex,
    'restEnd': restEnd?.millisecondsSinceEpoch,
    'restTotal': restTotalSeconds,
    'holdStart': holdStart?.millisecondsSinceEpoch,
    if (_draft != null && _draftOwner != null) ...{
      'draftPos': workout.exercises.indexOf(_draftOwner!),
      'draft': _draft!.toJson(),
      'draftUnits': _draftUnits,
    },
  };

  void restore(Workout workout, Map<String, Object?> json) {
    exerciseIndex = (json['index'] as num?)?.toInt();
    restEnd = _dateTimeFromJson(json['restEnd']);
    restTotalSeconds = (json['restTotal'] as num?)?.toInt() ?? 0;
    holdStart = _dateTimeFromJson(json['holdStart']);

    final draftIndex = (json['draftPos'] as num?)?.toInt() ?? -1;
    final draftJson = json['draft'];
    final hasDraftOwner = draftIndex >= 0 && draftIndex < workout.exercises.length;
    if (hasDraftOwner && draftJson is Map) {
      _draftOwner = workout.exercises[draftIndex];
      _draft = LoggedSet.fromJson(draftJson.cast<String, Object?>());
      _draftUnits = json['draftUnits'] as String?;
    }
  }

  static DateTime? _dateTimeFromJson(Object? milliseconds) =>
      milliseconds is int ? DateTime.fromMillisecondsSinceEpoch(milliseconds) : null;
}

WorkoutSession? _session;

/// The sidecar file is read once per process; a change made before it arrives wins.
bool _loadStarted = false;
bool _changedByUser = false;

/// Forgets the session as if the system had killed the app; only the sidecar file is left.
@visibleForTesting
void debugColdStartSession() {
  _session = null;
  _loadStarted = false;
  _changedByUser = false;
}

/// The session of [workout]; a new one when the last session was for another workout.
WorkoutSession sessionFor(Workout workout) {
  var session = _session;
  if (session == null || session.workoutId != workout.id) {
    session = WorkoutSession(workout.id);
    _session = session;
  }

  if (!_loadStarted) {
    _loadStarted = true;
    _restoreFromFile(workout);
  }
  return session;
}

Future<void> _restoreFromFile(Workout workout) async {
  final json = await sessionFile.read();
  if (json == null || json['workoutId'] != workout.id) return;

  final session = _session;
  if (_changedByUser || session == null || session.workoutId != workout.id) return;

  session.restore(workout, json);
  // Already over on a cold start: the system alert did the job.
  session.restAlertHandled = session.restEnd != null && !session.isResting;
}

/// Saves the session for a cold start; call after every user change to it.
void saveSession(Workout workout) {
  _changedByUser = true;
  sessionFile.write(sessionFor(workout).toJson(workout));
}

/// The exercise on screen; the first unfinished one until the user picks another.
int currentExerciseIndex(Workout workout) {
  final session = sessionFor(workout);
  final chosen = session.exerciseIndex;
  if (chosen != null && chosen < workout.exercises.length) return chosen;

  final firstOpen = workout.exercises.indexWhere((workoutExercise) => !isExerciseDone(workoutExercise));
  final index = firstOpen < 0 ? workout.exercises.length - 1 : firstOpen;
  session.exerciseIndex = index;
  return index;
}

/// Next set's values: the last logged set of [workoutExercise] (what they are
/// lifting), else today's target.
LoggedSet nextDraft(AppState appState, WorkoutExercise workoutExercise) {
  final last = workoutExercise.logged.lastOrNull;
  if (last != null) {
    return LoggedSet(weight: last.weight, reps: last.reps, seconds: last.seconds, distanceKm: last.distanceKm);
  }
  final target = appState.activeTarget(workoutExercise);
  return LoggedSet(weight: target.weight, reps: target.reps, seconds: target.seconds, distanceKm: target.distanceKm);
}
