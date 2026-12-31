import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/day.dart';
import 'package:gym_pal/data/exercise_library.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/starter_plans.dart';
import 'package:gym_pal/data/storage.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/logic/number_format.dart';
import 'package:gym_pal/logic/personal_records.dart';
import 'package:gym_pal/logic/reminders.dart';
import 'package:gym_pal/logic/schedule.dart';
import 'package:gym_pal/logic/targets.dart';
import 'package:gym_pal/logic/units.dart';

// Fri 18 Dec 2026 (mock-data "today").
final fri = DateTime.utc(2026, 12, 18);
const tue = 1, friB = 4, sun = 6;
const mask = (1 << tue) | (1 << friB) | (1 << sun);

Plan mkPlan(When w, {int days = 0, int everyN = 2, int? aim, String changed = '2026-12-01'}) => Plan(
  id: 'p',
  name: 'Gym',
  kit: Kit.gym,
  when: w,
  days: days,
  everyN: everyN,
  weeklyAim: aim,
  routineIds: ['a', 'b', 'c'],
  nextRoutineId: 'a',
  createdOn: changed,
  whenChangedOn: changed,
);

Workout mkW(
  String date, {
  String planId = 'p',
  String? routineId,
  int sets = 1,
  String ex = 'bench-press',
  double kg = 80,
  int reps = 8,
}) => Workout(
  id: 'w$date$routineId$kg',
  planId: planId,
  routineId: routineId,
  routineNameSnapshot: 'x',
  localDate: date,
  startedAt: parseDay(date).add(const Duration(hours: 10)),
  finishedAt: parseDay(date).add(const Duration(hours: 11)),
  exercises: [
    WorkoutExercise(
      ex,
      logged: [for (var i = 0; i < sets; i++) LoggedSet(weight: kg, reps: reps)],
    ),
  ],
);

