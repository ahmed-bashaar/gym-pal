import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../logic/schedule.dart';
import '../logic/targets.dart';
import 'day.dart';
import 'models.dart';
import 'seed.dart';

const schemaVersion = 2;

/// A file written by a newer Gym Pal (still a FormatException for load).
class NewerVersionException extends FormatException {
  const NewerVersionException() : super('Update Gym Pal to restore this file');
}

/// A parsed backup file, not yet applied (see [AppState.parseBackup]).
typedef Backup = ({AppState data, DateTime? exportedAt});

/// Where the JSON lives. The app documents folder is covered by Android Auto Backup.
abstract class Storage {
  Future<String?> read();
  Future<void> write(String data);

  /// Keeps an unreadable file aside (gympal.bad.json) before starting empty.
  Future<void> backup(String data);
}

class FileStorage implements Storage {
  Future<File> _file() async => File('${(await getApplicationDocumentsDirectory()).path}/gympal.json');

  @override
  Future<String?> read() async {
    final f = await _file();
    return await f.exists() ? f.readAsString() : null;
  }

  @override
  Future<void> write(String data) async {
    // Write then rename, so a crash mid-write never leaves a half file.
    final f = await _file();
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(data, flush: true);
    await tmp.rename(f.path);
  }

  @override
  Future<void> backup(String data) async =>
      File('${(await getApplicationDocumentsDirectory()).path}/gympal.bad.json').writeAsString(data, flush: true);
}

class MemoryStorage implements Storage {
  String? data;
  MemoryStorage([this.data]);
  @override
  Future<String?> read() async => data;
  @override
  Future<void> write(String d) async => data = d;
  String? bad;
  @override
  Future<void> backup(String d) async => bad = d;
}

