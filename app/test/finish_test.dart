import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/seed.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/main.dart';
import 'package:gym_pal/screens/finish.dart';
import 'package:gym_pal/screens/history.dart';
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
          builder: (c) => TextButton(onPressed: () async => saved = await showFinishSheet(c), child: const Text('open')),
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

  testWidgets('Save as routine with no plans creates My routines', (tester) async {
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
    await tester.tap(find.text('Save as routine'));
    await tester.pumpAndSettle();

    expect(st.active, isNull);
    expect(st.plans.single.name, 'My routines');
    expect(st.nextRoutine(st.plans.single).name, 'My routines routine 1');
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
}
