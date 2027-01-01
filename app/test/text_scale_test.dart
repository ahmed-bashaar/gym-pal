import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/starter_plans.dart';
import 'package:gym_pal/data/storage.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/screens/exercise_detail.dart';
import 'package:gym_pal/screens/plan_sheet.dart';
import 'package:gym_pal/screens/session.dart';
import 'package:gym_pal/screens/settings.dart';
import 'package:gym_pal/screens/shell.dart';
import 'package:gym_pal/screens/swap_sheet.dart';
import 'package:gym_pal/screens/train.dart';
import 'package:gym_pal/screens/workout.dart';
import 'package:gym_pal/ui/app_scope.dart';
import 'package:gym_pal/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

/// Phone-sized view at 200% text; any RenderFlex overflow fails the test via takeException.
void _phone200(WidgetTester t) {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = 2;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
}

Widget _app(AppState st, Widget home) => AppScope(
  state: st,
  child: MaterialApp(theme: gpTheme(Brightness.light), home: home),
);

void main() {
  testWidgets('plan builder and editor lay out at 200% text', (t) async {
    _phone200(t);
    final st = AppState(MemoryStorage());
    await t.pumpWidget(_app(st, const Shell()));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await t.scrollUntilVisible(find.text('Build a routine'), 200);
    await t.pumpAndSettle();
    await t.tap(find.text('Build a routine'));
    await t.pumpAndSettle();
    await t.tap(find.text('CONTINUE'));
    await t.pumpAndSettle();
    for (final a in ['3 days', '45 min', 'Build muscle', 'New to lifting']) {
      // Answers right after the last one are ignored for 1 s of real time (double taps).
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1100)));
      await t.scrollUntilVisible(find.text(a), 200);
      await t.tap(find.text(a));
      await t.pumpAndSettle();
    }
    expect(find.text('SAVE ROUTINE'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.tap(find.text('Adjust it'));
    await t.pumpAndSettle();
    expect(find.text('NEW ROUTINE'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('plan sheet, swap sheet, exercise detail and settings lay out at 200% text', (t) async {
    _phone200(t);
    final st = AppState(MemoryStorage());
    final p = st.addStarter(starters.first);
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
    expect(t.takeException(), isNull);
    Navigator.pop(ctx);
    await t.pumpAndSettle();

    final w = st.startWorkout(plan: p, routine: st.nextRoutine(p));
    showSwapSheet(ctx, w.exercises[1]);
    await t.pumpAndSettle();
    expect(find.text('Swap'), findsOneWidget);
    expect(t.takeException(), isNull);
    Navigator.pop(ctx);
    await t.pumpAndSettle();

    showExerciseDetail(ctx, 'back-squat');
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    Navigator.pop(ctx);
    await t.pumpAndSettle();

    Navigator.push(ctx, MaterialPageRoute<void>(builder: (_) => const SettingsScreen()));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  Workout benchDay(AppState st, String day) => Workout(
    id: 'w$day',
    routineNameSnapshot: 'Push day',
    localDate: day,
    startedAt: DateTime.parse('${day}T10:00:00'),
    finishedAt: DateTime.parse('${day}T11:00:00'),
    exercises: [
      WorkoutExercise('bench-press', logged: [for (var i = 0; i < 3; i++) LoggedSet(weight: 100, reps: 10)]),
    ],
  );

  testWidgets('workout with a last session lays out at 200% text', (t) async {
    _phone200(t);
    final st = AppState(MemoryStorage());
    final p = st.addStarter(starters.firstWhere((s) => s.name == 'Push / Pull / Legs'));
    st.debugAddWorkout(benchDay(st, '2026-12-01'));
    st.startWorkout(plan: p, routine: st.nextRoutine(p)); // Push day: bench first
    await t.pumpWidget(_app(st, const WorkoutScreen()));
    await t.pump();
    expect(find.bySemanticsLabel(RegExp('Last time 3 × 10 @ 100')), findsWidgets);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('session detail set editor lays out at 200% text', (t) async {
    _phone200(t);
    final st = AppState(MemoryStorage(), clock: () => DateTime(2026, 12, 18));
    final w = benchDay(st, '2026-12-01');
    st.debugAddWorkout(w);
    await t.pumpWidget(_app(st, SessionScreen(workout: w)));
    await t.tap(find.bySemanticsLabel(RegExp(r'^Set 1,')));
    await t.pumpAndSettle();
    expect(find.text('Delete set'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('a Coming up card lays out at 200% text', (t) async {
    _phone200(t);
    final st = AppState(MemoryStorage());
    st.addStarter(starters.first);
    final core = st.addStarter(starters.firstWhere((s) => s.name == 'Core at home'));
    // Set days on every day but today, so it shows under Coming up.
    st.setWhen(core, When.setDays, days: 127 & ~(1 << (st.today.weekday - 1)));
    await t.pumpWidget(_app(st, const Scaffold(body: TrainScreen())));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.bySemanticsLabel(RegExp(r'^Start .* early')), 200);
    expect(t.takeException(), isNull);
  });
}