/// App state. Every mutation calls [_changed], which saves immediately.
class AppState extends ChangeNotifier {
  final Storage storage;
  AppState(this.storage, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final Map<String, Exercise> exercises = {for (final e in library) e.id: e};
  final List<Plan> plans = [];
  final Map<String, Routine> routines = {};

  /// Finished workouts.
  final List<Workout> workouts = [];
  Workout? active;

  /// Locale's first weekday as a mask index (Mon = 0, Sun = 6).
  int weekFirstDay = 0;

  /// Theme choice: 'system', 'light' or 'dark' (ThemeMode names).
  String theme = 'system';

  /// Rest-over alert: 'vibrate', 'sound' or 'both'.
  String restAlert = 'both';

  /// Keep the screen awake during workouts.
  bool keepScreenOn = true;

  /// 'kg' or 'lb'. Stored values stay kg; this only picks the display unit.
  String units = PlatformDispatcher.instance.locale.countryCode == 'US' ? 'lb' : 'kg';

  /// Day of the last file backup, "yyyy-mm-dd".
  String? lastBackupOn;

  /// Set by the shell to show first-run setup again after [resetData].
  void Function()? onReset;

  DateTime get now => _clock();
  DateTime get today => dayOf(now);

  int _seq = 0;
  String _id(String p) => '$p${now.microsecondsSinceEpoch.toRadixString(36)}${(_seq++).toRadixString(36)}';

  // ---------- persistence ----------

  Future<void>? _pending;
  bool _dirty = false;

  /// Set when the saved file could not be read; it was kept as gympal.bad.json.
  Object? loadError;

  Future<void> load() async {
    final raw = await storage.read();
    if (raw != null) {
      try {
        _fromJson(jsonDecode(raw) as Map<String, Object?>);
      } catch (e) {
        debugPrint('Load failed, starting empty: $e');
        loadError = e;
        exercises.removeWhere((_, x) => x.custom);
        plans.clear();
        routines.clear();
        workouts.clear();
        active = null;
        theme = 'system';
        restAlert = 'both';
        keepScreenOn = true;
        await storage.backup(raw);
      }
    }
    notifyListeners();
  }

  void _changed() {
    notifyListeners();
    _dirty = true;
    _pending ??= _flush();
  }

  Future<void> _flush() async {
    try {
      while (_dirty) {
        _dirty = false;
        await storage.write(jsonEncode(toJson()));
      }
    } catch (e) {
      _dirty = true; // the next change retries the write
      debugPrint('Save failed: $e');
    } finally {
      _pending = null;
    }
  }

  /// Waits for pending writes (tests, app pause).
  Future<void> flush() => _pending ?? Future.value();

  Map<String, Object?> toJson() => {
    'schemaVersion': schemaVersion,
    'customExercises': [for (final e in exercises.values.where((e) => e.custom)) e.toJson()],
    'plans': [for (final p in plans) p.toJson()],
    'routines': [for (final r in routines.values) r.toJson()],
    'workouts': [for (final w in workouts) w.toJson()],
    'active': active?.toJson(),
    'theme': theme,
    'restAlert': restAlert,
    'keepScreenOn': keepScreenOn,
    'units': units,
    'lastBackupOn': lastBackupOn,
  };

  void _fromJson(Map<String, Object?> j) {
    final v = (j['schemaVersion'] as num?)?.toInt() ?? 1;
    if (v > schemaVersion) throw const NewerVersionException();
    List<Map<String, Object?>> list(String k) => [for (final x in (j[k] as List? ?? const [])) (x as Map).cast<String, Object?>()];
    for (final e in list('customExercises')) {
      final ex = Exercise.fromJson(e);
      exercises[ex.id] = ex;
    }
    plans
      ..clear()
      ..addAll(list('plans').map(Plan.fromJson));
    routines
      ..clear()
      ..addEntries(list('routines').map(Routine.fromJson).map((r) => MapEntry(r.id, r)));
    workouts
      ..clear()
      ..addAll(list('workouts').map(Workout.fromJson));
    theme = j['theme'] as String? ?? 'system';
    final ra = j['restAlert'];
    restAlert = const ['vibrate', 'sound', 'both'].contains(ra) ? ra as String : 'both';
    keepScreenOn = j['keepScreenOn'] as bool? ?? true;
    if (j['units'] case final String u when u == 'kg' || u == 'lb') units = u;
    lastBackupOn = j['lastBackupOn'] as String?;
    final a = j['active'];
    active = a == null ? null : Workout.fromJson((a as Map).cast<String, Object?>());
    // Repair: drop dangling routine ids; nextRoutineId must be in the plan.
    for (final p in plans) {
      p.routineIds.removeWhere((id) => !routines.containsKey(id));
      if (p.routineIds.isNotEmpty && !p.routineIds.contains(p.nextRoutineId)) p.nextRoutineId = p.routineIds.first;
    }
    plans.removeWhere((p) => p.routineIds.isEmpty);
  }

  // ---------- backup ----------

  /// The backup file's content: the full state plus when it was made.
  String backupJson() => jsonEncode({...toJson(), 'exportedAt': now.toIso8601String()});

  void markBackedUp() {
    lastBackupOn = dayKey(today);
    _changed();
  }

  /// Parses a backup file without touching this state. Throws [NewerVersionException]
  /// for a newer file and FormatException (or a type error) for anything else.
  static Backup parseBackup(String raw) {
    final j = jsonDecode(raw);
    if (j is! Map || j['schemaVersion'] is! num || j['workouts'] is! List) {
      throw const FormatException('Not a Gym Pal backup');
    }
    // Parsing into a throwaway state reuses load's validation and repair.
    final data = AppState(MemoryStorage()).._fromJson(j.cast<String, Object?>());
    return (data: data, exportedAt: DateTime.tryParse(j['exportedAt'] as String? ?? '')?.toLocal());
  }

  /// Replaces everything with [b] at once; any active workout is dropped.
  void restore(Backup b) {
    final d = b.data;
    exercises
      ..removeWhere((_, x) => x.custom)
      ..addEntries(d.exercises.entries.where((e) => e.value.custom));
    plans
      ..clear()
      ..addAll(d.plans);
    routines
      ..clear()
      ..addAll(d.routines);
    workouts
      ..clear()
      ..addAll(d.workouts);
    active = null;
    theme = d.theme;
    restAlert = d.restAlert;
    keepScreenOn = d.keepScreenOn;
    units = d.units;
    lastBackupOn = d.lastBackupOn ?? lastBackupOn;
    _changed();
  }

  /// Clears plans, routines, workouts, custom exercises and the active workout.
  /// Preferences (theme, units, workout settings) stay.
  void resetData() {
    exercises.removeWhere((_, x) => x.custom);
    plans.clear();
    routines.clear();
    workouts.clear();
    active = null;
    _changed();
    onReset?.call();
  }

  void setUnits(String u) {
    assert(u == 'kg' || u == 'lb');
    units = u;
    _changed();
  }

  // ---------- lookups ----------

  Exercise exercise(String id) => exercises[id]!;
  Plan? plan(String? id) => id == null ? null : plans.where((p) => p.id == id).firstOrNull;
  List<Routine> routinesOf(Plan p) => [for (final id in p.routineIds) routines[id]!];
  Routine nextRoutine(Plan p) => routines[p.nextRoutineId]!;

  PlanStatus status(Plan p) => planStatus(p, workouts, today, weekFirstDay: weekFirstDay);

  /// "Next: Sun · Pull day"
  String nextLineFor(Plan p) => nextLine(p, status(p), today, nextRoutine(p).name);

  /// Latest finished workout of this plan today (for the done state).
  Workout? doneTodayWorkout(Plan p) => workouts
      .where((w) => w.planId == p.id && w.counts && w.localDate == dayKey(today))
      .fold<Workout?>(null, (a, w) => a == null || w.startedAt.isAfter(a.startedAt) ? w : a);

  /// Approximate minutes for a routine: ~2.5 min per set incl. rest.
  int estimateMinutes(Routine r) => (r.exercises.fold<int>(0, (n, e) => n + e.sets) * 2.5).round().clamp(5, 180);

  Target targetFor(String exerciseId, {RoutineExercise? slot, String? planId}) =>
      target(exercise(exerciseId), slot ?? RoutineExercise(exerciseId), workouts, planId: planId);

  // ---------- plans ----------

  String _uniqueName(String base, {Plan? except}) {
    bool taken(String n) => plans.any((p) => p != except && p.name.toLowerCase() == n.toLowerCase());
    if (!taken(base)) return base;
    var i = 2;
    while (taken('$base $i')) {
      i++;
    }
    return '$base $i';
  }

  Plan addStarter(Starter s) {
    final pid = _id('p');
    final ids = <String>[];
    for (final (name, exs) in s.routines) {
      final r = Routine(id: _id('r'), planId: pid, name: name, exercises: [...exs]);
      routines[r.id] = r;
      ids.add(r.id);
    }
    final p = Plan(
      id: pid,
      name: _uniqueName(s.name),
      kit: s.kit,
      when: s.when,
      everyN: s.everyN,
      weeklyAim: s.aim,
      routineIds: ids,
      nextRoutineId: ids.first,
      createdOn: dayKey(today),
      whenChangedOn: dayKey(today),
    );
    plans.add(p);
    _changed();
    return p;
  }

  /// An empty In order plan for "Save as routine"; give it a routine right away
  /// (load drops plans without routines).
  Plan createPlan(String name) {
    final p = Plan(
      id: _id('p'),
      name: _uniqueName(name.trim()),
      kit: Kit.gym,
      when: When.inOrder,
      routineIds: [],
      nextRoutineId: '',
      createdOn: dayKey(today),
      whenChangedOn: dayKey(today),
    );
    plans.add(p);
    _changed();
    return p;
  }

  /// Returns false if [name] is taken by another plan.
  bool renamePlan(Plan p, String name) {
    final n = name.trim();
    if (n.isEmpty || plans.any((x) => x != p && x.name.toLowerCase() == n.toLowerCase())) return false;
    p.name = n;
    _changed();
    return true;
  }

  /// Applies the Plan sheet's When on Done.
  void setWhen(Plan p, When when, {int? days, int? everyN, int? aim}) {
    assert(when != When.setDays || (days ?? 0) != 0, 'empty day mask is never saved');
    final changed = p.when != when || (days != null && days != p.days) || (everyN != null && everyN != p.everyN);
    p.when = when;
    if (days != null) p.days = days;
    if (everyN != null) p.everyN = everyN;
    if (when == When.inOrder) p.weeklyAim = aim;
    if (changed) p.whenChangedOn = dayKey(today);
    _changed();
  }

  void setTheme(String t) {
    theme = t;
    _changed();
  }

  void setWorkoutPrefs({String? alert, bool? screenOn}) {
    if (alert != null) restAlert = alert;
    if (screenOn != null) keepScreenOn = screenOn;
    _changed();
  }

  void setReminder(Plan p, {bool? on, int? minutes}) {
    if (on != null) p.reminderOn = on;
    if (minutes != null) p.reminderMinutes = minutes;
    _changed();
  }

  void removePlan(Plan p) {
    for (final id in p.routineIds) {
      routines.remove(id);
    }
    plans.remove(p);
    _changed();
  }

  void renameRoutine(Routine r, String name) {
    if (name.trim().isEmpty) return;
    r.name = name.trim();
    _changed();
  }

  /// Delete is hidden on a plan's last routine.
  void deleteRoutine(Routine r) {
    final p = plan(r.planId)!;
    if (p.routineIds.length < 2) return;
    final i = p.routineIds.indexOf(r.id);
    if (p.nextRoutineId == r.id) p.nextRoutineId = p.routineIds[(i + 1) % p.routineIds.length];
    p.routineIds.removeAt(i);
    routines.remove(r.id);
    _changed();
  }

  // ---------- workout ----------

  Workout startWorkout({Plan? plan, Routine? routine}) {
    assert(active == null, 'only one workout at a time');
    final w = Workout(
      id: _id('w'),
      planId: plan?.id,
      routineId: routine?.id,
      planNameSnapshot: plan?.name,
      routineNameSnapshot: routine?.name ?? 'Free workout',
      localDate: dayKey(today),
      startedAt: now,
      exercises: [for (final e in routine?.exercises ?? const <RoutineExercise>[]) WorkoutExercise(e.exerciseId, planned: e.sets)],
    );
    active = w;
    _changed();
    return w;
  }

  /// Routine slot for an exercise in the active workout (rep range, start weight).
  RoutineExercise slotFor(Workout w, String exerciseId) =>
      routines[w.routineId]?.exercises.where((e) => e.exerciseId == exerciseId).firstOrNull ?? RoutineExercise(exerciseId);

  Target activeTarget(WorkoutExercise e) =>
      target(exercise(e.exerciseId), slotFor(active!, e.exerciseId), workouts, planId: active!.planId);

  /// Logs a set and returns it (pr is set).
  LoggedSet logSet(WorkoutExercise e, LoggedSet s) {
    e.logged.add(s);
    _recomputePr(e.exerciseId, active!);
    _changed();
    return s;
  }

  /// [inWorkout]: the finished workout holding [s] (History edits); defaults to the active one.
  void editSet(WorkoutExercise e, LoggedSet s, {double? weight, int? reps, int? seconds, Workout? inWorkout}) {
    if (weight != null) s.weight = weight;
    if (reps != null) s.reps = reps;
    if (seconds != null) s.seconds = seconds;
    _recomputePr(e.exerciseId, (inWorkout ?? active)!);
    _changed();
  }

  /// [inWorkout] as for [editSet].
  void deleteSet(WorkoutExercise e, LoggedSet s, {Workout? inWorkout}) {
    e.logged.remove(s); // the planned count stays, so the set re-opens
    s.pr = false;
    _recomputePr(e.exerciseId, (inWorkout ?? active)!);
    _changed();
  }

  /// Only the best set of [exerciseId] in [w] keeps pr, and only if it beats every other workout.
  void _recomputePr(String exerciseId, Workout w) {
    final ex = exercise(exerciseId);
    final sets = [
      for (final e in w.exercises)
        if (e.exerciseId == exerciseId) ...e.logged,
    ];
    if (sets.isEmpty) return;
    for (final s in sets) {
      s.pr = false;
    }
    // Same order as isPr: weight, then reps; first set wins a tie.
    num score(LoggedSet s) => switch (ex.type) {
      SetType.weightReps => (s.weight ?? 0) * 100000 + (s.reps ?? 0),
      SetType.repsOnly => s.reps ?? 0,
      SetType.hold => s.seconds ?? 0,
      SetType.timeDistance => 0,
    };
    final best = sets.reduce((a, b) => score(b) > score(a) ? b : a);
    best.pr = isPr(ex, best, [
      for (final x in workouts)
        if (x != w) x,
    ]);
  }

  void addSet(WorkoutExercise e) {
    e.planned++;
    _changed();
  }

  /// Replaces [e] in the active workout with [newId] (same planned sets), and with
  /// [always] also in its routine. Only before a set is logged; returns false otherwise.
  bool swapExercise(WorkoutExercise e, String newId, {bool always = false}) {
    final w = active;
    final i = w?.exercises.indexOf(e) ?? -1;
    if (w == null || i < 0 || e.logged.isNotEmpty) return false;
    w.exercises[i] = WorkoutExercise(newId, planned: e.planned);
    final r = always ? routines[w.routineId] : null;
    final k = r?.exercises.indexWhere((x) => x.exerciseId == e.exerciseId) ?? -1;
    if (r != null && k >= 0) {
      final o = r.exercises[k];
      // The start weight belonged to the old exercise, so it is not carried over.
      r.exercises[k] = RoutineExercise(newId, sets: o.sets, repsMin: o.repsMin, repsMax: o.repsMax);
    }
    _changed();
    return true;
  }

  void addExercises(List<String> ids) {
    for (final id in ids) {
      active!.exercises.add(WorkoutExercise(id, planned: 3));
    }
    _changed();
  }

  /// A user-made exercise: only a name and a set type are asked for.
  Exercise addCustomExercise(String name, SetType type, Area area) {
    final e = Exercise(
      id: _id('x'),
      name: name.trim(),
      type: type,
      area: area,
      equipment: type == SetType.weightReps ? Equipment.machine : Equipment.bodyweight,
      restSec: type == SetType.weightReps ? 90 : 60,
      increment: type == SetType.hold ? 5 : 2.5,
      custom: true,
    );
    exercises[e.id] = e;
    _changed();
    return e;
  }

  void skipExercise(WorkoutExercise e) {
    e.skipped = true;
    _changed();
  }

  /// "Not this one?" and Discard: drops the workout, changes nothing.
  void dropActive() {
    active = null;
    _changed();
  }

  /// Saves the active workout. A workout with 0 logged sets is dropped.
  Workout? finishActive() {
    final w = active;
    if (w == null) return null;
    active = null;
    if (!w.counts) {
      _changed();
      return null;
    }
    w.finishedAt = now;
    w.exercises.removeWhere((e) => e.logged.isEmpty);
    workouts.add(w);
    final p = plan(w.planId);
    if (p != null) advanceRotation(p, w);
    _changed();
    return w;
  }

  /// "Save as routine" from Finish: the workout joins [p] and counts in it.
  Routine saveAsRoutine(Workout w, Plan p, String name) {
    final r = Routine(
      id: _id('r'),
      planId: p.id,
      name: name,
      exercises: [for (final e in w.exercises) RoutineExercise(e.exerciseId, sets: e.logged.length.clamp(1, 10))],
    );
    routines[r.id] = r;
    p.routineIds.add(r.id);
    if (p.nextRoutineId.isEmpty) p.nextRoutineId = r.id; // a plan from createPlan
    w
      ..planId = p.id
      ..routineId = r.id
      ..planNameSnapshot = p.name
      ..routineNameSnapshot = name;
    _changed();
    return r;
  }

  /// "Update routine" from Finish: the routine takes the workout's kept exercises
  /// (see [keptExercises]), keeping the settings of the ones it already had.
  void updateRoutine(Routine r, List<WorkoutExercise> kept) {
    final old = {for (final e in r.exercises) e.exerciseId: e};
    r.exercises = [for (final e in kept) old[e.exerciseId] ?? RoutineExercise(e.exerciseId, sets: e.planned.clamp(1, 10))];
    _changed();
  }

  /// What Update routine keeps: everything but "Skip it today". Exercises merely
  /// left unlogged (a workout cut short) stay in the routine.
  static List<WorkoutExercise> keptExercises(Workout w) => [for (final e in w.exercises) if (!e.skipped) e];

  /// Deletes a finished workout; returns it for Undo. Never moves the rotation.
  Workout deleteWorkout(Workout w) {
    workouts.remove(w);
    _changed();
    return w;
  }

  void restoreWorkout(Workout w) {
    workouts.add(w);
    _changed();
  }

  /// Called by the shell at midnight and on resume so "today" re-renders.
  void tick() => notifyListeners();

  @visibleForTesting
  void debugAddWorkout(Workout w) {
    workouts.add(w);
    _changed();
  }
}

Storage defaultStorage() => kIsWeb ? MemoryStorage() : FileStorage();
