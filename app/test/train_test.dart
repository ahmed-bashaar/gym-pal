import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/starter_plans.dart';
import 'package:gym_pal/data/storage.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/screens/train.dart';
import 'package:gym_pal/ui/app_scope.dart';
import 'package:gym_pal/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('empty state, then a Today card after adding a starter', (t) async {
    final st = AppState(MemoryStorage());
    await t.pumpWidget(
      AppScope(
        state: st,
        child: MaterialApp(
          theme: gpTheme(Brightness.light),
          home: const Scaffold(body: TrainScreen()),
        ),
      ),
    );
    expect(find.text('No routine yet'), findsOneWidget);
    expect(find.text('One-time workout'), findsOneWidget);

    st.addStarter(starters.first);
    await t.pump();
    expect(find.bySemanticsLabel('Start Full Body A'), findsOneWidget);
    expect(find.byTooltip('Pick another workout from Full Body'), findsOneWidget);
    await st.flush();
  });

  testWidgets('plan sheet edits When on Done; add a plan adds a starter', (t) async {
    final st = AppState(MemoryStorage());
    final plan = st.addStarter(starters.first);
    await t.pumpWidget(
      AppScope(
        state: st,
        child: MaterialApp(
          theme: gpTheme(Brightness.light),
          home: const Scaffold(body: TrainScreen()),
        ),
      ),
    );
    await t.tap(find.text('Full Body'));
    await t.pumpAndSettle();
    await t.tap(find.text('On set days'));
    await t.pump();
    expect(find.text('Pick your days'), findsOneWidget);
    await t.tap(find.text('Tue'));
    await t.pump();
    await t.tap(find.text('DONE'));
    await t.pumpAndSettle();
    expect(plan.days, 1 << 1);

    await t.tap(find.text('Add a routine'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Core at home'), 200);
    await t.tap(find.text('Core at home'));
    await t.pump();
    await t.ensureVisible(find.text('Add routine'));
    await t.pumpAndSettle();
    await t.tap(find.text('Add routine'));
    await t.pumpAndSettle();
    expect(st.plans.map((p) => p.name), contains('Core at home'));
    expect(find.text('Core at home added'), findsOneWidget);
    await st.flush();
  });

  testWidgets('after today\'s workout, another one from the routine can be started', (t) async {
    final st = AppState(MemoryStorage());
    final plan = st.addStarter(starters.first);
    final workout = st.startWorkout(plan: plan, routine: st.nextRoutine(plan));
    final exercise = workout.exercises.first;
    st.logSet(exercise, LoggedSet(weight: 60, reps: 8));
    st.finishActive();
    await t.pumpWidget(
      AppScope(
        state: st,
        child: MaterialApp(
          theme: gpTheme(Brightness.light),
          home: const Scaffold(body: TrainScreen()),
        ),
      ),
    );
    expect(find.textContaining('done ·'), findsOneWidget);
    expect(find.text('Start'), findsNothing);

    final another = st.nextRoutine(plan);
    await t.tap(find.byTooltip('Pick another workout from Full Body'));
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Start ${another.name}'));
    await t.pump();
    expect(st.active?.routineId, another.id);

    await t.pumpWidget(const SizedBox());
    await st.flush();
    await t.pump(const Duration(seconds: 7));
  });
}
