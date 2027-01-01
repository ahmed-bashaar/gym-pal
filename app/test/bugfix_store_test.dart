import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/starter_plans.dart';
import 'package:gym_pal/data/storage.dart';
import 'package:gym_pal/data/store.dart';

var now = DateTime(2026, 12, 18, 10);
AppState fresh([Storage? s]) => AppState(s ?? MemoryStorage(), clock: () => now);
Map<String, dynamic> js(AppState s) => jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>;

class Slow extends MemoryStorage {
  Slow(super.data);
  Completer<void>? gate;
  bool fail = true;
  @override
  Future<String?> read() async {
    if (fail) throw StateError('locked');
    final d = data;
    await gate?.future;
    return d;
  }
}

void main() {
  setUp(() => now = DateTime(2026, 12, 18, 10));

  test('Update routine keeps both settings of an exercise that is in the routine twice', () {
    final st = fresh();
    final p = st.addStarter(starters.first);
    final r = st.nextRoutine(p);
    st.savePlan(p, p.name, [
      (
        r.id,
        'Heavy light',
        const [
          RoutineExercise('bench-press', sets: 3, repsMin: 3, repsMax: 5),
          RoutineExercise('bench-press', sets: 2, repsMin: 12, repsMax: 15),
        ],
      ),
    ]);
    final w = st.startWorkout(plan: p, routine: r);
    st.logSet(w.exercises.first, LoggedSet(weight: 80, reps: 5));
    st.addExercises(['plank']);
    st.updateRoutine(r, w);
    st.finishActive();
    expect(r.exercises.map((e) => '${e.sets}x${e.repsMin}-${e.repsMax}').take(2), ['3x3-5', '2x12-15']);
  });

  test('the second slot of an exercise gets its own rep range in the workout', () {
    final st = fresh();
    final p = st.addStarter(starters.first);
    final r = st.nextRoutine(p);
    r.exercises = [
      const RoutineExercise('bench-press', sets: 3, repsMin: 3, repsMax: 5),
      const RoutineExercise('bench-press', sets: 2, repsMin: 12, repsMax: 15),
    ];
    final w = st.startWorkout(plan: p, routine: r);
    expect(st.activeTarget(w.exercises[1]).reps, 15);
  });

  test('swapping the second slot Always changes the second slot', () {
    final st = fresh();
    final p = st.addStarter(starters.first);
    final r = st.nextRoutine(p);
    r.exercises = [
      const RoutineExercise('bench-press', sets: 3, repsMin: 3, repsMax: 5),
      const RoutineExercise('bench-press', sets: 2, repsMin: 12, repsMax: 15),
    ];
    final w = st.startWorkout(plan: p, routine: r);
    st.swapExercise(w.exercises[1], 'push-up', always: true);
    expect(r.exercises.map((e) => e.exerciseId), ['bench-press', 'push-up']);
  });

  test('retryRead keeps the sets of the workout that was in progress in the file', () async {
    final old = fresh();
    final ow = old.startWorkout();
    old.addExercises(['bench-press']);
    old.logSet(ow.exercises.first, LoggedSet(weight: 60, reps: 8));
    final mem = Slow(jsonEncode(old.toJson()));
    now = now.add(const Duration(minutes: 5));
    final st = fresh(mem);
    await st.load();
    st.startWorkout();
    st.addExercises(['plank']);
    await st.flush();
    mem.fail = false;
    await st.retryRead();
    await st.flush();
    final ids = [...st.workouts.map((w) => w.id), st.active?.id];
    expect(ids, contains(ow.id));
  });

  group('a workout you forgot to finish', () {
    final lastSetAt = DateTime(2026, 12, 18, 18, 50);
    late MemoryStorage storage;
    late AppState appState;

    setUp(() {
      now = DateTime(2026, 12, 18, 18);
      storage = MemoryStorage();
      appState = fresh(storage);
      appState.startWorkout().exercises.add(WorkoutExercise('bench-press'));
      now = lastSetAt;
      appState.logSet(appState.active!.exercises.first, LoggedSet(weight: 60, reps: 8));
    });

    test('ends at its last set, also after the app was closed', () async {
      await appState.flush();
      final reopened = fresh(storage);
      await reopened.load();
      now = DateTime(2026, 12, 19, 8);

      expect(reopened.finishActive()!.finishedAt, lastSetAt);
    });

    test('ends when Finish is tapped if that is within the hour', () {
      now = lastSetAt.add(const Duration(minutes: 59));

      expect(appState.finishActive()!.finishedAt, now);
    });

    test('still ends at its last set if a missing one is added the next morning', () {
      now = DateTime(2026, 12, 19, 8);
      appState.logSet(appState.active!.exercises.first, LoggedSet(weight: 60, reps: 8));

      expect(appState.finishActive()!.finishedAt, lastSetAt);
    });

    test('goes on after a long break', () {
      now = lastSetAt.add(const Duration(minutes: 90));
      appState.logSet(appState.active!.exercises.first, LoggedSet(weight: 60, reps: 8));

      expect(appState.finishActive()!.finishedAt, now);
    });

    test('ends at its last set when it makes way for the one going on now', () async {
      await appState.flush();
      final blocked = Slow(storage.data);
      final later = fresh(blocked);
      await later.load();
      now = DateTime(2026, 12, 19, 8);
      later.startWorkout();
      blocked.fail = false;
      await later.retryRead();

      expect(later.workouts.single.finishedAt, lastSetAt);
    });
  });

  test('a reset while a retry reads is not undone by it', () async {
    final mem = Slow(jsonEncode((fresh()..addStarter(starters.first)).toJson()));
    final st = fresh(mem);
    await st.load();
    mem.fail = false;
    mem.gate = Completer();
    final retry = st.retryRead();
    st.resetData();
    mem.gate!.complete();
    await retry;
    await st.flush();
    expect(st.plans, isEmpty);
  });

  test('one non-finite number does not stop every later save', () async {
    final st0 = fresh();
    final w = st0.startWorkout();
    st0.addExercises(['bench-press']);
    st0.logSet(w.exercises.first, LoggedSet(weight: 77, reps: 8));
    st0.finishActive();
    final raw = jsonEncode(st0.toJson()).replaceFirst('77.0', '1e999');
    final mem = MemoryStorage(raw);
    final st = fresh(mem);
    await st.load();
    expect(st.loadError, isNull);
    st.addStarter(starters.first);
    await st.flush();
    st.deleteWorkout(st.workouts.single); // the bad value is gone
    await st.flush();
    st.setTheme('dark');
    await st.flush();
    expect(mem.data, contains('"dark"'));
  });

  test('a custom exercise with a library id does not remove the library one on reset', () async {
    final j = js(fresh());
    j['customExercises'] = [
      {'id': 'bench-press', 'name': 'Bench press'},
    ];
    final st = fresh(MemoryStorage(jsonEncode(j)));
    await st.load();
    st.resetData();
    final p = st.addStarter(starters.first);
    expect(st.exercise(st.nextRoutine(p).exercises[1].exerciseId).name, 'Bench press');
  });

  test('custom:false exercise survives the next save', () async {
    final j = js(fresh());
    j['customExercises'] = [
      {'id': 'xx', 'name': 'Sled', 'custom': false},
    ];
    final mem = MemoryStorage(jsonEncode(j));
    final st = fresh(mem);
    await st.load();
    st.setTheme('dark');
    await st.flush();
    final again = fresh(mem);
    await again.load();
    expect(again.exercises.containsKey('xx'), isTrue);
  });

  Workout withGone(AppState st) {
    final w = Workout(
      id: 'w1',
      routineNameSnapshot: 'Old',
      localDate: '2026-12-01',
      startedAt: DateTime(2026, 12, 1, 10),
      finishedAt: DateTime(2026, 12, 1, 11),
      exercises: [
        WorkoutExercise('gone-lift', logged: [LoggedSet(weight: 20, reps: 5)]),
      ],
    );
    st.debugAddWorkout(w);
    return w;
  }

  test('a free workout saved before the new name is a one-time workout; a name the user gave stays', () {
    final st = fresh();
    final plan = st.addStarter(starters.first);
    final json = jsonDecode(st.backupJson()) as Map<String, dynamic>
      ..['workouts'] = [
        for (final planId in [null, plan.id])
          {
            'id': 'w-$planId',
            'planId': planId,
            'routineNameSnapshot': 'Free workout',
            'localDate': '2026-12-01',
            'startedAt': '2026-12-01T10:00:00.000Z',
            'finishedAt': '2026-12-01T11:00:00.000Z',
            'exercises': [
              {
                'exerciseId': 'bench-press',
                'planned': 1,
                'logged': [
                  {'weight': 60, 'reps': 8},
                ],
              },
            ],
          },
      ];

    final loaded = AppState.parseBackup(jsonEncode(json)).data.workouts;

    expect(loaded.map((workout) => workout.routineNameSnapshot), ['One-time workout', 'Free workout']);
  });

  test('Save to a routine from a workout with a removed exercise is the same after a restart', () async {
    final mem = MemoryStorage();
    final st = fresh(mem);
    final p = st.createPlan('Mine');
    final r = st.saveAsRoutine(withGone(st), p, 'R');
    await st.flush();
    final again = fresh(mem);
    await again.load();
    expect(again.routines[r.id]!.exercises.length, r.exercises.length);
  });

  test('repeating a workout with a removed exercise keeps its sets over a restart', () async {
    final mem = MemoryStorage();
    final st = fresh(mem);
    final old = withGone(st);
    st.startWorkout(repeat: true);
    st.addExercises([for (final e in old.exercises) e.exerciseId]);
    st.logSet(st.active!.exercises.first, LoggedSet(weight: 20, reps: 5));
    await st.flush();
    final again = fresh(mem);
    await again.load();
    expect(again.active!.loggedSets, 1);
  });

  test('an exercise whose sets were all deleted in History is not saved into a routine', () {
    final st = fresh();
    final w = st.startWorkout();
    st.addExercises(['bench-press', 'plank']);
    st.logSet(w.exercises[0], LoggedSet(weight: 60, reps: 8));
    final s = st.logSet(w.exercises[1], LoggedSet(seconds: 30));
    st.finishActive();
    st.deleteSet(w.exercises[1], s, inWorkout: w);
    final r = st.saveAsRoutine(w, st.createPlan('Mine'), 'R');
    expect(r.exercises.map((e) => e.exerciseId), ['bench-press']);
  });

  test('two plans listing the same routines: only one keeps them', () async {
    final st0 = fresh()..addStarter(starters.first);
    final j = js(st0);
    final copy = Map<String, dynamic>.from((j['plans'] as List).first as Map)
      ..['id'] = 'p2'
      ..['name'] = 'Copy';
    (j['plans'] as List).add(copy);
    final st = fresh(MemoryStorage(jsonEncode(j)));
    await st.load();
    expect(st.loadError, isNull);
    // The routines stay with the first plan, and a plan left without any goes.
    expect(() => st.nextRoutine(st.plans.single), returnsNormally);
  });

  test('a routine listed twice does not trap the rotation', () async {
    final st0 = fresh()..addStarter(starters.firstWhere((s) => s.routines.length == 3));
    final j = js(st0);
    final ids = ((j['plans'] as List).first as Map)['routineIds'] as List;
    ids.insert(1, ids[0]); // A A B C
    final st = fresh(MemoryStorage(jsonEncode(j)));
    await st.load();
    final p = st.plans.single;
    for (var i = 0; i < 2; i++) {
      final w = st.startWorkout(plan: p, routine: st.nextRoutine(p));
      st.logSet(w.exercises.first, LoggedSet(weight: 20, reps: 8));
      st.finishActive();
    }
    expect(p.nextRoutineId, ids[3]);
  });

  test('names given by Save to a routine stay unique after a delete', () {
    final st = fresh();
    final p = st.createPlan('Mine');
    Workout w() => Workout(
      id: 'w',
      routineNameSnapshot: 'x',
      localDate: '2026-12-01',
      startedAt: now,
      exercises: [
        WorkoutExercise('plank', logged: [LoggedSet(seconds: 30)]),
      ],
    );
    final a = st.saveAsRoutine(w(), p, st.newRoutineName(p));
    st.saveAsRoutine(w(), p, st.newRoutineName(p));
    st.saveAsRoutine(w(), p, st.newRoutineName(p));
    st.deleteRoutine(a);
    st.saveAsRoutine(w(), p, st.newRoutineName(p));
    final names = st.routinesOf(p).map((r) => r.name).toList();
    expect(names.toSet().length, names.length, reason: '$names');
  });

  test('retryRead keeps plan names unique', () async {
    final mem = Slow(jsonEncode((fresh()..addStarter(starters.first)).toJson()));
    now = now.add(const Duration(minutes: 5));
    final st = fresh(mem);
    await st.load();
    st.addStarter(starters.first);
    mem.fail = false;
    await st.retryRead();
    expect(st.plans.map((p) => p.name).toSet().length, 2, reason: '${st.plans.map((p) => p.name)}');
  });

  test('deleteWorkout then Undo gives back the same file', () async {
    final st = fresh();
    for (var i = 0; i < 3; i++) {
      now = now.add(const Duration(days: 1));
      final w = st.startWorkout();
      st.addExercises(['bench-press']);
      st.logSet(w.exercises.first, LoggedSet(weight: 60.0 + i, reps: 8));
      st.finishActive();
    }
    List<String> dump() => [for (final w in st.workouts) jsonEncode(w.toJson())]..sort();
    final before = dump();
    st.restoreWorkout(st.deleteWorkout(st.workouts[1]));
    expect(dump(), before);
  });

  test('a removed plan merged back by retryRead: PR marks after merge are right', () async {
    final old = fresh();
    var w = old.startWorkout();
    old.addExercises(['bench-press']);
    old.logSet(w.exercises.first, LoggedSet(weight: 100, reps: 8));
    old.finishActive();
    final mem = Slow(jsonEncode(old.toJson()));
    now = now.add(const Duration(days: 1));
    final st = fresh(mem);
    await st.load();
    for (final kg in [50.0, 60.0]) {
      now = now.add(const Duration(hours: 1));
      w = st.startWorkout();
      st.addExercises(['bench-press']);
      st.logSet(w.exercises.first, LoggedSet(weight: kg, reps: 8));
      st.finishActive();
    }
    mem.fail = false;
    await st.retryRead();
    expect(st.workouts.last.exercises.first.logged.first.pr, isFalse);
  });

  test('Update routine keeps an exercise with logged sets that was then skipped', () {
    final st = fresh();
    final p = st.addStarter(starters.first);
    final r = st.nextRoutine(p);
    final w = st.startWorkout(plan: p, routine: r);
    final first = w.exercises.first;
    st.logSet(first, LoggedSet(weight: 20, reps: 5));
    w.exercises.toList().forEach(st.skipExercise);
    st.updateRoutine(r, w);
    expect(r.exercises.map((e) => e.exerciseId), [first.exerciseId]);
  });

  test('a failed write shows, and the next good one clears it', () async {
    final mem = FailingWrites();
    final st = fresh(mem);
    st.setTheme('dark');
    await st.flush();
    expect(st.saveFailed, isTrue);
    mem.isFull = false;
    st.setTheme('light');
    await st.flush();
    expect(st.saveFailed, isFalse);
    expect(mem.data, contains('"light"'));
  });

  test('odd values in a file are put right instead of crashing screens later', () async {
    final j = js(fresh()..addStarter(starters.first));
    ((j['plans'] as List).first as Map)
      ..['when'] = 'everyN'
      ..['everyN'] = 0
      ..['createdOn'] = 'soon'
      ..['reminderMinutes'] = 99999;
    j['lastBackupOn'] = 'never';
    final st = fresh(MemoryStorage(jsonEncode(j)));
    await st.load();
    final plan = st.plans.single;
    expect((plan.everyN, plan.reminderMinutes, st.lastBackupOn), (1, 24 * 60 - 1, null));
    expect(() => st.status(plan), returnsNormally);
  });

  test('times are saved in UTC and read back as local', () {
    final w = fresh().startWorkout();
    expect(w.toJson()['startedAt'], endsWith('Z'));
    final read = Workout.fromJson(jsonDecode(jsonEncode(w.toJson())) as Map<String, Object?>);
    expect((read.startedAt, read.startedAt.isUtc), (w.startedAt, false));
  });
}

class FailingWrites extends MemoryStorage {
  bool isFull = true;

  @override
  Future<void> write(String data) async {
    if (isFull) throw StateError('no space left');
    await super.write(data);
  }
}
