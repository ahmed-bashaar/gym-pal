import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../logic/targets.dart';
import '../logic/units.dart';
import '../main.dart';
import '../platform/notifications.dart';
import '../platform/session_file.dart';
import '../ui/form_art.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'exercise_picker.dart';
import 'exercises.dart' show showExerciseDetail;
import 'finish.dart';
import 'shell.dart';
import 'swap_sheet.dart';

/// Lives outside the widget so minimizing keeps the current exercise, the
/// rest countdown (an end time, not a ticking counter), a running hold and the
/// next-set draft.
class _Session {
  String? workoutId;
  int? index;
  DateTime? restEnd;
  int restTotal = 0;
  bool buzzed = false;

  /// Start of the current hold (3 s get-ready first).
  DateTime? holdStart;

  /// Draft of the next set and the exercise it belongs to.
  WorkoutExercise? draftFor;
  LoggedSet? draft;

  Map<String, Object?> toJson(Workout w) => {
    'workoutId': workoutId,
    'index': index,
    'restEnd': restEnd?.millisecondsSinceEpoch,
    'restTotal': restTotal,
    'holdStart': holdStart?.millisecondsSinceEpoch,
    if (draft != null && draftFor != null) ...{'draftPos': w.exercises.indexOf(draftFor!), 'draft': draft!.toJson()},
  };

  void restore(Workout w, Map<String, Object?> j) {
    DateTime? at(Object? ms) => ms is int ? DateTime.fromMillisecondsSinceEpoch(ms) : null;
    index = (j['index'] as num?)?.toInt();
    restEnd = at(j['restEnd']);
    restTotal = (j['restTotal'] as num?)?.toInt() ?? 0;
    holdStart = at(j['holdStart']);
    final pos = (j['draftPos'] as num?)?.toInt() ?? -1;
    if (pos >= 0 && pos < w.exercises.length && j['draft'] is Map) {
      draftFor = w.exercises[pos];
      draft = LoggedSet.fromJson((j['draft'] as Map).cast<String, Object?>());
    }
  }
}

var _s = _Session();

/// The sidecar is read once per process; a change made before it arrives wins.
bool _loadStarted = false, _touched = false;

@visibleForTesting
void debugColdStartSession() {
  _s = _Session();
  _loadStarted = _touched = false;
}

_Session _sessionFor(Workout w) {
  if (_s.workoutId != w.id) {
    _s = _Session()..workoutId = w.id;
  }
  if (!_loadStarted) {
    _loadStarted = true;
    sessionFile.read().then((j) {
      if (j == null || _touched || j['workoutId'] != w.id || _s.workoutId != w.id) return;
      _s.restore(w, j);
      // Already over on a cold start: the system alert did the job.
      _s.buzzed = _s.restEnd != null && !_s.restEnd!.isAfter(DateTime.now());
    });
  }
  return _s;
}

/// Saves the session for a cold start; call after every user change to it.
void _saveSession(Workout w) {
  _touched = true;
  sessionFile.write(_sessionFor(w).toJson(w));
}

/// Sets or clears the rest countdown and keeps the background alert in step.
void _setRest(AppState st, Workout w, _Session s, DateTime? end, {int? total}) {
  s
    ..restEnd = end
    ..buzzed = false;
  if (total != null) s.restTotal = total;
  _saveSession(w);
  end == null ? reminderSync.cancelRest() : reminderSync.scheduleRest(end, st.restAlert);
}

/// Keeps the ongoing workout notification in step (deduped, so cheap per tick).
void _syncOngoing(AppState st, Workout w) {
  if (w.exercises.isEmpty) return;
  final s = _sessionFor(w);
  final i = _indexOf(w);
  final e = w.exercises[i];
  final String? next;
  if (!_done(e)) {
    final d = identical(s.draftFor, e) && s.draft != null ? s.draft! : nextDraft(st, e);
    next = formatSet(st.exercise(e.exerciseId), d, st.units);
  } else {
    final j = _nextOpen(w, i);
    next = j == null ? null : st.exercise(w.exercises[j].exerciseId).name;
  }
  reminderSync.showOngoing(
    routine: w.routineNameSnapshot,
    exercise: i + 1,
    total: w.exercises.length,
    startedAt: w.startedAt,
    restEnd: s.restEnd,
    next: next,
  );
}

/// In-app rest-over alert; called by every visible workout ticker (screen,
/// Resume bar, Resume card) so it also fires while minimized.
void checkRestAlert(AppState st, Workout w) {
  final s = _sessionFor(w);
  _syncOngoing(st, w);
  final end = s.restEnd;
  if (end == null || s.buzzed || DateTime.now().isBefore(end)) return;
  s.buzzed = true;
  // Back from the background long after: the notification already did the job.
  if (DateTime.now().difference(end).inSeconds > 5) return;
  final a = st.restAlert;
  // The notification carries the sound and vibration, once; vibrate here only when it can't.
  reminderSync.restOverNow(a).then((alerted) {
    if (!alerted && a != 'sound') HapticFeedback.heavyImpact();
  });
}

