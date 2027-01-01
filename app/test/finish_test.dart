import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/starter_plans.dart';
import 'package:gym_pal/data/storage.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/screens/finish.dart';
import 'package:gym_pal/screens/history.dart';
import 'package:gym_pal/ui/app_scope.dart';
import 'package:gym_pal/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(AppState st, Widget home) => AppScope(
  state: st,
  child: MaterialApp(
    theme: gpTheme(Brightness.light),
    home: Scaffold(body: home),
  ),
);

void main() {
  testWidgets('Save workout saves the active workout', (tester) async {
    final st = AppState(MemoryStorage());
    final p = st.addStarter(starters.first);
    final w = st.startWorkout(plan: p, routine: st.nextRoutine(p));
    st.logSet(w.exercises.first, LoggedSet(weight: 20, reps: 10));
    bool? saved;

    await tester.pumpWidget(
      _app(
        st,
        Builder(
          builder: (c) =>
              TextButton(onPressed: () async => saved = await showFinishSheet(c), child: const Text('open')),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.textContaining('not logged'), findsOneWidget);
    await tester.tap(find.text('SAVE WORKOUT'));
    await tester.pumpAndSettle();

    expect(saved, isTrue);
    expect(st.workouts, hasLength(1));
    expect(st.active, isNull);
  });

  testWidgets('a workout finished the next morning shows the time up to its last set', (tester) async {
    var now = DateTime(2026, 12, 18, 18);
    final appState = AppState(MemoryStorage(), clock: () => now);
    final plan = appState.addStarter(starters.first);
    final workout = appState.startWorkout(plan: plan, routine: appState.nextRoutine(plan));
    now = DateTime(2026, 12, 18, 18, 50);
    appState.logSet(workout.exercises.first, LoggedSet(weight: 20, reps: 10));
    now = DateTime(2026, 12, 19, 8);

    await tester.pumpWidget(
      _app(
        appState,
        Builder(
          builder: (context) => TextButton(onPressed: () => showFinishSheet(context), child: const Text('open')),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('50:00'), findsOneWidget);
  });

  testWidgets('Save to a routine with no plans creates My routine', (tester) async {
    final st = AppState(MemoryStorage());
    final w = st.startWorkout();
    st.addExercises([st.exercises.keys.first]);
    st.logSet(w.exercises.first, LoggedSet(weight: 20, reps: 10));

    await tester.pumpWidget(
      _app(
        st,
        Builder(
          builder: (c) => TextButton(onPressed: () => showFinishSheet(c), child: const Text('open')),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save to a routine'));
    await tester.pumpAndSettle();

    expect(st.active, isNull);
    expect(st.plans.single.name, 'My routine');
    expect(st.nextRoutine(st.plans.single).name, 'My routine workout 1');
    expect(st.workouts.single.planId, st.plans.single.id);
  });

  testWidgets('History lists workouts and deletes with undo', (tester) async {
    final st = AppState(MemoryStorage());
    final p = st.addStarter(starters.first);
    final w = st.startWorkout(plan: p, routine: st.nextRoutine(p));
    st.logSet(w.exercises.first, LoggedSet(weight: 20, reps: 10));
    st.finishActive();

    await tester.pumpWidget(_app(st, const HistoryScreen()));
    expect(find.text('THIS WEEK · 1 WORKOUT'), findsOneWidget);
    await tester.tap(find.text(w.routineNameSnapshot));
    await tester.pumpAndSettle();
    expect(find.text('20 kg × 10'), findsOneWidget);

    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete workout'));
    await tester.pumpAndSettle();
    expect(st.workouts, isEmpty);
    expect(find.text('No workouts yet'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(st.workouts, hasLength(1));
  });

  Future<void> openSheet(WidgetTester tester, AppState st) async {
    await tester.pumpWidget(
      _app(
        st,
        Builder(
          builder: (c) => TextButton(onPressed: () => showFinishSheet(c), child: const Text('open')),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('Update routine shows only when the exercises changed', (tester) async {
    final st = AppState(MemoryStorage());
    final p = st.addStarter(starters.first);
    final r = st.nextRoutine(p);
    final w = st.startWorkout(plan: p, routine: r);
    for (final e in w.exercises) {
      st.logSet(e, LoggedSet(weight: 20, reps: 10, seconds: 30));
    }
    await openSheet(tester, st);
    expect(find.text('Update routine'), findsNothing);
    Navigator.pop(tester.element(find.text('Save workout'.toUpperCase())));
    await tester.pumpAndSettle();

    st.deleteSet(w.exercises.last, w.exercises.last.logged.single); // only unlogged: routine unchanged
    await openSheet(tester, st);
    expect(find.text('Update routine'), findsNothing);
    Navigator.pop(tester.element(find.text('Save workout'.toUpperCase())));
    await tester.pumpAndSettle();

    st.skipExercise(w.exercises.last); // skipped → dropped
    await openSheet(tester, st);
    await tester.ensureVisible(find.text('Update routine'));
    await tester.tap(find.text('Update routine'));
    await tester.pumpAndSettle();
    expect(st.active, isNull);
    expect(r.exercises.map((e) => e.exerciseId), isNot(contains('plank')));
  });

  testWidgets('New plan asks a name and a When', (tester) async {
    final st = AppState(MemoryStorage());
    st.addStarter(starters.first);
    final w = st.startWorkout();
    st.addExercises([st.exercises.keys.first]);
    st.logSet(w.exercises.first, LoggedSet(weight: 20, reps: 10));
    await openSheet(tester, st);
    await tester.tap(find.text('Save to a routine'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New routine…'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Travel');
    await tester.ensureVisible(find.text('On set days'));
    await tester.tap(find.text('On set days'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SAVE'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(st.plans, hasLength(1)); // no day picked yet: Save routine stays off
    await tester.ensureVisible(find.text('Tue'));
    await tester.tap(find.text('Tue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SAVE'));
    await tester.pumpAndSettle();
    final p = st.plans.last;
    expect(p.name, 'Travel');
    expect(p.when, When.setDays);
    expect(p.days, 1 << 1);
  });

  testWidgets('A new best shows as a badge on its exercise', (tester) async {
    final st = AppState(MemoryStorage());
    final p = st.addStarter(starters.first);
    for (final weight in [20.0, 30.0]) {
      final w = st.startWorkout(plan: p, routine: st.routinesOf(p).first);
      st.logSet(w.exercises.first, LoggedSet(weight: weight, reps: 10));
      if (weight == 20) st.finishActive();
    }
    await tester.pumpWidget(
      _app(
        st,
        Builder(
          builder: (c) => TextButton(onPressed: () => showFinishSheet(c), child: const Text('open')),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final exerciseRow = find.ancestor(of: find.text('Back squat'), matching: find.byType(Row)).first;
    expect(find.descendant(of: exerciseRow, matching: find.text('PR')), findsOneWidget);
  });

  testWidgets('Deleting the last set in History deletes the workout', (tester) async {
    final st = AppState(MemoryStorage());
    final p = st.addStarter(starters.first);
    final w = st.startWorkout(plan: p, routine: st.nextRoutine(p));
    st.logSet(w.exercises.first, LoggedSet(weight: 20, reps: 10));
    st.finishActive();
    await tester.pumpWidget(_app(st, const HistoryScreen()));
    await tester.tap(find.text(w.routineNameSnapshot));
    await tester.pumpAndSettle();
    await tester.tap(find.text('20 kg × 10'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete set'));
    await tester.pumpAndSettle();
    expect(st.workouts, isEmpty);
    expect(find.text('Undo'), findsOneWidget);
  });
}
