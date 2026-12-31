import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/starter_plans.dart';
import 'package:gym_pal/data/storage.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/screens/workout.dart';
import 'package:gym_pal/ui/app_scope.dart';
import 'package:gym_pal/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Log set logs the prefilled set and advances the label', (tester) async {
    final st = AppState(MemoryStorage());
    final p = st.addStarter(starters.first);
    st.startWorkout(plan: p, routine: st.nextRoutine(p));

    await tester.pumpWidget(
      AppScope(
        state: st,
        child: MaterialApp(theme: gpTheme(Brightness.light), home: const WorkoutScreen()),
      ),
    );
    await tester.pump();

    expect(find.text('LOG SET 1 OF 3'), findsOneWidget);
    await tester.tap(find.text('LOG SET 1 OF 3'));
    await tester.pump();

    final first = st.active!.exercises.first;
    expect(first.logged, hasLength(1));
    expect(first.logged.first.weight, 20); // the starter's first-time weight
    expect(find.text('LOG SET 2 OF 3'), findsOneWidget);
    expect(find.text('Set 1 logged'), findsOneWidget);

    // Dispose the screen so its tickers stop.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });
}