/// Next set's values: the last logged set of [e] (what they are lifting),
/// else today's target.
LoggedSet nextDraft(AppState st, WorkoutExercise e) {
  final last = e.logged.lastOrNull;
  if (last != null) {
    return LoggedSet(weight: last.weight, reps: last.reps, seconds: last.seconds, distanceKm: last.distanceKm);
  }
  final t = st.activeTarget(e);
  return LoggedSet(weight: t.weight, reps: t.reps, seconds: t.seconds);
}

int _indexOf(Workout w) {
  final s = _sessionFor(w);
  if (s.index != null && s.index! < w.exercises.length) return s.index!;
  final first = w.exercises.indexWhere((e) => !_done(e));
  return s.index = first < 0 ? w.exercises.length - 1 : first;
}

/// Resume card line: "12:40 · 1 of 5 · Rest 0:45".
String resumeMeta(Workout w) {
  final now = DateTime.now();
  final end = _sessionFor(w).restEnd;
  return [
    _clock(now.difference(w.startedAt)),
    if (w.exercises.isNotEmpty) '${_indexOf(w) + 1} of ${w.exercises.length}',
    if (end != null && end.isAfter(now)) 'Rest ${_clock(end.difference(now) + const Duration(milliseconds: 999))}',
  ].join(' · ');
}

bool _isResting(Workout w) {
  final restEnd = _sessionFor(w).restEnd;
  return restEnd != null && restEnd.isAfter(DateTime.now());
}

bool _done(WorkoutExercise e) => e.skipped || e.logged.length >= e.planned;

/// Next unfinished exercise after [i], wrapping round; null when all are done.
int? _nextOpen(Workout w, int i) {
  final n = w.exercises.length;
  for (var k = 1; k <= n; k++) {
    final j = (i + k) % n;
    if (!_done(w.exercises[j])) return j;
  }
  return null;
}

String _clock(Duration d) => formatSeconds(d.inSeconds.clamp(0, 1 << 31));

/// The one confirm for throwing away the workout in progress (Train and Workout).
Future<bool> confirmDeleteWorkout(BuildContext context) => showGpConfirm(
  context,
  title: 'Delete this workout?',
  text: 'This can’t be undone.',
  action: 'Delete',
  danger: true,
);

