import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/starter_plans.dart';
import 'package:gym_pal/data/storage.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/screens/workout.dart';
import 'package:gym_pal/screens/workout_session.dart';
import 'package:gym_pal/ui/tap_guard.dart';
import 'package:material_ui/material_ui.dart';

import 'screen_tester.dart';

/// The second tap of a double tap must not press what the first one uncovered.
void main() {
  setUpAll(loadAppFonts);

  late AppState appState;
  setUp(() => appState = AppState(MemoryStorage()));

  Future<void> doubleTap(WidgetTester tester, Finder target, Duration gap) async {
    final position = tester.getCenter(target);
    await tester.tapAt(position);
    await tester.pump();
    await tester.pump(gap);
    await tester.tapAt(position);
    await tester.pumpAndSettle();
  }

  for (final fromLeft in [.2, .3, .75]) {
    testWidgets('Log set, held sideways and tapped at $fromLeft of the width, logs one set', (tester) async {
      setPhone(tester, size: const Size(844, 390));
      final workout = startWorkoutWith(appState, const [RoutineExercise('back-squat')]);
      await openApp(tester, appState);

      final position = Offset(844 * fromLeft, tester.getCenter(find.text('LOG SET 1 OF 3')).dy);
      await tester.tapAt(position);
      await tester.pump(const Duration(milliseconds: 120));
      final setsAfterOneTap = workout.loggedSets;
      final restAfterOneTap = sessionFor(workout).restEnd;
      await tester.tapAt(position);
      await tester.pump(const Duration(milliseconds: 120));

      expect(workout.loggedSets, setsAfterOneTap);
      expect(sessionFor(workout).restEnd, restAfterOneTap);
      await closeApp(tester);
    });
  }

  testWidgets('Skip rest does not press the Undo that takes its place', (tester) async {
    setPhone(tester, size: const Size(360, 640));
    final workout = startWorkoutWith(appState, const [RoutineExercise('back-squat')]);
    await openApp(tester, appState);
    await tester.tap(find.text('LOG SET 1 OF 3'));
    await tester.pumpAndSettle();
    expect(find.text('Undo'), findsOneWidget);

    await doubleTap(tester, find.byTooltip('Skip rest'), const Duration(milliseconds: 120));

    expect(sessionFor(workout).restEnd, isNull);
    expect(workout.loggedSets, 1);
    await closeApp(tester);
  });

  for (final milliseconds in [100, 200, 300]) {
    final gap = Duration(milliseconds: milliseconds);

    testWidgets('Save routine keeps the plan sheet as it is ($milliseconds ms)', (tester) async {
      setPhone(tester);
      final plan = appState.addStarter(starters.first);
      await openApp(tester, appState);
      await tester.tap(find.text('Full Body'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Every few days'));
      await tester.pump();
      await tester.tap(find.text('Edit routine'));
      await tester.pumpAndSettle();

      await doubleTap(tester, find.text('SAVE ROUTINE'), gap);

      expect(plan.when, When.inOrder);
      expect(find.text('Remove routine'), findsOneWidget);
      await closeApp(tester);
    });

    testWidgets('a plan line opens the plan sheet and leaves it open ($milliseconds ms)', (tester) async {
      setPhone(tester);
      appState.addStarter(starters.first);
      await openApp(tester, appState);

      await doubleTap(tester, find.text('Full Body'), gap);

      expect(find.text('Remove routine'), findsOneWidget);
      await closeApp(tester);
    });

    testWidgets('Resume keeps the rest running ($milliseconds ms)', (tester) async {
      setPhone(tester);
      final workout = startWorkoutWith(appState, const [RoutineExercise('back-squat')]);
      appState.logSet(workout.exercises.first, LoggedSet(weight: 20, reps: 8));
      await openApp(tester, appState);
      sessionFor(workout)
        ..restEnd = DateTime.now().add(const Duration(seconds: 90))
        ..restTotalSeconds = 120;
      await tester.tap(find.byTooltip('Minimize'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Exercises').last);
      await tester.pumpAndSettle();

      await doubleTap(tester, find.text('Resume'), gap);

      expect(find.byType(WorkoutScreen), findsOneWidget);
      expect(sessionFor(workout).restEnd, isNotNull);
      await closeApp(tester);
    });

    testWidgets('Start changes nothing in the workout it opens ($milliseconds ms)', (tester) async {
      setPhone(tester);
      appState.addStarter(starters.first);
      await openApp(tester, appState);

      await doubleTap(tester, find.text('Start').first, gap);

      expect(find.byType(WorkoutScreen), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
      expect(appState.active!.loggedSets, 0);
      await closeApp(tester);
    });
  }

  test('a tap after the clock was set back is not a double tap', () {
    final firstTapAt = DateTime(2026, 12, 18, 18);
    expect(isDoubleTap(firstTapAt: firstTapAt, now: firstTapAt.add(const Duration(milliseconds: 200))), isTrue);
    expect(isDoubleTap(firstTapAt: firstTapAt, now: firstTapAt.subtract(const Duration(hours: 1))), isFalse);
  });
}
