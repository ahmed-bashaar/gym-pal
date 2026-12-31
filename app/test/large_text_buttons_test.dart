import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/starter_plans.dart';
import 'package:gym_pal/data/storage.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/screens/workout_session.dart';
import 'package:gym_pal/ui/dialogs.dart';
import 'package:gym_pal/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

import 'screen_tester.dart';

/// True when [word], the whole label of a button, is on one line.
bool isOnOneLine(WidgetTester tester, String word, double textScale) =>
    tester.getSize(find.text(word)).height < GpText.label.fontSize! * GpText.label.height! * textScale * 1.5;

/// Side-by-side buttons go one above the other before their words break.
void main() {
  setUpAll(loadAppFonts);

  for (final (width, textScale) in [(320.0, 1.1), (320.0, 1.15), (320.0, 1.3), (360.0, 1.5), (320.0, 2.0)]) {
    testWidgets('dialog buttons keep their words whole at $width wide and $textScale x text', (tester) async {
      setPhone(tester, size: Size(width, 720), textScale: textScale);
      await tester.pumpWidget(
        MaterialApp(
          theme: gpTheme(Brightness.light),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showGpConfirm(context, title: 'Remove?', action: 'Remove', danger: true),
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(isOnOneLine(tester, 'Cancel', textScale), isTrue);
      expect(isOnOneLine(tester, 'Remove', textScale), isTrue);
    });
  }

  testWidgets('the buttons under the routines on Train stack at 200% text', (tester) async {
    setPhone(tester, size: const Size(320, 720), textScale: 2);
    await openApp(tester, AppState(MemoryStorage())..addStarter(starters.first));
    await tester.scrollUntilVisible(find.text('Add a routine'), 200, scrollable: find.byType(Scrollable).first);

    final oneTime = tester.getRect(find.text('One-time workout'));
    final add = tester.getRect(find.text('Add a routine'));
    expect(add.top, greaterThanOrEqualTo(oneTime.bottom));
    await closeApp(tester);
  });

  testWidgets('the resume bar makes way for the keyboard, so the search field stays in view', (tester) async {
    setPhone(tester, size: const Size(320, 568), textScale: 2);
    final appState = AppState(MemoryStorage());
    final plan = appState.addStarter(starters.first);
    final workout = appState.startWorkout(plan: plan, routine: appState.nextRoutine(plan));
    appState.logSet(workout.exercises.first, LoggedSet(weight: 20, reps: 8));
    sessionFor(workout).restEnd = DateTime.now().add(const Duration(minutes: 2));
    await openApp(tester, appState);
    await tester.tap(find.byTooltip('Minimize'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Exercises'));
    await tester.pumpAndSettle();

    tester.view.viewInsets = const FakeViewPadding(bottom: 290);
    await tester.pumpAndSettle();

    expect(find.byType(TextField).hitTestable(), findsOneWidget);
    await closeApp(tester);
  });
}
