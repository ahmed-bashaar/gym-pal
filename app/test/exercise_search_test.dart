import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/exercise_library.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/storage.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/logic/exercise_search.dart';
import 'package:gym_pal/screens/exercise_picker.dart';
import 'package:gym_pal/ui/app_scope.dart';
import 'package:gym_pal/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

import 'screen_tester.dart';

void main() {
  List<String> namesFor(String searchText, {Area? area}) => [
    for (final exercise in searchExercises(library, searchText, area: area)) exercise.name,
  ];

  test('finds an exercise however its name is typed', () {
    const typedNames = {
      'pull up': 'Pull-up',
      'pull ups': 'Pull-up',
      'pushup': 'Push-up',
      'curl dumbbell': 'Dumbbell curl',
      ' SQUATS ': 'Back squat',
      'crunches': 'Crunch',
      'bench presses': 'Bench press',
      'lunges': 'Reverse lunge',
    };
    for (final MapEntry(key: typed, value: name) in typedNames.entries) {
      expect(namesFor(typed), contains(name), reason: typed);
    }
    expect(namesFor('qwerty'), isEmpty);
  });

  test('looks in every area when the chosen one has no match', () {
    expect(namesFor('squat', area: Area.legs), isNot(contains('Bench press')));
    expect(namesFor('bench press', area: Area.legs), contains('Bench press'));
    expect(namesFor('', area: Area.legs), isNot(contains('Bench press')));
  });

  testWidgets('the picker keeps the search text when the field scrolls away', (tester) async {
    setPhone(tester);
    final appState = AppState(MemoryStorage());
    await tester.pumpWidget(
      AppScope(
        state: appState,
        child: MaterialApp(
          theme: gpTheme(Brightness.light),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(onPressed: () => showExercisePicker(context), child: const Text('Open')),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'press');
    await tester.pumpAndSettle();
    final list = find.descendant(of: find.byType(BottomSheet), matching: find.byType(Scrollable)).first;

    await tester.drag(list, const Offset(0, -1500));
    await tester.pumpAndSettle();
    await tester.drag(list, const Offset(0, 1500));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(TextField, 'press'), findsOneWidget);
    expect(find.text('Bench press'), findsOneWidget);
    expect(find.text('Back squat'), findsNothing);
  });
}
