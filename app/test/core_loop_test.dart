import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/starter_plans.dart';
import 'package:gym_pal/data/storage.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/main.dart';
import 'package:gym_pal/screens/history.dart';
import 'package:gym_pal/screens/train.dart';
import 'package:gym_pal/screens/workout.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('core loop: start, log, finish, save lands back on Train', (tester) async {
    final st = AppState(MemoryStorage());
    st.addStarter(starters.firstWhere((s) => s.name == 'Push / Pull / Legs'));
    await tester.pumpWidget(GymPalApp(state: st));
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Start Push day'));
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutScreen), findsOneWidget);
    await tester.tap(find.text('LOG SET 1 OF 3'));
    await tester.pump(const Duration(seconds: 2));

    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SAVE WORKOUT'));
    await tester.pumpAndSettle();

    expect(st.active, isNull);
    expect(find.byType(WorkoutScreen), findsNothing);
    expect(find.byType(TrainScreen), findsOneWidget);
    expect(find.textContaining('Push day done'), findsOneWidget);
  });

  testWidgets('core loop lays out at 200% text on a phone', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final st = AppState(MemoryStorage());
    st.addStarter(starters.firstWhere((s) => s.name == 'Push / Pull / Legs'));
    await tester.pumpWidget(GymPalApp(state: st));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.bySemanticsLabel('Start Push day'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Start Push day'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('LOG SET 1'));
    await tester.pump(const Duration(seconds: 2));
    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('SAVE WORKOUT'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SAVE WORKOUT'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.byType(HistoryScreen), findsOneWidget);
    await tester.tap(find.text('Push day').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
