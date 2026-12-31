import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/starter_plans.dart';
import 'package:gym_pal/data/storage.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/main.dart';
import 'package:gym_pal/screens/shell.dart';
import 'package:gym_pal/screens/train.dart';
import 'package:gym_pal/ui/app_scope.dart';
import 'package:gym_pal/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<int> weekStartFor(WidgetTester t, Locale l) async {
    t.platformDispatcher.localesTestValue = [l];
    addTearDown(t.platformDispatcher.clearAllTestValues);
    final st = AppState(MemoryStorage());
    st.addStarter(starters.first);
    await t.pumpWidget(GymPalApp(state: st));
    await t.pump();
    await st.flush();
    return st.weekFirstDay;
  }

  testWidgets('TRAIN-1: en_GB week starts Monday', (t) async {
    expect(await weekStartFor(t, const Locale('en', 'GB')), 0);
  });

  testWidgets('TRAIN-1: en_US week starts Sunday', (t) async {
    expect(await weekStartFor(t, const Locale('en', 'US')), 6);
  });

  Future<Plan> openSheet(WidgetTester t, AppState st) async {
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
    return plan;
  }

  testWidgets('TRAIN-2: dismissing "Keep this change?" keeps the sheet and the edit', (t) async {
    final st = AppState(MemoryStorage());
    final plan = await openSheet(t, st);
    final before = plan.when;
    await t.tap(find.text('Every few days'));
    await t.pump();
    await t.tap(find.byTooltip('Close'));
    await t.pumpAndSettle();
    expect(find.text('Keep this change?'), findsOneWidget);
    await t.tapAt(const Offset(5, 5)); // scrim
    await t.pumpAndSettle();
    expect(find.text('Keep this change?'), findsNothing);
    expect(find.text('Every few days'), findsOneWidget, reason: 'sheet still open');
    expect(find.byTooltip('More days between workouts'), findsOneWidget, reason: 'unsaved edit kept');
    expect(plan.when, before);
    // Discard still closes.
    await t.tap(find.byTooltip('Close'));
    await t.pumpAndSettle();
    await t.tap(find.text('Discard'));
    await t.pumpAndSettle();
    expect(find.text('Every few days'), findsNothing);
    expect(plan.when, before);
    await st.flush();
  });

  testWidgets('TRAIN-4: Keep with set days and no day picked stays on the sheet', (t) async {
    final st = AppState(MemoryStorage());
    final plan = await openSheet(t, st);
    final before = plan.when;
    await t.tap(find.text('On set days'));
    await t.pump();
    await t.tap(find.byTooltip('Close'));
    await t.pumpAndSettle();
    await t.tap(find.text('Keep'));
    await t.pumpAndSettle();
    expect(find.text('Pick your days'), findsOneWidget);
    expect(plan.when, before);
    await st.flush();
  });

  testWidgets('TRAIN-5: switching to In order saves the aim the stepper shows', (t) async {
    final st = AppState(MemoryStorage());
    final plan = st.addStarter(starters.first);
    st.setWhen(plan, When.everyN, everyN: 2);
    plan.weeklyAim = null;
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
    await t.tap(find.text('In order'));
    await t.pump();
    expect(find.text('3'), findsOneWidget);
    await t.tap(find.text('DONE'));
    await t.pumpAndSettle();
    expect(plan.when, When.inOrder);
    expect(plan.weeklyAim, 3);
    await st.flush();
  });

  testWidgets('TRAIN-6: Enter on an empty plan name does nothing', (t) async {
    final st = AppState(MemoryStorage());
    final plan = await openSheet(t, st);
    await t.tap(find.byTooltip('Rename routine'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(find.textContaining('You already have a routine called'), findsNothing);
    expect(find.text('Rename routine'), findsOneWidget, reason: 'dialog stays open');
    expect(plan.name, 'Full Body');
    await st.flush();
  });

  testWidgets('TRAIN-3: system Back on History goes to Train, then leaves', (t) async {
    final st = AppState(MemoryStorage());
    st.addStarter(starters.first);
    await t.pumpWidget(
      AppScope(
        state: st,
        child: MaterialApp(theme: gpTheme(Brightness.light), home: const Shell()),
      ),
    );
    await t.pump();
    await t.tap(find.text('History'));
    await t.pumpAndSettle();
    expect(await t.binding.handlePopRoute(), isTrue);
    await t.pumpAndSettle();
    expect(t.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 0);
    expect(await t.binding.handlePopRoute(), isFalse, reason: 'Back on Train leaves the app');
    await st.flush();
  });

  testWidgets('TRAIN-7: a day change while open refreshes Today within a minute', (t) async {
    var now = DateTime(2026, 3, 10, 15);
    final st = AppState(MemoryStorage(), clock: () => now);
    st.addStarter(starters.first);
    await t.pumpWidget(GymPalApp(state: st));
    await t.pump();
    var ticks = 0;
    st.addListener(() => ticks++);
    await t.pump(const Duration(minutes: 1));
    expect(ticks, 0, reason: 'same day: no refresh');
    now = DateTime(2026, 3, 11, 9); // zone or clock jumped past midnight
    await t.pump(const Duration(minutes: 1));
    expect(ticks, 1);
    await st.flush();
  });
}