void main() {
  group('day', () {
    test('weekStart Mon and Sun', () {
      expect(weekStart(fri, 0), DateTime.utc(2026, 12, 14));
      expect(weekStart(fri, 6), DateTime.utc(2026, 12, 13));
      expect(longDay(fri), 'Fri 18 Dec');
    });
  });

  group('planStatus', () {
    test('set days: due on a mask day, else next mask day', () {
      final p = mkPlan(When.setDays, days: mask);
      expect(planStatus(p, [], fri).state, PlanState.today);
      final thu = addDays(fri, -1);
      final s = planStatus(p, [], thu);
      expect(s.state, PlanState.comingUp);
      expect(whenLabel(p, s, thu), 'Tomorrow');
      final wed = DateTime.utc(2026, 12, 16);
      expect(whenLabel(p, planStatus(p, [], wed), wed), 'Fri');
    });

    test('set days done on an off day counts; next set day unchanged', () {
      final p = mkPlan(When.setDays, days: mask);
      final thu = addDays(fri, -1);
      final s = planStatus(p, [mkW('2026-12-17')], thu);
      expect(s.state, PlanState.doneToday);
      expect(s.nextDay, fri);
    });

    test('every N: counts from last workout; late shows plain Today', () {
      final p = mkPlan(When.everyN, everyN: 2);
      final s = planStatus(p, [mkW('2026-12-16')], fri);
      expect(s.state, PlanState.today);
      expect(whenLabel(p, s, fri), 'Today');
      // done late (due Thu, done Sat) → next Mon
      final sat = DateTime.utc(2026, 12, 19);
      final s2 = planStatus(p, [mkW('2026-12-19')], sat);
      expect(s2.state, PlanState.doneToday);
      expect(s2.nextDay, DateTime.utc(2026, 12, 21));
      final s3 = planStatus(p, [mkW('2026-12-17')], fri);
      expect(s3.state, PlanState.comingUp);
      expect(whenLabel(p, s3, fri), 'Tomorrow');
      expect(planStatus(mkPlan(When.everyN, everyN: 3), [mkW('2026-12-17')], fri).nextDay, DateTime.utc(2026, 12, 20));
    });

    test('every N with no workouts is due from whenChangedOn', () {
      expect(planStatus(mkPlan(When.everyN, changed: '2026-12-18'), [], fri).state, PlanState.today);
      expect(planStatus(mkPlan(When.everyN, changed: '2026-12-20'), [], fri).state, PlanState.comingUp);
    });

    test('in order: ready unless done today; future lastDone counts as today', () {
      final p = mkPlan(When.inOrder);
      expect(planStatus(p, [], fri).state, PlanState.today);
      expect(planStatus(p, [mkW('2026-12-18')], fri).state, PlanState.doneToday);
      expect(planStatus(p, [mkW('2026-12-20')], fri).state, PlanState.doneToday);
      expect(whenLabel(p, planStatus(p, [], fri), fri), isNull);
    });

    test('0-set workouts never count', () {
      final p = mkPlan(When.inOrder);
      expect(planStatus(p, [mkW('2026-12-18', sets: 0)], fri).state, PlanState.today);
    });
  });

  group('labels', () {
    test('rule label in locale order', () {
      final p = mkPlan(When.setDays, days: mask);
      expect(ruleLabel(p), 'Tue Fri Sun');
      expect(ruleLabel(p, weekFirstDay: 6), 'Sun Tue Fri');
      expect(ruleLabel(mkPlan(When.inOrder)..weeklyAim = 3), '3 a week');
      expect(ruleLabel(mkPlan(When.inOrder)..weeklyAim = null), 'In order');
      expect(everyNLabel(1), 'Every day');
      expect(everyNLabel(2), 'Every other day');
      expect(everyNLabel(3), 'Every 3 days');
    });

    test('next line format', () {
      final p = mkPlan(When.inOrder);
      expect(nextLine(p, planStatus(p, [], fri), fri, 'Full Body B'), 'Next: Full Body B');
    });
  });

  group('weekCount', () {
    final ws = [mkW('2026-12-13'), mkW('2026-12-15'), mkW('2026-12-18')];
    test('Tue Fri Sun plan in en_GB (Mon start) and en_US (Sun start)', () {
      final p = mkPlan(When.setDays, days: mask);
      expect(weekCountLabel(p, ws, fri, weekFirstDay: 0), '2 of 3 this week');
      expect(weekCountLabel(p, ws, fri, weekFirstDay: 6), '3 of 3 this week');
    });
    test('mask counted only from whenChangedOn; n > d falls back', () {
      final p = mkPlan(When.setDays, days: mask, changed: '2026-12-16');
      // d = Fri + Sun from Wed 16; Tue 15 was before the change but still counts.
      expect(weekCountLabel(p, ws, fri), '2 of 2 this week');
      final p2 = mkPlan(When.setDays, days: 1 << sun, changed: '2026-12-16');
      expect(weekCountLabel(p2, ws, fri), '2 this week');
    });
    test('in order with aim, every N plain', () {
      expect(weekCountLabel(mkPlan(When.inOrder, aim: 3), ws, fri), '2 of 3 this week');
      expect(weekCountLabel(mkPlan(When.everyN), ws, fri), '2 this week');
    });
  });

  group('rotation', () {
    test('only the next routine advances, wrapping', () {
      final p = mkPlan(When.inOrder);
      advanceRotation(p, mkW('2026-12-18', routineId: 'b'));
      expect(p.nextRoutineId, 'a');
      advanceRotation(p, mkW('2026-12-18', routineId: 'a'));
      expect(p.nextRoutineId, 'b');
      p.nextRoutineId = 'c';
      advanceRotation(p, mkW('2026-12-18', routineId: 'c'));
      expect(p.nextRoutineId, 'a');
    });
  });

  group('targets', () {
    final bench = library.firstWhere((e) => e.id == 'bench-press');
    const slot = RoutineExercise('bench-press', sets: 3, repsMin: 8, repsMax: 12);

    test('per plan target falls back to global: gym 30, home 10, gym again ≥ 30', () {
      final ws = [
        mkW('2026-12-10', planId: 'gym', kg: 30, sets: 3),
        mkW('2026-12-12', planId: 'home', kg: 10, sets: 3),
      ];
      expect(target(bench, slot, ws, planId: 'gym').weight! >= 30, isTrue);
      expect(target(bench, slot, ws, planId: 'new').weight, 10);
      expect(target(bench, slot, ws).weight, 10);
    });

    test('progression: all sets at top → +increment, else +1 rep', () {
      final up = target(bench, slot, [mkW('2026-12-10', kg: 80, reps: 12, sets: 3)]);
      expect(up.weight, 82.5);
      expect(up.reps, 8);
      expect(up.up, isTrue);
      final same = target(bench, slot, [mkW('2026-12-10', kg: 80, reps: 8, sets: 3)]);
      expect(same.weight, 80);
      expect(same.reps, 9);
      expect(same.lastText, '3 × 8 @ 80 kg');
    });

    test('first time uses the slot start', () {
      final t = target(bench, const RoutineExercise('bench-press', start: 20), []);
      expect(t.firstTime, isTrue);
      expect(t.weight, 20);
    });

    test('plates per side', () {
      expect(platesPerSide(82.5, 20, 'kg'), [25, 5, 1.25]);
      expect(platesPerSide(20, 20, 'kg'), isEmpty);
      expect(platesPerSide(15, 20, 'kg'), isNull);
      expect(formatKg(82.5), '82.5');
      expect(formatKg(80), '80');
    });

    test('PR: heavier, or more reps at the same weight; none on first log', () {
      final ws = [mkW('2026-12-10', kg: 80, reps: 8)];
      expect(isPr(bench, LoggedSet(weight: 82.5, reps: 5), ws), isTrue);
      expect(isPr(bench, LoggedSet(weight: 80, reps: 9), ws), isTrue);
      expect(isPr(bench, LoggedSet(weight: 80, reps: 8), ws), isFalse);
      expect(isPr(bench, LoggedSet(weight: 100, reps: 1), []), isFalse);
    });
  });

  group('store', () {
    test('crossing midnight: a workout belongs to the day it started', () async {
      var clock = DateTime(2026, 12, 18, 23, 50);
      final st = AppState(MemoryStorage(), clock: () => clock);
      final p = st.addStarter(starters.firstWhere((s) => s.name == 'Core at home'));
      final w = st.startWorkout(plan: p, routine: st.nextRoutine(p));
      st.logSet(w.exercises.first, LoggedSet(seconds: 30));
      clock = DateTime(2026, 12, 19, 0, 40);
      final done = st.finishActive()!;
      expect(done.localDate, '2026-12-18');
      expect(st.routines[p.nextRoutineId]!.name, 'Core B');
    });

    test('0-set finish drops the workout and keeps the rotation', () {
      final st = AppState(MemoryStorage(), clock: () => DateTime(2026, 12, 18, 10));
      final p = st.addStarter(starters.first);
      st.startWorkout(plan: p, routine: st.nextRoutine(p));
      expect(st.finishActive(), isNull);
      expect(st.workouts, isEmpty);
      expect(st.nextRoutine(p).name, 'Full Body A');
    });

    test('unique plan names and JSON round trip', () async {
      final mem = MemoryStorage();
      final st = AppState(mem, clock: () => DateTime(2026, 12, 18, 10));
      st.addStarter(starters.first);
      final p2 = st.addStarter(starters.first);
      expect(p2.name, 'Full Body 2');
      expect(st.renamePlan(p2, 'full body'), isFalse);
      st.setWhen(p2, When.setDays, days: mask);
      await st.flush();
      final st2 = AppState(mem);
      await st2.load();
      expect(st2.plans.length, 2);
      expect(st2.plans[1].days, mask);
      expect(st2.plans[1].when, When.setDays);
    });

    test('newer file is kept aside and the app starts empty', () async {
      final mem = MemoryStorage('{"schemaVersion": 99}');
      final st = AppState(mem);
      await st.load();
      expect(st.loadError, isA<FormatException>());
      expect(mem.bad, '{"schemaVersion": 99}');
      expect(st.plans, isEmpty);
    });

    test('a broken file is kept aside and nothing half-loaded stays', () async {
      const raw = '{"plans": [], "workouts": [{"id": "w"}]}';
      final mem = MemoryStorage(raw);
      final st = AppState(mem);
      await st.load();
      expect(st.loadError, isNotNull);
      expect(mem.bad, raw);
      expect(st.workouts, isEmpty);
    });

    test('deleting the next routine moves next to the following one', () {
      final st = AppState(MemoryStorage(), clock: () => DateTime(2026, 12, 18, 10));
      final p = st.addStarter(starters.firstWhere((s) => s.name == 'Push / Pull / Legs'));
      st.deleteRoutine(st.nextRoutine(p));
      expect(st.nextRoutine(p).name, 'Pull day');
    });
  });

  group('reminders', () {
    String rn(Plan p) => 'Push day';
    final now = DateTime(2026, 12, 18, 9); // Fri 09:00

    test('off by default and never for in-order plans', () {
      expect(plannedReminders([mkPlan(When.setDays, days: mask)], [], now, routineName: rn), isEmpty);
      final p = mkPlan(When.inOrder)..reminderOn = true;
      expect(plannedReminders([p], [], now, routineName: rn), isEmpty);
    });

    test('set days: one per mask day at the chosen time, skipping a done today', () {
      final p = mkPlan(When.setDays, days: mask)..reminderOn = true;
      final r = plannedReminders([p], [], now, routineName: rn, horizon: 7);
      expect(r.map((x) => x.at.day), [18, 20, 22]);
      expect(r.first.at.hour, 18);
      expect(r.first.title, 'Gym: Push day today');
      final done = plannedReminders([p], [mkW('2026-12-18')], now, routineName: rn, horizon: 7);
      expect(done.map((x) => x.at.day), [20, 22]);
    });

    test('past time today is skipped', () {
      final p = mkPlan(When.setDays, days: mask)
        ..reminderOn = true
        ..reminderMinutes = 8 * 60;
      expect(plannedReminders([p], [], now, routineName: rn, horizon: 7).first.at.day, 20);
    });

    test('every N follows the last workout', () {
      final p = mkPlan(When.everyN, everyN: 2)..reminderOn = true;
      final r = plannedReminders([p], [mkW('2026-12-17')], now, routineName: rn, horizon: 6);
      expect(r.map((x) => x.at.day), [19, 21, 23]);
      final due = plannedReminders([p], [mkW('2026-12-15')], now, routineName: rn, horizon: 5);
      expect(due.map((x) => x.at.day), [18, 20, 22]);
    });
  });
}
