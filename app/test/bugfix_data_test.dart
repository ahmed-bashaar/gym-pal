import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/starter_plans.dart';
import 'package:gym_pal/data/storage.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/logic/units.dart';
import 'package:gym_pal/logic/set_text.dart';
import 'package:gym_pal/screens/exercise_detail.dart';
import 'package:gym_pal/screens/finish.dart';
import 'package:gym_pal/ui/app_scope.dart';
import 'package:gym_pal/ui/theme.dart';
import 'package:gym_pal/ui/widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Read always fails, like an I/O error; writes are recorded.
class _BrokenRead extends MemoryStorage {
  _BrokenRead(super.data);
  @override
  Future<String?> read() async => throw StateError('locked');
}

Widget _app(AppState st, Future<Object?> Function(BuildContext) open) => AppScope(
  state: st,
  child: MaterialApp(
    theme: gpTheme(Brightness.light),
    home: Scaffold(
      body: Builder(
        builder: (c) => TextButton(onPressed: () => open(c), child: const Text('open')),
      ),
    ),
  ),
);

void main() {
  late DateTime now;
  late AppState st;

  /// A finished free workout of bench sets (kg, reps) at [at].
  Workout bench(DateTime at, List<(double, int)> sets) {
    now = at;
    final w = st.startWorkout();
    st.addExercises(['bench-press']);
    for (final (kg, r) in sets) {
      st.logSet(w.exercises.first, LoggedSet(weight: kg, reps: r));
    }
    return st.finishActive()!;
  }

  bool pr(Workout w) => w.exercises.first.logged.any((s) => s.pr);

  setUp(() {
    now = DateTime(2026, 12, 7, 10);
    st = AppState(MemoryStorage(), clock: () => now);
  });

  group('B1 failed read', () {
    test('blocks every save until a later load succeeds; no copy claimed', () async {
      final good = jsonEncode((AppState(MemoryStorage())..addStarter(starters.first)).toJson());
      final mem = _BrokenRead(good);
      final s = AppState(mem);
      await s.load();
      expect(s.loadError, isNotNull);
      expect(s.savesBlocked, isTrue);
      expect(s.copyKept, isFalse);
      s.setTheme('dark');
      await s.flush();
      expect(mem.data, good); // the real file is untouched
    });

    test('an unparsable file is kept aside and saves go on', () async {
      final mem = MemoryStorage('{not json');
      final s = AppState(mem);
      await s.load();
      expect(s.copyKept, isTrue);
      expect(s.savesBlocked, isFalse);
      s.setTheme('dark');
      await s.flush();
      expect(mem.data, contains('"dark"'));
    });
  });

  group('PRs mean best ever at the time (B2, H1, L4)', () {
    test('a History edit compares only against earlier workouts and rechecks later ones', () {
      bench(DateTime(2026, 12, 1), [(60, 8)]);
      final b = bench(DateTime(2026, 12, 2), [(70, 8)]);
      final c = bench(DateTime(2026, 12, 3), [(80, 8)]);
      expect([pr(b), pr(c)], [true, true]);
      final e = b.exercises.first;
      st.editSet(e, e.logged.first, (set) => set.reps = 9, inWorkout: b);
      expect([pr(b), pr(c)], [true, true]); // later 80 kg does not take B's badge
      st.editSet(e, e.logged.first, (set) => set.weight = 100, inWorkout: b);
      expect([pr(b), pr(c)], [true, false]); // C no longer beats B
    });

    test('delete and undo recheck later workouts', () {
      bench(DateTime(2026, 12, 1), [(80, 5)]);
      final mon = bench(DateTime(2026, 12, 7), [(100, 5)]);
      final thu = bench(DateTime(2026, 12, 10), [(100, 5)]);
      expect([pr(mon), pr(thu)], [true, false]);
      st.deleteWorkout(mon);
      expect(pr(thu), isTrue);
      st.restoreWorkout(mon);
      expect([pr(mon), pr(thu)], [true, false]);
    });
  });

  test('B3: the +1 rep target is loadable after a unit switch', () {
    bench(DateTime(2026, 12, 1), [(60, 8), (60, 8), (60, 8)]);
    st.setUnits('lb');
    final t = st.targetFor('bench-press');
    expect(toDisplay(t.weight!, 'lb') % 5, 0);
  });

  test('L3: a ramp works at its heaviest set', () {
    final w = bench(DateTime(2026, 12, 1), [(60, 5), (70, 5), (70, 5)]);
    expect(st.targetFor('bench-press').weight, 70);
    expect(formatSets(st.exercise('bench-press'), w.exercises.first.logged, 'kg'), '2 × 5 @ 70 kg');
  });

  test('L1: Repeat never moves the rotation, also after a reload', () {
    final p = st.addStarter(starters.first);
    final next = p.nextRoutineId;
    final w = st.startWorkout(plan: p, routine: st.nextRoutine(p), repeat: true);
    expect(Workout.fromJson(jsonDecode(jsonEncode(w.toJson())) as Map<String, Object?>).repeat, isTrue);
    st.logSet(w.exercises.first, LoggedSet(weight: 20, reps: 10));
    st.finishActive();
    expect(p.nextRoutineId, next);
  });

  testWidgets('B4/M2: Finish after midnight counts the workout in the week it started', (t) async {
    now = DateTime(2026, 12, 13, 23, 50); // Sunday; the week starts Monday
    final p = st.addStarter(starters.first);
    st.setWhen(p, When.setDays, days: 0x7f);
    final w = st.startWorkout(plan: p, routine: st.nextRoutine(p));
    st.logSet(w.exercises.first, LoggedSet(weight: 20, reps: 10));
    now = DateTime(2026, 12, 14, 0, 10);
    await t.pumpWidget(_app(st, showFinishSheet));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(find.textContaining('1 of 1 this week'), findsOneWidget);
    expect(find.textContaining('Next: Today'), findsOneWidget); // Monday is today, not tomorrow
  });

  testWidgets('M1: Exercise detail target uses the last session’s slot', (t) async {
    final p = st.addStarter(starters.first);
    final r = st.nextRoutine(p);
    final id = r.exercises.first.exerciseId;
    r.exercises[0] = RoutineExercise(id, sets: 2, repsMin: 8, repsMax: 12);
    final w = st.startWorkout(plan: p, routine: r);
    for (var i = 0; i < 2; i++) {
      st.logSet(w.exercises.first, LoggedSet(weight: 60, reps: 12));
    }
    st.finishActive();
    final want = st.targetFor(id, slot: r.exercises[0], planId: p.id);
    expect(want.weight, greaterThan(60)); // 2 × 12 hit the top of a 2-set slot
    await t.pumpWidget(_app(st, (c) => showExerciseDetail(c, id)));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(find.text('${formatWeightWithUnit(want.weight!, 'kg')} × ${want.reps}'), findsOneWidget);
  });

  testWidgets('L2: a primary button that appears as a sheet closes ignores the tail of a double tap', (t) async {
    var shown = false, started = 0;
    await t.pumpWidget(
      MaterialApp(
        theme: gpTheme(Brightness.light),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (c, set) => Column(
              children: [
                TextButton(
                  onPressed: () async {
                    await showGpSheet<void>(
                      c,
                      builder: (s) => TextButton(onPressed: () => Navigator.pop(s), child: const Text('Done')),
                    );
                    set(() => shown = true);
                  },
                  child: const Text('open'),
                ),
                if (shown) GpButton('Start', onPressed: () => started++),
              ],
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
    await t.tap(find.text('Start'));
    expect(started, 0);
  });

  testWidgets('M3: the stepper value stays on one line at 200% text', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: gpTheme(Brightness.light),
        home: MediaQuery(
          data: const MediaQueryData(size: Size(360, 800), textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: GpStepper(value: '102.5', unit: 'kg', semantic: 'weight', onMinus: () {}, onPlus: () {}),
          ),
        ),
      ),
    );
    final h = t.getSize(find.text('102.5')).height;
    expect(h, lessThan(GpText.numLg.fontSize! * 2 * 1.5)); // one line, not two
  });
}