class WorkoutScreen extends StatefulWidget {
  const WorkoutScreen({super.key});
  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen> {
  Timer? _tick;
  LoggedSet? _editing;

  // Both live in the session so they survive Minimize.
  LoggedSet get _draft => _s.draft ?? LoggedSet();
  DateTime? get _holdStart => _s.holdStart;
  set _holdStart(DateTime? v) {
    if (_s.holdStart == v) return;
    _s.holdStart = v;
    if (AppScope.read(context).active case final w?) _saveSession(w);
  }

  /// A hold that ran this far past its target (app in the background) is not logged by itself.
  static const _holdGrace = 30;

  /// Nor is one that ended before this screen opened (minimized, killed): nobody saw it end.
  final _openedAt = DateTime.now();

  @override
  void initState() {
    super.initState();
    // The web build is a preview only; its wakelock loader throws uncaught JS errors.
    if (!kIsWeb) {
      if (AppScope.read(context).keepScreenOn) WakelockPlus.enable().catchError((_) {});
    }
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _maybeAskNotify();
      if (mounted) await _maybePickFirst();
    });
  }

  /// Once ever, at the first workout: a plain reason before the system ask.
  /// Denied or not now: the rest timer still works in the app.
  Future<void> _maybeAskNotify() async {
    if (await reminderSync.shouldAskOnce() && mounted) {
      final ok = await showGpConfirm(
        context,
        title: 'Show your rest timer on the lock screen?',
        text: 'One notification while you work out. Nothing else.',
        action: 'Allow',
        cancel: 'Not now',
      );
      await reminderSync.markAsked();
      if (ok) await reminderSync.requestPermission();
    }
    // Its own once-only marker: also reached when notifications were allowed earlier.
    if (!await reminderSync.shouldAskOnTimeOnce() || !mounted) return;
    final onTime = await showGpConfirm(
      context,
      title: 'Buzz right when rest ends?',
      text: 'Turn on “Alarms & reminders” so it’s on time with the phone locked.',
      action: 'Open setting',
      cancel: 'Not now',
    );
    if (onTime) await reminderSync.requestOnTimeAlerts();
  }

  @override
  void dispose() {
    _tick?.cancel();
    if (!kIsWeb) WakelockPlus.disable().catchError((_) {});
    super.dispose();
  }

  void _onTick() {
    if (!mounted) return;
    final st = AppScope.read(context);
    final w = st.active;
    if (w == null) return;
    checkRestAlert(st, w);
    if (_holdStart != null && w.exercises.isNotEmpty) {
      final e = w.exercises[_index(w)];
      final held = DateTime.now().difference(_holdStart!).inSeconds - 3;
      final target = _draft.seconds ?? 0;
      final endedAway = _holdStart!.add(Duration(seconds: 3 + target)).isBefore(_openedAt);
      if (held >= target && (endedAway || held >= target + _holdGrace)) {
        _askHold(st, w, e, target);
      } else if (held >= target) {
        _logHold(st, e, target);
      }
    }
    setState(() {});
  }

  /// Back after a hold ended unseen (minimized, backgrounded, app killed):
  /// whether it was really held is unknown, so ask before logging the target.
  Future<void> _askHold(AppState st, Workout w, WorkoutExercise e, int target) async {
    _holdStart = null;
    final ok = await showGpConfirm(
      context,
      title: 'Log the hold? ${formatSeconds(target)}',
      text: 'The hold ended while Gym Pal was away.',
      action: 'Log',
      cancel: 'Discard',
    );
    if (ok && mounted && st.active == w && w.exercises.contains(e))
      _log(st, w, e, st.exercise(e.exerciseId), seconds: target);
  }

  Future<void> _maybePickFirst() async {
    final st = AppScope.read(context);
    if (st.active == null || st.active!.exercises.isNotEmpty) return;
    final ids = await showExercisePicker(context);
    if (!mounted || st.active == null) return;
    if (ids != null && ids.isNotEmpty) {
      st.addExercises(ids);
    } else if (st.active!.exercises.isEmpty) {
      st.dropActive();
      Navigator.pop(context);
    }
  }

  int _index(Workout w) => _indexOf(w);

  void _jump(int i) => setState(() {
    _s.index = i;
    _editing = null;
    _holdStart = null;
    if (AppScope.read(context).active case final w?) _saveSession(w);
  });

  LoggedSet _draftOf(AppState st, WorkoutExercise e) {
    if (!identical(_s.draftFor, e) || _s.draft == null) {
      _s
        ..draftFor = e
        ..draft = nextDraft(st, e);
    }
    return _s.draft!;
  }

  void _log(AppState st, Workout w, WorkoutExercise e, Exercise ex, {int? seconds}) {
    final d = _draft;
    final s = st.logSet(
      e,
      LoggedSet(
        weight: d.weight,
        reps: d.reps,
        seconds: seconds ?? d.seconds,
        distanceKm: (d.distanceKm ?? 0) > 0 ? d.distanceKm : null,
      ),
    );
    final ses = _sessionFor(w);
    final allDone = w.exercises.every(_done);
    if (ex.type != SetType.timeDistance && !allDone) {
      _setRest(st, w, ses, DateTime.now().add(Duration(seconds: ex.restSec)), total: ex.restSec);
    } else {
      _setRest(st, w, ses, null);
    }
    _editing = null;
    final n = e.logged.length;
    showGpSnack(
      context,
      s.pr ? 'New best · ${formatSet(ex, s, st.units)}' : 'Set $n logged',
      action: 'Undo',
      onAction: () {
        // The snackbar can outlive the workout (discarded from Train) or the set (Delete set).
        if (st.active != w || !e.logged.contains(s)) return;
        st.deleteSet(e, s);
        _setRest(st, w, ses, null);
      },
    );
    setState(() {});
  }

  void _logHold(AppState st, WorkoutExercise e, int seconds) {
    _holdStart = null;
    _log(st, st.active!, e, st.exercise(e.exerciseId), seconds: seconds);
  }

  Future<void> _finish() async {
    final saved = await showFinishSheet(context);
    if (!saved || !mounted) return;
    reminderSync.cancelRest();
    reminderSync.cancelOngoing();
    // A set's Undo must not outlive the workout it belongs to.
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    Navigator.pop(context);
  }

  Future<void> _discard(AppState st) async {
    final ok = await confirmDeleteWorkout(context);
    if (!ok || !mounted) return;
    reminderSync.cancelRest();
    reminderSync.cancelOngoing();
    st.dropActive();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final g = context.gp;
    final w = st.active;
    // Dropped or finished: the route is about to pop.
    if (w == null || w.exercises.isEmpty) return Scaffold(backgroundColor: g.bg);
    final i = _index(w);
    final e = w.exercises[i];
    final ex = st.exercise(e.exerciseId);
    final draft = _draftOf(st, e);
    final elapsed = _clock(DateTime.now().difference(w.startedAt));
    final ses = _sessionFor(w);
    _syncOngoing(st, w);

    // Pinned button: Log set → Next exercise → Finish workout.
    final String label;
    VoidCallback? action;
    IconData? icon;
    if (_holdStart != null) {
      label = 'Stop hold';
      icon = Icons.close;
      action = () {
        final held = DateTime.now().difference(_holdStart!).inSeconds - 3;
        if (held > 0) {
          _logHold(st, e, held);
        } else {
          setState(() => _holdStart = null);
        }
      };
    } else if (!_done(e)) {
      final n = '${e.logged.length + 1} of ${e.planned}';
      if (ex.type == SetType.hold) {
        label = 'Start hold · $n';
        icon = Icons.play_arrow;
        action = () => setState(() {
          _editing = null;
          _holdStart = DateTime.now();
        });
      } else {
        label = 'Log set $n';
        action = () => _log(st, w, e, ex);
      }
    } else if (_nextOpen(w, i) case final next?) {
      label = 'Next exercise';
      action = () => _jump(next);
    } else {
      label = 'Finish workout';
      action = _finish;
    }

    return Scaffold(
      backgroundColor: g.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(space1, space2, space1, space2),
              child: Builder(
                builder: (context) {
                  final title = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Overline('$elapsed · ${i + 1} of ${w.exercises.length}'),
                      Text(w.routineNameSnapshot, style: GpText.title.copyWith(color: g.ink)),
                    ],
                  );
                  final actions = [
                    GpButton('Finish', kind: BtnKind.ghost, onPressed: _finish),
                    PopupMenuButton<int>(
                      tooltip: 'More',
                      icon: Icon(Icons.more_vert, color: g.ink),
                      onSelected: (_) => _discard(st),
                      itemBuilder: (_) => const [PopupMenuItem(value: 0, child: Text('Discard workout'))],
                    ),
                  ];
                  final minimize = GpIconButton(
                    Icons.keyboard_arrow_down,
                    label: 'Minimize',
                    onPressed: () => Navigator.pop(context),
                  );
                  // At large text the title gets its own line; squeezed between the buttons it grows too tall.
                  if (MediaQuery.textScalerOf(context).scale(1) > 1.5) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [minimize, const Spacer(), ...actions]),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: space3),
                          child: title,
                        ),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      minimize,
                      Expanded(child: title),
                      ...actions,
                    ],
                  );
                },
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(space4, 0, space4, space6),
                children: [
                  if (w.loggedSets == 0) ...[
                    GpButton(
                      'Not this one?',
                      semantic: 'Not this one? Back to Train',
                      kind: BtnKind.ghost,
                      onPressed: () {
                        reminderSync.cancelRest();
                        reminderSync.cancelOngoing();
                        st.dropActive();
                        ScaffoldMessenger.of(context).hideCurrentSnackBar();
                        Navigator.pop(context);
                      },
                    ),
                    const SizedBox(height: space2),
                  ],
                  _card(st, w, i, e, ex, draft),
                  const SizedBox(height: space4),
                  for (var k = 0; k < w.exercises.length; k++)
                    if (k != i) ...[_collapsed(st, w.exercises[k], () => _jump(k)), const SizedBox(height: space2)],
                  GpButton(
                    'Add exercise',
                    kind: BtnKind.ghost,
                    icon: Icons.add,
                    onPressed: () async {
                      final ids = await showExercisePicker(context);
                      if (ids != null && ids.isNotEmpty && st.active != null) st.addExercises(ids);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Material(
        color: g.surface,
        elevation: 8,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(space4, space3, space4, space4),
            // At large text the rest band scrolls inside a capped panel so the set card keeps room.
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .45),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_restBand(st, w, ses) case final band?) ...[
                    Flexible(child: SingleChildScrollView(child: band)),
                    const SizedBox(height: space3),
                  ],
                  GpButton(label, xl: true, icon: icon, onPressed: action),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// What the next set is, for the rest band: "Next: 82.5 kg × 8" while
  /// resting, "82.5 kg × 8" once rest is over.
  String _nextText(AppState st, Workout w, {required bool resting}) {
    final i = _index(w);
    final e = w.exercises[i];
    final ex = st.exercise(e.exerciseId);
    if (!_done(e)) {
      return '${resting ? 'Next: ' : ''}${formatSet(ex, _draft, st.units)}';
    }
    final next = _nextOpen(w, i);
    return next == null ? 'Last one done' : 'Next: ${st.exercise(w.exercises[next].exerciseId).name}';
  }

  Widget? _restBand(AppState st, Workout w, _Session ses) {
    final end = ses.restEnd;
    if (end == null) return null;
    final g = context.gp;
    final left = end.difference(DateTime.now());
    if (left.inMilliseconds <= 0) {
      if (left.inSeconds < -30) return null; // the Go band fades out after 30 s
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(space3),
        decoration: BoxDecoration(color: g.accent, borderRadius: BorderRadius.circular(radiusMd)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'GO',
              semanticsLabel: 'Rest over. Go',
              style: GpText.numLg.copyWith(color: g.onAccent),
            ),
            Text(_nextText(st, w, resting: false), style: GpText.caption.copyWith(color: g.onAccent)),
          ],
        ),
      );
    }
    Widget btn(String text, String tip, VoidCallback f, {IconData? icon}) => Tooltip(
      message: tip,
      child: Material(
        color: g.surface,
        borderRadius: BorderRadius.circular(radiusMd),
        child: InkWell(
          borderRadius: BorderRadius.circular(radiusMd),
          onTap: () => setState(f),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: tapGym, minHeight: tapGym),
            child: Center(
              child: icon != null ? Icon(icon, color: g.ink) : Text(text, style: GpText.label.copyWith(color: g.ink)),
            ),
          ),
        ),
      ),
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(space3, space3, space3, 0),
      decoration: BoxDecoration(color: g.restSoft, borderRadius: BorderRadius.circular(radiusMd)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: space2,
            runSpacing: space2,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Overline('Rest', color: g.rest),
                  Semantics(
                    liveRegion: false,
                    label: 'Rest ${_clock(left + const Duration(milliseconds: 999))} left',
                    child: Text(
                      _clock(left + const Duration(milliseconds: 999)),
                      style: GpText.numLg.copyWith(color: g.ink),
                    ),
                  ),
                  Text(_nextText(st, w, resting: true), style: GpText.caption.copyWith(color: g.ink)),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  btn(
                    '−15',
                    'Rest 15 seconds less',
                    () => _setRest(st, w, ses, end.subtract(const Duration(seconds: 15))),
                  ),
                  const SizedBox(width: space2),
                  btn(
                    '+15',
                    'Rest 15 seconds more',
                    () => _setRest(st, w, ses, end.add(const Duration(seconds: 15)), total: ses.restTotal + 15),
                  ),
                  const SizedBox(width: space2),
                  btn('', 'Skip rest', () => _setRest(st, w, ses, null), icon: Icons.skip_next),
                ],
              ),
            ],
          ),
          const SizedBox(height: space2),
          LinearProgressIndicator(
            value: ses.restTotal == 0 ? 0 : (left.inMilliseconds / (ses.restTotal * 1000)).clamp(0.0, 1.0),
            color: g.rest,
            backgroundColor: Colors.transparent,
            minHeight: 4,
          ),
        ],
      ),
    );
  }

  Widget _collapsed(AppState st, WorkoutExercise e, VoidCallback onTap) {
    final g = context.gp;
    final ex = st.exercise(e.exerciseId);
    final complete = !e.skipped && e.logged.length >= e.planned;
    return Material(
      color: g.surface,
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
                  child: Text(ex.name, style: GpText.body.copyWith(color: g.ink)),
                ),
                Text(
                  e.skipped ? 'Skipped' : '${e.logged.length}/${e.planned}',
                  style: GpText.numMd.copyWith(color: complete ? g.done : g.inkMuted, fontSize: 18),
                ),
                if (complete) ...[
                  const SizedBox(width: space2),
                  Icon(Icons.check, color: g.done, semanticLabel: 'Done'),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(AppState st, Workout w, int i, WorkoutExercise e, Exercise ex, LoggedSet draft) {
    final g = context.gp;
    final t = st.activeTarget(e);
    final u = st.units;
    final editing = _editing != null && e.logged.contains(_editing) ? _editing! : null;
    final values = editing ?? draft;
    void change(void Function(LoggedSet s) f) => setState(() {
      f(values);
      if (editing != null) {
        st.editSet(e, editing, weight: editing.weight, reps: editing.reps, seconds: editing.seconds);
      } else {
        _saveSession(w);
      }
    });

    final hints = <Widget>[];
    if (t.firstTime && ex.type == SetType.weightReps) {
      hints.add(
        HintLine(
          icon: Icons.track_changes,
          target: true,
          text: Text.rich(
            TextSpan(
              children: [
                const TextSpan(
                  text: 'First time: ',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const TextSpan(text: 'start light'),
              ],
            ),
          ),
        ),
      );
    } else if (t.lastText != null) {
      hints.add(
        HintLine(
          icon: Icons.history,
          target: true,
          text: Text.rich(
            semanticsLabel: 'Last time ${t.lastText}${t.up ? ', today ${t.upTo}' : ''}',
            TextSpan(
              children: [
                TextSpan(text: t.lastText),
                if (t.up)
                  TextSpan(
                    text: ' → ${t.upTo}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    final bar = ex.barKg;
    if (ex.equipment == Equipment.barbell && bar != null && values.weight != null) {
      final plates = platesPerSide(values.weight!, bar, u);
      if (plates != null) {
        hints.add(
          HintLine(
            icon: Icons.fitness_center,
            text: Text.rich(
              TextSpan(
                children: [
                  if (plates.isEmpty)
                    const TextSpan(text: 'Just the bar')
                  else ...[
                    TextSpan(
                      text: plates.map(formatKg).join(' + '),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const TextSpan(text: ' per side'),
                  ],
                ],
              ),
            ),
          ),
        );
      }
      // Warm-up for heavy lifts, until the first set is logged; never logged itself.
      if (e.logged.isEmpty && editing == null && values.weight! >= 2 * bar) {
        hints.add(
          HintLine(
            icon: Icons.whatshot_outlined,
            text: Text('Warm-up: bar × 10 · ${formatWeightWithUnit(warmUpKg(values.weight!, u), u)} × 5'),
          ),
        );
      }
    }

    final controls = <Widget>[];
    final minKg = ex.equipment == Equipment.barbell ? (bar ?? 0) : 0.0;
    Widget weightStepper() => GpStepper(
      value: formatWeight(values.weight ?? 0, u),
      unit: ex.equipment == Equipment.dumbbell ? '$u per hand' : u,
      semantic: 'weight',
      onMinus: () => change((s) => s.weight = stepWeight(s.weight ?? 0, -1, ex.increment, u, minKg: minKg)),
      onPlus: () => change((s) => s.weight = stepWeight(s.weight ?? 0, 1, ex.increment, u)),
      onTapValue: () async {
        final v = await showKeypad(context, 'Weight', toDisplay(values.weight ?? 0, u), u, decimal: true);
        if (v != null) change((s) => s.weight = fromDisplay(v, u).clamp(minKg, 999.0));
      },
    );
    Widget repsStepper() => GpStepper(
      value: '${values.reps ?? 0}',
      unit: 'reps',
      semantic: 'reps',
      onMinus: () => change((s) => s.reps = ((s.reps ?? 0) - 1).clamp(1, 999)),
      onPlus: () => change((s) => s.reps = (s.reps ?? 0) + 1),
      onTapValue: () async {
        final v = await showKeypad(context, 'Reps', (values.reps ?? 0).toDouble(), 'reps');
        if (v != null) change((s) => s.reps = v.round().clamp(1, 999));
      },
    );
    switch (ex.type) {
      case SetType.weightReps:
        controls.addAll([weightStepper(), const SizedBox(height: space2), repsStepper()]);
      case SetType.repsOnly:
        controls.addAll([
          repsStepper(),
          const SizedBox(height: space2),
          // Optional added weight (vest, belt); 0 = bodyweight only.
          GpStepper(
            value: formatWeight(values.weight ?? 0, u),
            unit: '+ $u (optional)',
            semantic: 'added weight',
            onMinus: () =>
                change((s) => s.weight = stepWeight(s.weight ?? 0, -1, fromDisplay(u == 'lb' ? 5 : 2.5, u), u)),
            onPlus: () =>
                change((s) => s.weight = stepWeight(s.weight ?? 0, 1, fromDisplay(u == 'lb' ? 5 : 2.5, u), u)),
            onTapValue: () async {
              final v = await showKeypad(context, 'Added weight', toDisplay(values.weight ?? 0, u), u, decimal: true);
              if (v != null) change((s) => s.weight = fromDisplay(v, u).clamp(0.0, 999.0));
            },
          ),
        ]);
      case SetType.hold:
        if (_holdStart != null && editing == null) {
          controls.add(_holdRing(e, values.seconds ?? 0));
        } else {
          controls.add(
            GpStepper(
              value: formatSeconds(values.seconds ?? 0),
              unit: 'hold',
              semantic: 'hold time',
              onMinus: () => change((s) => s.seconds = ((s.seconds ?? 0) - ex.increment.round()).clamp(5, 3600)),
              onPlus: () => change((s) => s.seconds = (s.seconds ?? 0) + ex.increment.round()),
              onTapValue: () async {
                final v = await showKeypad(context, 'Hold seconds', (values.seconds ?? 0).toDouble(), 's');
                if (v != null) change((s) => s.seconds = v.round().clamp(5, 3600));
              },
            ),
          );
        }
      case SetType.timeDistance:
        controls.addAll([
          GpStepper(
            value: formatSeconds(values.seconds ?? 0),
            unit: 'time',
            semantic: 'time',
            onMinus: () => change((s) => s.seconds = ((s.seconds ?? 0) - 60).clamp(60, 24 * 3600)),
            onPlus: () => change((s) => s.seconds = (s.seconds ?? 0) + 60),
            onTapValue: () async {
              // Decimal minutes, so 20.5 logs 20:30.
              final v = await showKeypad(context, 'Minutes', (values.seconds ?? 0) / 60, 'min', decimal: true);
              if (v != null) change((s) => s.seconds = (v * 60).round().clamp(1, 24 * 3600));
            },
          ),
          const SizedBox(height: space2),
          GpStepper(
            value: formatKg(values.distanceKm ?? 0),
            unit: 'km (optional)',
            semantic: 'distance',
            onMinus: () => change((s) => s.distanceKm = ((s.distanceKm ?? 0) - .5).clamp(0.0, 999.0)),
            onPlus: () => change((s) => s.distanceKm = (s.distanceKm ?? 0) + .5),
            onTapValue: () async {
              final v = await showKeypad(context, 'Distance', values.distanceKm ?? 0, 'km', decimal: true);
              if (v != null) change((s) => s.distanceKm = v);
            },
          ),
        ]);
    }

    final rows = <Widget>[];
    final total = e.planned > e.logged.length ? e.planned : e.logged.length;
    for (var k = 0; k < total; k++) {
      final logged = k < e.logged.length ? e.logged[k] : null;
      rows.add(
        _setRow(
          k + 1,
          ex,
          logged ?? draft,
          logged: logged != null,
          current: k == e.logged.length,
          editing: logged != null && identical(logged, editing),
          onTap: logged == null
              ? null
              : () => setState(() {
                  _holdStart = null;
                  _editing = identical(_editing, logged) ? null : logged;
                }),
        ),
      );
      rows.add(const SizedBox(height: space2));
    }

    return GpCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
                        onTap: () => showExerciseDetail(context, ex.id),
                        borderRadius: BorderRadius.circular(radiusSm),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: tapMin),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            widthFactor: 1,
                            child: Text(ex.name, style: GpText.title.copyWith(color: g.ink)),
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        GpIconButton(
                          Icons.info_outline,
                          label: 'How to',
                          flush: true,
                          onPressed: () => showExerciseDetail(context, ex.id),
                        ),
                        GpIconButton(
                          Icons.swap_horiz,
                          label: 'Can’t do this? Swap',
                          flush: true,
                          onPressed: () => _swap(st, w, i, e),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // Small looping form; tap opens the detail sheet with the big one.
              FormPreview(ex, size: 72, paused: _isResting(w), onTap: () => showExerciseDetail(context, ex.id)),
            ],
          ),
          const SizedBox(height: space3),
          for (final h in hints) ...[h, const SizedBox(height: space2)],
          ...controls,
          if (editing != null) ...[
            const SizedBox(height: space2),
            Wrap(
              spacing: space2,
              children: [
                GpButton(
                  'Delete set',
                  kind: BtnKind.dangerGhost,
                  icon: Icons.delete_outline,
                  onPressed: () {
                    st.deleteSet(e, editing);
                    setState(() => _editing = null);
                  },
                ),
                GpButton('Done', kind: BtnKind.ghost, onPressed: () => setState(() => _editing = null)),
              ],
            ),
          ],
          const SizedBox(height: space3),
          ...rows,
          // On a skipped exercise it brings the exercise back instead.
          GpButton(
            'Add set',
            kind: BtnKind.ghost,
            icon: Icons.add,
            onPressed: () => e.skipped ? _unskip(st, e) : st.addSet(e),
          ),
        ],
      ),
    );
  }

  Widget _setRow(
    int n,
    Exercise ex,
    LoggedSet s, {
    required bool logged,
    required bool current,
    required bool editing,
    VoidCallback? onTap,
  }) {
    final g = context.gp;
    final muted = !logged && !current;
    final fg = muted ? g.inkMuted : g.ink;
    return Material(
      color: logged ? g.doneSoft : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radiusSm),
        side: current || editing ? BorderSide(color: g.ink, width: 2) : BorderSide.none,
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
                Container(
                  constraints: const BoxConstraints(minWidth: 28),
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: logged
                      ? null
                      : BoxDecoration(
                          color: current ? g.accent : g.surface2,
                          borderRadius: BorderRadius.circular(radiusSm),
                        ),
                  child: Text(
                    '$n',
                    textAlign: TextAlign.center,
                    style: GpText.numMd.copyWith(color: current ? g.onAccent : fg, fontSize: 18),
                  ),
                ),
                const SizedBox(width: space3),
                Expanded(
                  child: Text(formatSet(ex, s, AppScope.of(context).units), style: GpText.numMd.copyWith(color: fg)),
                ),
                if (logged && s.pr) ...[
                  const GpBadge('PR', pr: true, icon: Icons.emoji_events_outlined),
                  const SizedBox(width: space2),
                ],
                Icon(
                  logged ? Icons.check : Icons.check_box_outline_blank,
                  color: logged ? g.done : g.lineStrong,
                  semanticLabel: logged ? 'Logged' : 'Not logged',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _holdRing(WorkoutExercise e, int target) {
    final g = context.gp;
    final ms = DateTime.now().difference(_holdStart!).inMilliseconds;
    final ready = ms < 3000;
    final left = ready ? 3 - ms ~/ 1000 : target - (ms - 3000) ~/ 1000;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: space4),
        child: SizedBox.square(
          dimension: 220,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: ready ? 1 : (left / (target == 0 ? 1 : target)).clamp(0.0, 1.0),
                  strokeWidth: 10,
                  color: g.ink,
                  backgroundColor: g.surface2,
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    child: Text(ready ? '$left' : formatSeconds(left), style: GpText.numXl.copyWith(color: g.ink)),
                  ),
                  Overline(ready ? 'Get ready' : 'Set ${e.logged.length + 1} of ${e.planned}'),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _swap(AppState st, Workout w, int i, WorkoutExercise e) async {
    final r = await showSwapSheet(context, e);
    if (!mounted || r == null || st.active != w) return;
    if (r.skip) {
      st.skipExercise(e);
      setState(() => _holdStart = null);
      if (_nextOpen(w, i) case final next?) _jump(next);
      showGpSnack(
        context,
        '${st.exercise(e.exerciseId).name} skipped',
        action: 'Undo',
        onAction: () {
          if (st.active != w || !w.exercises.contains(e)) return;
          _unskip(st, e);
          if (mounted) _jump(w.exercises.indexOf(e));
        },
      );
    } else {
      st.swapExercise(e, r.exerciseId!, always: r.always);
      setState(() => _holdStart = null);
      final r2 = r.always ? st.routines[w.routineId] : null;
      showGpSnack(
        context,
        r2 == null
            ? '${st.exercise(r.exerciseId!).name} for today'
            : '${st.exercise(r.exerciseId!).name} is now in ${r2.name}',
      );
    }
  }
}

/// Brings a skipped exercise back with its planned sets.
/// shortcut: AppState has no unskip, so addSet saves it (planned net unchanged); add AppState.unskipExercise when store.dart is next touched.
void _unskip(AppState st, WorkoutExercise e) {
  e
    ..skipped = false
    ..planned -= 1;
  st.addSet(e);
}

/// Numeric keypad sheet: 0-9 . ⌫ and Done. Returns null when closed.
Future<double?> showKeypad(BuildContext context, String title, double initial, String unit, {bool decimal = false}) =>
    showGpSheet<double>(context, builder: (_) => _Keypad(title, initial, unit, decimal));

class _Keypad extends StatefulWidget {
  final String title, unit;
  final double initial;
  final bool decimal;
  const _Keypad(this.title, this.initial, this.unit, this.decimal);
  @override
  State<_Keypad> createState() => _KeypadState();
}

class _KeypadState extends State<_Keypad> {
  String _buf = '';

  void _key(String k) => setState(() {
    if (k == '⌫') {
      if (_buf.isNotEmpty) _buf = _buf.substring(0, _buf.length - 1);
    } else if (k == '.') {
      if (!_buf.contains('.')) _buf = _buf.isEmpty ? '0.' : '$_buf.';
    } else if (_buf.length < 6) {
      _buf += k;
    }
  });

  @override
  Widget build(BuildContext context) {
    final g = context.gp;
    Widget key(String k) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(space1),
        child: Material(
          color: g.surface2,
          borderRadius: BorderRadius.circular(radiusMd),
          child: InkWell(
            borderRadius: BorderRadius.circular(radiusMd),
            onTap: k == '.' && !widget.decimal ? null : () => _key(k),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: tapXl),
              child: Center(
                child: k == '⌫'
                    ? Icon(Icons.backspace_outlined, color: g.ink, semanticLabel: 'Delete')
                    : Text(k, style: GpText.numMd.copyWith(color: k == '.' && !widget.decimal ? g.inkMuted : g.ink)),
              ),
            ),
          ),
        ),
      ),
    );
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(space3, 0, space3, space4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: space1),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Text(widget.title, style: GpText.title.copyWith(color: g.ink)),
                  ),
                  Text(
                    _buf.isEmpty ? formatKg(widget.initial) : _buf,
                    style: GpText.numLg.copyWith(color: _buf.isEmpty ? g.inkMuted : g.ink),
                  ),
                  const SizedBox(width: space1),
                  Text(widget.unit, style: GpText.body.copyWith(color: g.inkMuted)),
                ],
              ),
            ),
            const SizedBox(height: space3),
            for (final r in const [
              ['1', '2', '3'],
              ['4', '5', '6'],
              ['7', '8', '9'],
              ['.', '0', '⌫'],
            ])
              Row(children: [for (final k in r) key(k)]),
            const SizedBox(height: space3),
            GpButton(
              'Done',
              xl: true,
              onPressed: () => Navigator.pop(context, double.tryParse(_buf) ?? widget.initial),
            ),
          ],
        ),
      ),
    );
  }
}

