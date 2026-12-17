import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../logic/plan_builder.dart';
import '../logic/schedule.dart';
import '../logic/targets.dart';
import '../logic/units.dart';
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

  /// Keeps an unreadable file aside (gympal.bad-(millis).json) before starting empty.
  Future<void> backup(String data);
}

class FileStorage implements Storage {
  Future<File> _file() async => File('${(await getApplicationDocumentsDirectory()).path}/gympal.json');

  @override
  Future<String?> read() async {
    final f = await _file();
    // allowMalformed: bad bytes reach jsonDecode and load's catch instead of throwing here.
    return await f.exists() ? utf8.decode(await f.readAsBytes(), allowMalformed: true) : null;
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
  Future<void> backup(String data) async => File(
    '${(await getApplicationDocumentsDirectory()).path}/gympal.bad-${DateTime.now().millisecondsSinceEpoch}.json',
  ).writeAsString(data, flush: true);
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
  String units = defaultUnits;

  /// From the locale (lb in the US); tests pin it to kg in flutter_test_config.dart.
  static String defaultUnits = PlatformDispatcher.instance.locale.countryCode == 'US' ? 'lb' : 'kg';

  /// Day of the last file backup, "yyyy-mm-dd".
  String? lastBackupOn;

  /// The plan builder's last answers, to prefill it next time.
  BuilderAnswers builderAnswers = BuilderAnswers.defaults;

  void setBuilderAnswers(BuilderAnswers a) {
    builderAnswers = a;
    _changed();
  }

  /// Exercise detail settings per exercise id: 'restSec', the bar per unit
  /// 'barKg_kg' / 'barKg_lb' (in kg) and the weight step per unit, 'inc_kg' /
  /// 'inc_lb' (in that unit), so a 2.5 kg step never turns into 5.5 lb. Read through [exercise].
  final Map<String, Map<String, num>> overrides = {};

  /// Settings › Default rest, seconds per category ('big', 'small', 'bodyweight').
  /// Only categories the user changed are stored; others keep each exercise's own rest.
  final Map<String, int> defaultRest = {};

  static const restBaseline = {'big': 120, 'small': 90, 'bodyweight': 60};

  /// Big lifts are the library's 2-minute lifts; reps-only, holds and bodyweight share one.
  static String restCategory(Exercise e) => e.type == SetType.hold || e.type == SetType.repsOnly || e.equipment == Equipment.bodyweight
      ? 'bodyweight'
      : e.restSec >= 120
      ? 'big'
      : 'small';

  int restDefault(String category) => defaultRest[category] ?? restBaseline[category]!;

  void setDefaultRest(String category, int sec) {
    defaultRest[category] = sec.clamp(15, 600);
    _changed();
  }

  /// Set by the shell to show first-run setup again after [resetData].
  void Function()? onReset;

  DateTime get now => _clock();
  DateTime get today => dayOf(now);

  int _seq = 0;
  String _id(String p) => '$p${now.microsecondsSinceEpoch.toRadixString(36)}${(_seq++).toRadixString(36)}';

  // ---------- persistence ----------

  Future<void>? _pending;
  bool _dirty = false;

  /// Set when the saved file could not be read (see [copyKept] and [savesBlocked]).
  Object? loadError;

  /// The unreadable file was kept aside (gympal.bad-(millis).json) before starting fresh.
  bool copyKept = false;

  /// True when the saved file could be neither read nor kept aside: nothing is
  /// written until [retryRead] succeeds (or restore/reset replace it), so the real
  /// file is never overwritten.
  bool savesBlocked = false;

  Future<void> load() async {
    String? raw;
    loadError = null;
    copyKept = false;
    savesBlocked = false;
    try {
      raw = await storage.read();
    } catch (e) {
      // Never throw out of load: main() awaits it before runApp.
      debugPrint('Read failed, starting empty: $e');
      loadError = e;
      savesBlocked = true;
    }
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
        overrides.clear();
        defaultRest.clear();
        theme = 'system';
        restAlert = 'both';
        keepScreenOn = true;
        units = defaultUnits;
        lastBackupOn = null;
        builderAnswers = BuilderAnswers.defaults;
        try {
          await storage.backup(raw);
          copyKept = true;
        } catch (e) {
          debugPrint('Keeping the unreadable file failed: $e');
          savesBlocked = true;
        }
      }
    }
    notifyListeners();
  }

  void _changed() {
    notifyListeners();
    _dirty = true;
    _pending ??= _flush();
  }

  /// While [savesBlocked], reads the saved file again (resume, every save). Once it
  /// reads, its data is added to what was entered since and saving resumes; a file
  /// that reads but can't be parsed is kept aside first.
  Future<void> retryRead() async {
    if (!savesBlocked) return;
    final String? raw;
    try {
      raw = await storage.read();
    } catch (_) {
      return;
    }
    if (raw != null) {
      try {
        final d = AppState(MemoryStorage()).._fromJson((jsonDecode(raw) as Map).cast<String, Object?>());
        // Add what the file has and this session lacks; objects already on screen stay as they are.
        exercises.addAll({...d.exercises, ...exercises});
        routines.addAll({...d.routines, ...routines});
        final planIds = {for (final p in plans) p.id}, workoutIds = {for (final w in workouts) w.id};
        plans.insertAll(0, d.plans.where((p) => !planIds.contains(p.id)));
        workouts.insertAll(0, d.workouts.where((w) => !workoutIds.contains(w.id)));
        active ??= d.active;
        overrides.addAll({...d.overrides, ...overrides});
        defaultRest.addAll({...d.defaultRest, ...defaultRest});
        theme = d.theme;
        restAlert = d.restAlert;
        keepScreenOn = d.keepScreenOn;
        units = d.units;
        lastBackupOn ??= d.lastBackupOn;
        builderAnswers = d.builderAnswers;
      } catch (e) {
        try {
          await storage.backup(raw);
          copyKept = true;
        } catch (_) {
          return;
        }
      }
    }
    savesBlocked = false;
    _changed();
  }

  Future<void> _flush() async {
    try {
      if (savesBlocked) await retryRead();
      while (_dirty && !savesBlocked) {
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

  /// Waits for pending writes (tests, app pause); retries a failed save.
  Future<void> flush() {
    if (_dirty && _pending == null) _pending = _flush();
    return _pending ?? Future.value();
  }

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
    'exerciseOverrides': overrides,
    'defaultRest': defaultRest,
    'builderAnswers': builderAnswers.toJson(),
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
    builderAnswers = BuilderAnswers.fromJson(j['builderAnswers']);
    // Copied eagerly so a bad value fails here, not later inside exercise().
    overrides
      ..clear()
      ..addAll({
        for (final MapEntry(:key, :value) in ((j['exerciseOverrides'] as Map?) ?? const {}).entries)
          if (exercises.containsKey(key)) key as String: {for (final o in (value as Map).entries) o.key as String: o.value as num},
      });
    defaultRest
      ..clear()
      ..addAll({
        for (final MapEntry(:key, :value) in ((j['defaultRest'] as Map?) ?? const {}).entries)
          if (restBaseline.containsKey(key)) key as String: (value as num).toInt().clamp(15, 600),
      });
    final a = j['active'];
    active = a == null ? null : Workout.fromJson((a as Map).cast<String, Object?>());
    // Repair: drop exercises the library no longer has (finished workouts keep them, see exercise()).
    for (final r in routines.values) {
      r.exercises.removeWhere((e) => !exercises.containsKey(e.exerciseId));
    }
    active?.exercises.removeWhere((e) => !exercises.containsKey(e.exerciseId));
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

  /// Replaces everything with [b] at once; this phone's active workout is dropped.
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
    overrides
      ..clear()
      ..addAll(d.overrides);
    defaultRest
      ..clear()
      ..addAll(d.defaultRest);
    // A backup made mid-workout brings that workout back, so its sets are not lost.
    active = d.active?.counts == true ? d.active : null;
    theme = d.theme;
    restAlert = d.restAlert;
    keepScreenOn = d.keepScreenOn;
    units = d.units;
    lastBackupOn = d.lastBackupOn ?? lastBackupOn;
    builderAnswers = d.builderAnswers;
    savesBlocked = false; // the user confirmed replacing everything, the unreadable file too
    _changed();
  }

  /// Clears plans, routines, workouts, custom exercises and the active workout.
  /// Preferences (theme, units, workout settings, exercise settings) stay.
  void resetData() {
    exercises.removeWhere((_, x) => x.custom);
    plans.clear();
    routines.clear();
    workouts.clear();
    overrides.removeWhere((k, _) => !exercises.containsKey(k));
    active = null;
    savesBlocked = false; // the user confirmed replacing everything, the unreadable file too
    _changed();
    onReset?.call();
  }

  void setUnits(String u) {
    assert(u == 'kg' || u == 'lb');
    units = u;
    _changed();
  }

  // ---------- lookups ----------

  /// The exercise with its Exercise detail settings applied; in lb the weight
  /// step defaults to 5 lb and the bar to 45 lb.
  Exercise exercise(String id) {
    // An id no longer in the library (an old backup) still shows in History.
    final e = exercises[id] ??
        Exercise(id: id, name: 'Removed exercise', type: SetType.weightReps, area: Area.push, equipment: Equipment.machine, restSec: 90, custom: true);
    final o = overrides[id] ?? const <String, num>{};
    final lb = units == 'lb';
    final inc = o['inc_$units']?.toDouble();
    return e.copyWith(
      restSec: o['restSec']?.toInt() ?? (e.type == SetType.timeDistance ? null : defaultRest[restCategory(e)]),
      increment: e.type != SetType.weightReps ? null : (lb ? fromDisplay(inc ?? 5, units) : inc),
      // Per unit, so a 20 kg bar never shows as 44.1 lb. 'barKg' is the pre-unit key.
      barKg: o['barKg_$units']?.toDouble() ?? (lb ? (e.barKg != null ? 45 * kgPerLb : null) : o['barKg']?.toDouble()),
    );
  }

  /// Sets Exercise detail settings; [increment] is in the current unit.
  void setOverride(String id, {int? restSec, double? increment, double? barKg}) {
    final o = overrides.putIfAbsent(id, () => {});
    if (restSec != null) o['restSec'] = restSec;
    if (increment != null) o['inc_$units'] = increment;
    if (barKg != null) o['barKg_$units'] = barKg;
    _changed();
  }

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
      target(exercise(exerciseId), slot ?? RoutineExercise(exerciseId), workouts, planId: planId, units: units);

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

  /// Adds a routine at the end of [p]; the first routine of an empty plan becomes next.
  Routine addRoutine(Plan p, String name, [List<RoutineExercise> exercises = const []]) {
    final r = Routine(id: _id('r'), planId: p.id, name: name.trim().isEmpty ? 'Routine' : name.trim(), exercises: _validExercises(exercises));
    routines[r.id] = r;
    p.routineIds.add(r.id);
    if (!p.routineIds.contains(p.nextRoutineId)) p.nextRoutineId = r.id;
    _changed();
    return r;
  }

  /// A copy of [r] right after it, named "(name) copy".
  Routine duplicateRoutine(Routine r) {
    final p = plan(r.planId)!;
    final c = Routine(id: _id('r'), planId: p.id, name: '${r.name} copy', exercises: [...r.exercises]);
    routines[c.id] = c;
    p.routineIds.insert(p.routineIds.indexOf(r.id) + 1, c.id);
    _changed();
    return c;
  }

  /// Moves the routine at [from] to final index [to] (from ReorderableListView's
  /// onReorder, first do `if (to > from) to--`). Next stays the same routine.
  void moveRoutine(Plan p, int from, int to) {
    final ids = p.routineIds;
    if (from < 0 || from >= ids.length) return;
    ids.insert(to.clamp(0, ids.length - 1), ids.removeAt(from));
    _changed();
  }

  /// Replaces [r]'s exercises (sets/reps edits, reorder, add, remove).
  /// An active workout keeps its own list; History keeps its snapshots.
  void setRoutineExercises(Routine r, List<RoutineExercise> exercises) {
    r.exercises = _validExercises(exercises);
    _changed();
  }

  /// Drops unknown exercise ids and keeps sets and reps in range.
  List<RoutineExercise> _validExercises(List<RoutineExercise> exs) => [
    for (final e in exs)
      if (exercises.containsKey(e.exerciseId))
        RoutineExercise(e.exerciseId,
            sets: e.sets.clamp(1, 10), repsMin: e.repsMin.clamp(1, 100), repsMax: e.repsMax.clamp(e.repsMin.clamp(1, 100), 100), start: e.start),
  ];

  /// Saves a whole edited plan in one go: [name] and [edited] routines in order,
  /// each (id of an existing routine of [p] or null for a new one, name, exercises).
  /// Routines of [p] left out are deleted; if next was one of them, next moves to
  /// the following surviving routine. Returns false (and changes nothing) when
  /// the name is empty or taken, or [edited] is empty.
  bool savePlan(Plan p, String name, List<(String?, String, List<RoutineExercise>)> edited) {
    final n = name.trim();
    if (n.isEmpty || edited.isEmpty || plans.any((x) => x != p && x.name.toLowerCase() == n.toLowerCase())) return false;
    final old = [...p.routineIds];
    final ids = <String>[];
    for (final (id, rName, exs) in edited) {
      final keep = id != null && old.contains(id) && !ids.contains(id) ? routines[id] : null;
      final r = keep ?? Routine(id: _id('r'), planId: p.id, name: '', exercises: []);
      r
        ..name = rName.trim().isEmpty ? (keep?.name ?? 'Routine') : rName.trim()
        ..exercises = _validExercises(exs);
      routines[r.id] = r;
      ids.add(r.id);
    }
    final i = old.indexOf(p.nextRoutineId);
    final next = i < 0 ? null : [...old.skip(i), ...old.take(i)].where(ids.contains).firstOrNull;
    for (final id in old.where((id) => !ids.contains(id))) {
      routines.remove(id);
    }
    p
      ..name = n
      ..routineIds = ids
      ..nextRoutineId = next ?? ids.first;
    _changed();
    return true;
  }

  // ---------- workout ----------

  /// [repeat]: Repeat from History, which never moves the rotation.
  Workout startWorkout({Plan? plan, Routine? routine, bool repeat = false}) {
    assert(active == null, 'only one workout at a time');
    final w = Workout(
      id: _id('w'),
      planId: plan?.id,
      routineId: routine?.id,
      planNameSnapshot: plan?.name,
      routineNameSnapshot: routine?.name ?? 'Free workout',
      localDate: dayKey(today),
      startedAt: now,
      repeat: repeat,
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
      target(exercise(e.exerciseId), slotFor(active!, e.exerciseId), workouts, planId: active!.planId, units: units);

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

  /// A set's pr means "best ever when it was logged". Recomputes [from] and, for a
  /// finished workout (History edits, delete, undo), every later one, then the active one.
  void _recomputePr(String exerciseId, Workout from) {
    final ex = exercise(exerciseId);
    final later = from == active
        ? <Workout>[]
        : ([for (final x in workouts) if (!x.startedAt.isBefore(from.startedAt)) x]..sort((a, b) => _before(a, b) ? -1 : 1));
    for (final w in [...later, ?active]) {
      _prFor(ex, w);
    }
  }

  /// Only the best set of [ex] in [w] keeps pr, and only if it beats every earlier workout.
  void _prFor(Exercise ex, Workout w) {
    final exerciseId = ex.id;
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
        if (x != w && (w == active || _before(x, w))) x,
    ]);
  }

  /// Started before [w]; equal start times go by save order.
  bool _before(Workout x, Workout w) =>
      x.startedAt.isBefore(w.startedAt) || (x.startedAt == w.startedAt && workouts.indexOf(x) < workouts.indexOf(w));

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

  /// "Save as routine" from Finish or History: the workout joins [p] and counts
  /// in it, unless [claim] is false (a past workout that already has a plan).
  Routine saveAsRoutine(Workout w, Plan p, String name, {bool claim = true}) {
    final r = Routine(
      id: _id('r'),
      planId: p.id,
      name: name,
      exercises: [for (final e in w.exercises) RoutineExercise(e.exerciseId, sets: e.logged.length.clamp(1, 10))],
    );
    routines[r.id] = r;
    p.routineIds.add(r.id);
    if (p.nextRoutineId.isEmpty) p.nextRoutineId = r.id; // a plan from createPlan
    if (claim) {
      w
        ..planId = p.id
        ..routineId = r.id
        ..planNameSnapshot = p.name
        ..routineNameSnapshot = name;
    }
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
  static List<WorkoutExercise> keptExercises(Workout w) => [
    for (final e in w.exercises)
      if (!e.skipped) e,
  ];

  /// Deletes a finished workout; returns it for Undo. Never moves the rotation.
  Workout deleteWorkout(Workout w) {
    workouts.remove(w);
    _recomputePrsAfter(w);
    _changed();
    return w;
  }

  void restoreWorkout(Workout w) {
    workouts.add(w);
    _recomputePrsAfter(w);
    _changed();
  }

  void _recomputePrsAfter(Workout w) {
    for (final id in {for (final e in w.exercises) e.exerciseId}) {
      _recomputePr(id, w);
    }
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
