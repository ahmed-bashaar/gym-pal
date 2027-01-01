import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/builder_exercises.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/storage.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/logic/best_set.dart';
import 'package:gym_pal/logic/builder_answers.dart';
import 'package:gym_pal/logic/day_labels.dart';
import 'package:gym_pal/logic/plan_builder.dart';
import 'package:gym_pal/logic/reminders.dart';
import 'package:gym_pal/logic/routine_slots.dart';
import 'package:gym_pal/logic/schedule.dart';
import 'package:gym_pal/logic/set_text.dart';
import 'package:gym_pal/logic/units.dart';
import 'package:gym_pal/screens/exercise_detail.dart';
import 'package:gym_pal/screens/set_hints.dart';
import 'package:gym_pal/screens/set_steppers.dart';
import 'package:gym_pal/screens/workout_session.dart';
import 'package:gym_pal/ui/app_scope.dart';
import 'package:gym_pal/ui/keypad.dart';
import 'package:gym_pal/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late DateTime now;
  late AppState st;
  setUp(() {
    now = DateTime(2026, 12, 1, 10);
    st = AppState(MemoryStorage(), clock: () => now);
  });

  Workout log(String id, List<LoggedSet> sets) {
    st.startWorkout();
    st.addExercises([id]);
    for (final s in sets) {
      st.logSet(st.active!.exercises.first, s);
    }
    final w = st.finishActive()!;
    now = now.add(const Duration(days: 2));
    return w;
  }

  WorkoutExercise begin(String id) {
    st.startWorkout();
    st.addExercises([id]);
    return st.active!.exercises.first;
  }

  Widget app(Widget child) => AppScope(
    state: st,
    child: MaterialApp(
      theme: gpTheme(Brightness.light),
      home: Scaffold(body: child),
    ),
  );
  double lb(double kg) => toDisplay(kg, 'lb');
  LoggedSet lbSet(double w, int r) => LoggedSet(weight: fromDisplay(w, 'lb'), reps: r);

  test('lb: squat 3 x 8 @ 135 lb with a 10 lb step is not prefilled lighter next time', () {
    st.setUnits('lb');
    st.setOverride('back-squat', increment: 10);
    log('back-squat', [for (var i = 0; i < 3; i++) lbSet(135, 8)]);
    final t = st.targetFor('back-squat');
    expect(t.lastText, '3 × 8 @ 135 lb');
    expect(lb(t.weight!), 135);
  });
  test('lb, default step: 12.5 lb dumbbells are not prefilled as 10', () {
    st.setUnits('lb');
    log('lateral-raise', [for (var i = 0; i < 3; i++) lbSet(12.5, 9)]);
    expect(lb(st.targetFor('lateral-raise').weight!), 12.5);
  });
  test('lb, 10 lb step: all reps done at 135 → 145, not 150', () {
    st.setUnits('lb');
    st.setOverride('back-squat', increment: 10);
    log('back-squat', [for (var i = 0; i < 3; i++) lbSet(135, 12)]);
    expect(st.targetFor('back-squat').upTo, '145 lb');
  });

  test('lb: EZ-bar curl does not start at, and is not held above, a 45 lb bar', () {
    st.setUnits('lb');
    expect(lb(st.exercise('ez-bar-curl').barKg!), lessThan(30)); // 10 kg in the library
    expect(lb(st.targetFor('ez-bar-curl').weight!), lessThan(30));
  });
  testWidgets('lb: minus on a 35 lb EZ-bar curl does not raise the weight', (t) async {
    st.setUnits('lb');
    final values = lbSet(35, 8);
    await t.pumpWidget(
      app(SetSteppers(exercise: st.exercise('ez-bar-curl'), values: values, units: 'lb', onChange: (c) => c(values))),
    );
    await t.tap(find.byTooltip('Less weight'));
    expect(lb(values.weight!), lessThan(35));
  });

  test('weighted pull-ups: next session is prefilled with last time\'s added weight', () {
    log('pull-up', [for (var i = 0; i < 3; i++) LoggedSet(weight: 10, reps: 8)]);
    expect(nextDraft(st, begin('pull-up')).weight, 10);
  });

  test('the builder: a no-equipment beginner\'s full-body day has upper-body work', () {
    const upper = {
      Move.horizontalPush,
      Move.verticalPush,
      Move.triceps,
      Move.horizontalPull,
      Move.verticalPull,
      Move.biceps,
      Move.chestIso,
      Move.shoulderIso,
      Move.rearShoulder,
    };
    final plan = buildPlan(BuilderAnswers.defaults.copyWith(gear: {}));
    for (final (name, slots) in plan.routines) {
      final ids = [for (final s in slots) s.exerciseId];
      expect(ids.any((id) => upper.contains(builderMeta[id]!.move)), isTrue, reason: '$name: $ids');
    }
  });

  test('same 5 km slower is not a better set', () {
    final e = st.exercise('outdoor-run');
    expect(
      compareSets(e, LoggedSet(seconds: 1800, distanceKm: 5), LoggedSet(seconds: 1500, distanceKm: 5)),
      lessThanOrEqualTo(0),
    );
  });
  testWidgets('Exercise detail: 5 km in 30:00 after 25:00 shows no "Better"', (t) async {
    log('outdoor-run', [LoggedSet(seconds: 1500, distanceKm: 5)]);
    log('outdoor-run', [LoggedSet(seconds: 1800, distanceKm: 5)]);
    await t.pumpWidget(
      app(
        Builder(
          builder: (c) => TextButton(onPressed: () => showExerciseDetail(c, 'outdoor-run'), child: const Text('open')),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel('Better than the time before'), findsNothing);
  });

  test('a routine with 1 × 45 min cardio is not about 5 min', () {
    final e = st.exercise('treadmill');
    const slot = RoutineExercise('treadmill', sets: 1, start: 45 * 60);
    expect(slotLabel(e, slot), '1 × 45 min');
    final r = Routine(id: 'r', planId: 'p', name: 'Cardio', exercises: [slot]);
    expect(st.estimateMinutes(r), closeTo(45, 5));
  });

  testWidgets('barbell with a 2 kg step: the plates line adds up to the weight shown', (t) async {
    st.setOverride('bench-press', increment: 2);
    log('bench-press', [for (var i = 0; i < 3; i++) LoggedSet(weight: 80, reps: 12)]);
    final we = begin('bench-press');
    final d = nextDraft(st, we);
    expect(d.weight, 82);
    await t.pumpWidget(app(SetHints(workoutExercise: we, values: d, isEditing: false)));
    expect(find.textContaining('25 + 5 per side', findRichText: true), findsNothing); // that is 80 kg
  });

  test('the same session reads the same in Exercise detail and on Finish', () {
    final w = log('push-up', [
      for (final r in [12, 10, 8]) LoggedSet(reps: r),
    ]);
    final e = st.exercise('push-up');
    final s = w.exercises.first;
    expect(formatSets(e, s.logged, 'kg'), '3 × 8');
    expect(st.targetFor('push-up').lastText, '3 × 8');
    expect(formatSets(e, s.logged, 'kg', showsUnit: false), '3 × 8');
  });
  test('a ramp 40, 60, 80 is not three sets at 80', () {
    final w = log('bench-press', [
      LoggedSet(weight: 40, reps: 10),
      LoggedSet(weight: 60, reps: 8),
      LoggedSet(weight: 80, reps: 5),
    ]);
    final e = st.exercise('bench-press');
    expect(st.targetFor('bench-press').lastText, '1 × 5 @ 80 kg');
    expect(formatSets(e, w.exercises.first.logged, 'kg', showsUnit: false), isNot('3 × 5 @ 80'));
  });
  test('same ramp on Finish', () {
    final sets = [LoggedSet(weight: 40, reps: 10), LoggedSet(weight: 60, reps: 8), LoggedSet(weight: 80, reps: 5)];
    expect(formatSets(st.exercise('bench-press'), sets, 'kg'), isNot('3 × 5 @ 80 kg'));
  });

  test('no "today, tap to start" reminder while that plan is being trained', () {
    now = DateTime(2026, 12, 4, 17, 30);
    final p = st.addStarter(buildPlan(BuilderAnswers.defaults));
    st.setWhen(p, When.setDays, days: 127);
    st.setReminder(p, on: true); // 18:00
    st.startWorkout(plan: p, routine: st.nextRoutine(p));
    st.logSet(st.active!.exercises.first, LoggedSet(weight: 20, reps: 8));
    // The same call as Notifications._remindersFor.
    final rs = plannedReminders(
      st.plans,
      st.workouts,
      st.now,
      routineName: (p) => st.nextRoutine(p).name,
      activePlanId: st.active!.planId,
    );
    expect(rs.first.at, isNot(DateTime(2026, 12, 4, 18)));
  });

  test('week start: English phone in Germany, the Netherlands or Egypt', () {
    expect(['en_DE', 'en_NL', 'en_150', 'en_EG', 'en_IN', 'pt_PT', 'de'].map(localeWeekFirstDay), [
      0,
      0,
      0,
      5,
      6,
      6,
      0,
    ]);
  });

  testWidgets('keypad: Done without typing changes nothing', (t) async {
    num? result = 1;
    await t.pumpWidget(
      app(
        Builder(
          builder: (c) => TextButton(
            onPressed: () async => result = await showKeypad(c, 'Weight', 132.28, 'lb'),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.tap(find.text('DONE'));
    await t.pumpAndSettle();
    expect(result, isNull);
  });

  test('lb: the weight filled in and the same weight typed are one weight', () {
    const units = 'lb';
    for (var pounds = 50.0; pounds <= 500; pounds += 5) {
      final filledIn = roundToLoadable(fromDisplay(pounds - 5, units) + fromDisplay(5, units), units, 2.5);
      expect(filledIn, fromDisplay(pounds, units), reason: '$pounds lb');
    }

    final saved = LoggedSet(weight: fromDisplay(220, units) + fromDisplay(5, units), reps: 5);
    expect(LoggedSet.fromJson(saved.toJson()).weight, fromDisplay(225, units));
    expect(LoggedSet.fromJson(LoggedSet(weight: 82.5).toJson()).weight, 82.5);
  });

  test('dates of another year show the year', () {
    final today = DateTime(2026, 12, 18);
    expect(shortDay(DateTime(2025, 12, 4), today), '4 Dec 2025');
    expect(historyDay(DateTime(2025, 12, 4), today), 'Thu 4 Dec 2025');
    expect(historyDay(DateTime(2026, 12, 4), today), 'Fri 4 Dec');
  });

  test('a cardio exercise added to a workout asks for one set', () => expect(begin('treadmill').planned, 1));

  test('distance stepped back to 0 shows no distance', () {
    final w = log('treadmill', [LoggedSet(seconds: 1200, distanceKm: 0)]);
    expect(formatSets(st.exercise('treadmill'), w.exercises.first.logged, 'kg', showsUnit: false), '20:00');
  });

  testWidgets('a run starts from the last time and distance, and the hint shows both', (t) async {
    log('outdoor-run', [LoggedSet(seconds: 1500, distanceKm: 5)]);
    final run = begin('outdoor-run');
    final draft = nextDraft(st, run);
    expect((draft.seconds, draft.distanceKm), (1500, 5));

    await t.pumpWidget(app(SetHints(workoutExercise: run, values: draft, isEditing: false)));
    expect(find.bySemanticsLabel('Last time 25:00 · 5 km'), findsOneWidget);
  });
}