/// Minimized workout bar above the nav on Exercises and History.
class ResumeBar extends StatefulWidget {
  const ResumeBar({super.key});
  @override
  State<ResumeBar> createState() => _ResumeBarState();
}

class _ResumeBarState extends State<ResumeBar> {
  late final Timer _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final w = st.active;
    if (w == null) return const SizedBox.shrink();
    checkRestAlert(st, w);
    final g = context.gp;
    final end = _sessionFor(w).restEnd;
    final now = DateTime.now();
    final parts = [
      w.routineNameSnapshot,
      _clock(now.difference(w.startedAt)),
      if (end != null && end.isAfter(now)) 'Rest ${_clock(end.difference(now) + const Duration(milliseconds: 999))}',
    ];
    return Material(
      color: g.surface,
      child: InkWell(
        onTap: () => openWorkout(context),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: tapGym),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: space4, vertical: space2),
            child: Row(
              children: [
                Icon(Icons.fitness_center, color: g.ink),
                const SizedBox(width: space3),
                Expanded(
                  child: Text(parts.join(' · '), style: GpText.bodyStrong.copyWith(color: g.ink)),
                ),
                Text('Resume', style: GpText.label.copyWith(color: g.accentInk)),
                Icon(Icons.keyboard_arrow_up, color: g.accentInk),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
