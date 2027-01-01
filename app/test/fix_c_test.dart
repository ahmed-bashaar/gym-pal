import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/exercise_library.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/starter_plans.dart';
import 'package:gym_pal/data/storage.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/logic/reminders.dart';
import 'package:gym_pal/logic/set_text.dart';
import 'package:gym_pal/logic/units.dart';
import 'package:gym_pal/screens/plan_sheet.dart';
import 'package:gym_pal/screens/workout.dart';
import 'package:gym_pal/ui/app_scope.dart';
import 'package:gym_pal/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(AppState st, Widget home) => AppScope(
  state: st,
  child: MaterialApp(theme: gpTheme(Brightness.light), home: home),
);

class _ThrowingStorage extends MemoryStorage {
  bool failWrites = false;
  @override
  Future<String?> read() async => throw const FileSystemLikeException();
  @override
  Future<void> write(String d) async {
    if (failWrites) throw const FileSystemLikeException();
    data = d;
  }
}

class FileSystemLikeException implements Exception {
  const FileSystemLikeException();
}

void main() {
  test('reps only: optional added weight shows in the set and the Finish line', () {
    final pullUp = library.firstWhere((e) => e.id == 'pull-up');
    expect(formatSet(pullUp, LoggedSet(reps: 12), 'kg'), '12 reps');
    expect(formatSet(pullUp, LoggedSet(reps: 12, weight: 10), 'kg'), '12 reps + 10 kg');
    expect(formatSets(pullUp, [LoggedSet(reps: 8, weight: 10), LoggedSet(reps: 7, weight: 10)], 'kg'), '2 × 7 + 10 kg');
  });

  test('default rest: a changed category applies to exercises without their own rest, and persists', () async {
    final mem = MemoryStorage();
    final st = AppState(mem);
    expect(st.exercise('bench-press').restSec, 120); // untouched: the exercise's own rest
    expect(st.restDefault('big'), 120);
    st.setDefaultRest('big', 150);
    st.setDefaultRest('bodyweight', 45);
    expect(st.exercise('bench-press').restSec, 150);
    expect(st.exercise('plank').restSec, 45);
    expect(st.exercise('lateral-raise').restSec, 60); // small lifts not changed
    st.setOverride('bench-press', restSec: 90);
    expect(st.exercise('bench-press').restSec, 90); // the exercise's own setting wins
    await st.flush();
    final again = AppState(mem);
    await again.load();
    expect(again.exercise('deadlift').restSec, 150);
    again.resetData();
    expect(again.restDefault('big'), 150); // a setting, so reset keeps it
  });

  test('load never throws: a failing read starts empty with loadError set', () async {
    final st = AppState(_ThrowingStorage());
    await st.load();
    expect(st.loadError, isNotNull);
    expect(st.plans, isEmpty);
  });

  test('a failed save is retried by flush (app pause)', () async {
    final s = _ThrowingStorage()..failWrites = true;
    final st = AppState(s);
    st.addStarter(starters.first);
    await st.flush();
    expect(s.data, isNull);
    s.failWrites = false;
    await st.flush();
    expect(s.data, contains('Full Body'));
  });

  test('a backup naming an unknown exercise restores without a crash', () {
    final st = AppState(MemoryStorage());
    final p = st.addStarter(starters.first);
    st.debugAddWorkout(
      Workout(
        id: 'w1',
        routineNameSnapshot: 'Old',
        localDate: '2026-12-01',
        startedAt: DateTime(2026, 12, 1, 10),
        finishedAt: DateTime(2026, 12, 1, 11),
        exercises: [
          WorkoutExercise('gone-lift', logged: [LoggedSet(weight: 20, reps: 5)]),
        ],
      ),
    );
    final j = jsonDecode(st.backupJson()) as Map<String, Object?>;
    final routine = (j['routines'] as List).first as Map;
    (routine['exercises'] as List).add({'exerciseId': 'gone-lift', 'sets': 3});
    j['exerciseOverrides'] = {
      'gone-lift': {'restSec': 60},
    };
    final b = AppState.parseBackup(jsonEncode(j));
    expect(b.data.routines.values.expand((r) => r.exercises).any((e) => e.exerciseId == 'gone-lift'), isFalse);
    expect(b.data.overrides.containsKey('gone-lift'), isFalse);
    st.restore(b);
    expect(st.exercise('gone-lift').name, 'Removed exercise'); // History still shows the workout
    expect(st.plans.single.name, p.name);
  });

  test('a backup made mid-workout brings the workout back', () {
    final st = AppState(MemoryStorage());
    final p = st.addStarter(starters.first);
    final w = st.startWorkout(plan: p, routine: st.nextRoutine(p));
    st.logSet(w.exercises.first, LoggedSet(weight: 40, reps: 8));
    final b = AppState.parseBackup(st.backupJson());
    final other = AppState(MemoryStorage())..restore(b);
    expect(other.active?.loggedSets, 1);
  });

  test('stepper snaps to the increment grid in the display unit', () {
    expect(toDisplay(stepWeight(20, 1, 5 * kgPerLb, 'lb'), 'lb'), 45); // 44.09 lb → 45, not 49.09
    expect(toDisplay(stepWeight(20, -1, 5 * kgPerLb, 'lb'), 'lb'), 40);
    expect(stepWeight(21, 1, 2.5, 'kg'), 22.5);
  });

  test('reminders: capped below the Android alarm limit, ids below the fixed ones', () {
    final plans = [
      for (var i = 0; i < 100; i++)
        Plan(
          id: 'p$i',
          name: 'P$i',
          kit: Kit.gym,
          when: When.setDays,
          days: 127,
          routineIds: ['r'],
          nextRoutineId: 'r',
          createdOn: '2026-12-01',
          whenChangedOn: '2026-12-01',
          reminderOn: true,
        ),
    ];
    final r = plannedReminders(plans, [], DateTime(2026, 12, 16, 8), routineName: (_) => 'A');
    expect(r.length, maxReminders);
    expect(r.every((x) => x.id < 9000), isTrue);
  });

  testWidgets('plan sheet: a plan without an aim closes without asking', (t) async {
    final st = AppState(MemoryStorage());
    final p = st.createPlan('My routine');
    st.saveAsRoutine(
      Workout(
        id: 'w',
        routineNameSnapshot: 'x',
        localDate: '2026-12-01',
        startedAt: DateTime(2026, 12, 1),
        exercises: [WorkoutExercise('plank')],
      ),
      p,
      'R1',
    );
    late BuildContext ctx;
    await t.pumpWidget(
      _app(
        st,
        Scaffold(
          body: Builder(
            builder: (c) {
              ctx = c;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    openPlanSheet(ctx, p);
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Close'));
    await t.pumpAndSettle();
    expect(find.text('Keep this change?'), findsNothing);
    expect(p.weeklyAim, isNull);
  });

  testWidgets('a double tap on the keypad Done never logs a set', (t) async {
    final st = AppState(MemoryStorage());
    final p = st.addStarter(starters.first);
    st.startWorkout(plan: p, routine: st.nextRoutine(p));
    await t.pumpWidget(_app(st, const WorkoutScreen()));
    await t.pump();
    await t.tap(find.bySemanticsLabel(RegExp(r'^weight ')).first);
    await t.pumpAndSettle();
    await t.tap(find.text('DONE'));
    await t.pump();
    // The second tap of the double tap lands where Done was: on LOG SET.
    await t.tap(find.text('LOG SET 1 OF 3'), warnIfMissed: false);
    await t.pump();
    expect(st.active!.loggedSets, 0);

    // A tap of its own soon after does.
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 450)));
    await t.pumpAndSettle();
    await t.tap(find.text('LOG SET 1 OF 3'));
    await t.pump();
    expect(st.active!.loggedSets, 1);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });
}
