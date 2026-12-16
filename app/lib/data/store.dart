import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../logic/schedule.dart';
import '../logic/targets.dart';
import 'day.dart';
import 'models.dart';
import 'seed.dart';

const schemaVersion = 2;

/// Where the JSON lives. The app documents folder is covered by Android Auto Backup.
abstract class Storage {
  Future<String?> read();
  Future<void> write(String data);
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
}

class MemoryStorage implements Storage {
  String? data;
  MemoryStorage([this.data]);
  @override
  Future<String?> read() async => data;
  @override
  Future<void> write(String d) async => data = d;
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

  DateTime get now => _clock();
  DateTime get today => dayOf(now);

  int _seq = 0;
  String _id(String p) => '$p${now.microsecondsSinceEpoch.toRadixString(36)}${(_seq++).toRadixString(36)}';

  // ---------- persistence ----------

  Future<void>? _pending;
  bool _dirty = false;

  Future<void> load() async {
    final raw = await storage.read();
    if (raw != null) _fromJson(jsonDecode(raw) as Map<String, Object?>);
    notifyListeners();
  }

  void _changed() {
    notifyListeners();
    _dirty = true;
    _pending ??= _flush();
  }

  Future<void> _flush() async {
    while (_dirty) {
      _dirty = false;
      await storage.write(jsonEncode(toJson()));
    }
    _pending = null;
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
      };

  void _fromJson(Map<String, Object?> j) {
    final v = (j['schemaVersion'] as num?)?.toInt() ?? 1;
    if (v > schemaVersion) throw const FormatException('Update Gym Pal to restore this file');
    List<Map<String, Object?>> list(String k) =>
        [for (final x in (j[k] as List? ?? const [])) (x as Map).cast<String, Object?>()];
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
    final a = j['active'];
    active = a == null ? null : Workout.fromJson((a as Map).cast<String, Object?>());
    // Repair: drop dangling routine ids; nextRoutineId must be in the plan.
    for (final p in plans) {
      p.routineIds.removeWhere((id) => !routines.containsKey(id));
      if (p.routineIds.isNotEmpty && !p.routineIds.contains(p.nextRoutineId)) p.nextRoutineId = p.routineIds.first;
    }
    plans.removeWhere((p) => p.routineIds.isEmpty);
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
    s.pr = isPr(exercise(e.exerciseId), s, workouts, current: active);
    _changed();
    return s;
  }

  /// [inWorkout]: the finished workout holding [s] (History edits); defaults to the active one.
  void editSet(WorkoutExercise e, LoggedSet s, {double? weight, int? reps, int? seconds, Workout? inWorkout}) {
    if (weight != null) s.weight = weight;
    if (reps != null) s.reps = reps;
    if (seconds != null) s.seconds = seconds;
    final cur = inWorkout ?? active;
    s.pr = isPr(exercise(e.exerciseId), s, [for (final w in workouts) if (w != cur) w], current: cur);
    _changed();
  }

  void deleteSet(WorkoutExercise e, LoggedSet s) {
    e.logged.remove(s); // the planned count stays, so the set re-opens
    _changed();
  }

  void addSet(WorkoutExercise e) {
    e.planned++;
    _changed();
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
      exercises: [
        for (final e in w.exercises) RoutineExercise(e.exerciseId, sets: e.logged.length.clamp(1, 10)),
      ],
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
