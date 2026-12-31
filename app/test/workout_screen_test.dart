import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/starter_plans.dart';
import 'package:gym_pal/data/storage.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/logic/units.dart';
import 'package:gym_pal/screens/workout.dart';
import 'package:gym_pal/screens/workout_session.dart';
import 'package:gym_pal/ui/app_scope.dart';
import 'package:gym_pal/ui/buttons.dart';
import 'package:gym_pal/ui/theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
// The fake below stands in for this, which the plugin itself depends on.
// ignore: depend_on_referenced_packages
import 'package:wakelock_plus_platform_interface/wakelock_plus_platform_interface.dart';

import 'screen_tester.dart';

class _RecordingWakelock extends WakelockPlusPlatformInterface {
  final states = <bool>[];

  @override
  bool get isMock => true;

  @override
  Future<void> toggle({required bool enable}) async => states.add(enable);

  @override
  Future<bool> get enabled async => states.lastOrNull ?? false;
}

void main() {
  setUpAll(loadAppFonts);

  late AppState appState;
  setUp(() => appState = AppState(MemoryStorage()));

  Future<void> openWorkout(WidgetTester tester) async {
    await tester.pumpWidget(
      AppScope(
        state: appState,
        child: MaterialApp(theme: gpTheme(Brightness.light), home: const WorkoutScreen()),
      ),
    );
    await tester.pump();
  }

  void startResting(Workout workout) => sessionFor(workout)
    ..restEnd = DateTime.now().add(const Duration(seconds: 60))
    ..restTotalSeconds = 60;

  testWidgets('opening another exercise shows it from its top', (tester) async {
    setPhone(tester, size: const Size(390, 600));
    startWorkoutWith(appState, [
      for (final id in ['back-squat', 'bench-press', 'barbell-row', 'overhead-press', 'deadlift', 'leg-press'])
        RoutineExercise(id),
    ]);
    await openWorkout(tester);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Leg press'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('More weight').hitTestable(), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('a swapped exercise does not get the old one’s weight back after the app was closed', (tester) async {
    setPhone(tester);
    final workout = startWorkoutWith(appState, const [RoutineExercise('back-squat', start: 100)]);
    await openWorkout(tester);
    await tester.tap(find.byTooltip('More weight'));
    await tester.pump();
    await tester.tap(find.byTooltip('Can’t do this? Swap'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use').last);
    await tester.pumpAndSettle();
    double? draftWeight() => sessionFor(workout).draftFor(appState, workout.exercises.single).weight;
    final weightBefore = draftWeight();
    await closeApp(tester);

    debugColdStartSession();
    await openWorkout(tester);
    await tester.pump(const Duration(seconds: 1));

    expect(weightBefore, isNot(100));
    expect(draftWeight(), weightBefore);
    await closeApp(tester);
  });

  testWidgets('starting a hold ends the rest', (tester) async {
    setPhone(tester);
    final workout = startWorkoutWith(appState, const [RoutineExercise('plank', start: 45)]);
    startResting(workout);
    await openWorkout(tester);

    await tester.tap(find.textContaining('START HOLD'));
    await tester.pump();

    expect(sessionFor(workout).restEnd, isNull);
    await closeApp(tester);
  });

  testWidgets('skipping the last open exercise ends the rest', (tester) async {
    setPhone(tester);
    final workout = startWorkoutWith(appState, const [RoutineExercise('back-squat')]);
    startResting(workout);
    await openWorkout(tester);

    await tester.tap(find.byTooltip('Can’t do this? Swap'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip today'));
    await tester.pumpAndSettle();

    expect(sessionFor(workout).restEnd, isNull);
    await closeApp(tester);
  });

  testWidgets('a 12 lb dumbbell comes back as 12 lb', (tester) async {
    appState.setUnits('lb');
    const curl = RoutineExercise('db-curl', repsMin: 8, repsMax: 12);
    final first = startWorkoutWith(appState, const [curl]);
    for (var set = 0; set < 3; set++) {
      appState.logSet(first.exercises.single, LoggedSet(weight: fromDisplay(12, 'lb'), reps: 9));
    }
    appState.finishActive();

    final plan = appState.plans.single;
    final next = appState.startWorkout(plan: plan, routine: appState.nextRoutine(plan));

    expect(toDisplay(nextDraft(appState, next.exercises.single).weight!, 'lb'), 12);
  });

  for (final leave in ['Swap', 'Finish', 'Discard']) {
    testWidgets('$leave ends a running hold, so nothing is logged behind it', (tester) async {
      setPhone(tester);
      final workout = startWorkoutWith(appState, const [RoutineExercise('plank', start: 45)]);
      sessionFor(workout).holdStart = DateTime.now();
      await openWorkout(tester);

      switch (leave) {
        case 'Swap':
          await tester.tap(find.byTooltip('Can’t do this? Swap'));
        case 'Finish':
          await tester.tap(find.text('Finish'));
        default:
          await tester.tap(find.byTooltip('More'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Discard workout'));
      }
      await tester.pumpAndSettle();

      expect(sessionFor(workout).holdStart, isNull);
      await closeApp(tester);
    });
  }

  testWidgets('changing units gives the next set a weight that loads in the new unit', (tester) async {
    setPhone(tester);
    appState.setUnits('lb');
    final workout = startWorkoutWith(appState, const [RoutineExercise('back-squat')]);
    await openWorkout(tester);
    expect(find.text('45 lb × 12'), findsWidgets);

    appState.setUnits('kg');
    await tester.pump();

    expect(find.text('20 kg × 12'), findsWidgets);
    expect(sessionFor(workout).draftFor(appState, workout.exercises.single).weight, 20);
    await closeApp(tester);
  });

  for (final tab in ['Train', 'Exercises']) {
    testWidgets('a rest that ends while $tab is open is noticed, with Train scrolled down too', (tester) async {
      setPhone(tester, size: const Size(360, 640));
      final workout = startWorkoutWith(appState, const [RoutineExercise('back-squat')]);
      starters.take(5).forEach(appState.addStarter);
      await openApp(tester, appState);
      await tester.tap(find.byTooltip('Minimize'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -2500));
      await tester.pumpAndSettle();
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
      tester.view.viewInsets = FakeViewPadding(bottom: tab == 'Exercises' ? 290 : 0);
      await tester.pumpAndSettle();

      sessionFor(workout).restEnd = DateTime.now();
      await tester.pump(const Duration(seconds: 2));

      expect(sessionFor(workout).restAlertHandled, isTrue);
      await closeApp(tester);
    });
  }

  for (final (size, textScale) in [
    (const Size(390, 844), 1.0),
    (const Size(390, 844), 1.6),
    (const Size(844, 390), 1.0),
  ]) {
    testWidgets('a screen reader keeps Finish apart from the title at $size and $textScale x text', (tester) async {
      setPhone(tester, size: size, textScale: textScale);
      startWorkoutWith(appState, const [RoutineExercise('back-squat')]);
      final semantics = tester.ensureSemantics();
      await openWorkout(tester);

      expect(tester.getSemantics(find.text('Finish')).label, 'Finish');
      semantics.dispose();
      await closeApp(tester);
    });
  }

  testWidgets('changing units leaves the hold time as it was set', (tester) async {
    setPhone(tester);
    final workout = startWorkoutWith(appState, const [RoutineExercise('plank', start: 45)]);
    await openWorkout(tester);
    await tester.tap(find.byTooltip('More hold time'));
    await tester.pump();

    appState.setUnits(appState.units == 'kg' ? 'lb' : 'kg');
    await tester.pump();

    expect(sessionFor(workout).draftFor(appState, workout.exercises.single).seconds, 50);
    await closeApp(tester);
  });

  testWidgets('Discard still asks when the phone is turned with the menu open', (tester) async {
    setPhone(tester);
    startWorkoutWith(appState, const [RoutineExercise('back-squat')]);
    await openWorkout(tester);
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();

    tester.view.physicalSize = const Size(844, 390);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard workout'));
    await tester.pumpAndSettle();

    expect(find.text('Discard this workout?'), findsOneWidget);
    await closeApp(tester);
  });

  for (final size in [const Size(360, 380), const Size(390, 420), const Size(400, 360)]) {
    testWidgets('in split screen at $size the rest can be skipped', (tester) async {
      setPhone(tester, size: size);
      final workout = startWorkoutWith(appState, const [RoutineExercise('back-squat')]);
      startResting(workout);
      await openWorkout(tester);

      expect(find.byTooltip('Skip rest').hitTestable(), findsOneWidget);
      await closeApp(tester);
    });
  }

  testWidgets('on the smallest phone at 200% text a rest leaves room for the exercise', (tester) async {
    setPhone(tester, size: const Size(320, 568), bottomInset: 24, textScale: 2);
    final workout = startWorkoutWith(appState, const [RoutineExercise('back-squat')]);
    startResting(workout);
    await openWorkout(tester);

    expect(tester.getSize(find.byType(ListView).first).height, greaterThan(100));
    await closeApp(tester);
  });

  for (final size in [const Size(800, 360), const Size(844, 390)]) {
    for (final textScale in [1.0, 1.6, 2.0]) {
      testWidgets('held sideways at $size and $textScale x text, a rest leaves room for the exercise', (tester) async {
        setPhone(tester, size: size, bottomInset: 24, textScale: textScale);
        final workout = startWorkoutWith(appState, const [RoutineExercise('back-squat')]);
        startResting(workout);
        await openWorkout(tester);

        final logSetButton = find.widgetWithText(GpButton, 'LOG SET 1 OF 3');
        expect(logSetButton.hitTestable(), findsOneWidget);
        expect(tester.getSize(logSetButton).height, lessThan(80));
        expect(tester.getSize(find.byType(ListView).first).height, greaterThan(100));
        await closeApp(tester);
      });
    }
  }

  testWidgets('the keypad keeps its title whole and its number on screen at 200% text', (tester) async {
    setPhone(tester, size: const Size(320, 720), textScale: 2);
    appState.setUnits('lb');
    startWorkoutWith(appState, [RoutineExercise('back-squat', start: fromDisplay(1102.5, 'lb'))]);
    await openWorkout(tester);

    await tester.ensureVisible(find.text('1102.5').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('1102.5').first);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final title = find.descendant(of: find.byType(BottomSheet), matching: find.text('Weight'));
    final unit = find.descendant(of: find.byType(BottomSheet), matching: find.text('lb'));
    expect(tester.getSize(title).height, lessThan(tester.getSize(unit).height * 1.5));
    await closeApp(tester);
  });

  testWidgets('a hold stopped after its end logs the target time', (tester) async {
    setPhone(tester);
    final workout = startWorkoutWith(appState, const [RoutineExercise('plank', start: 45)]);
    sessionFor(workout).holdStart = DateTime.now().subtract(const Duration(minutes: 10));
    await openWorkout(tester);

    final stopButton = find.textContaining('STOP HOLD');
    if (stopButton.evaluate().isNotEmpty) await tester.tap(stopButton);
    await tester.pump();

    expect(workout.exercises.single.logged.single.seconds, 45);
    await closeApp(tester);
  });

  testWidgets('the screen stays on when Resume is tapped while the workout is still closing', (tester) async {
    setPhone(tester);
    final wakelock = _RecordingWakelock();
    wakelockPlusPlatformInstance = wakelock;
    startWorkoutWith(appState, const [RoutineExercise('back-squat')]);
    await openApp(tester, appState);
    await tester.tap(find.byTooltip('Minimize'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.tap(find.text('Resume'), warnIfMissed: false);
    await tester.pumpAndSettle();
    if (find.byType(WorkoutScreen).evaluate().isEmpty) {
      await tester.tap(find.text('Resume'));
      await tester.pumpAndSettle();
    }

    expect(find.byType(WorkoutScreen), findsOneWidget);
    expect(wakelock.states.last, isTrue);
    await closeApp(tester);
  });

  testWidgets('a deleted set comes back with Undo', (tester) async {
    setPhone(tester);
    final workout = startWorkoutWith(appState, const [RoutineExercise('back-squat')]);
    final sets = [LoggedSet(weight: 60, reps: 8), LoggedSet(weight: 65, reps: 6)];
    for (final loggedSet in sets) {
      appState.logSet(workout.exercises.single, loggedSet);
    }
    await openWorkout(tester);
    await tester.tap(find.textContaining('60 kg × 8').first);
    await tester.pump();

    await tester.ensureVisible(find.text('Delete set'));
    await tester.tap(find.text('Delete set'));
    await tester.pump();
    expect(workout.exercises.single.logged, [sets.last]);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Undo'));
    await tester.pump();

    expect(workout.exercises.single.logged, sets);
    await closeApp(tester);
  });

  testWidgets('Save workout needs a logged set', (tester) async {
    setPhone(tester);
    startWorkoutWith(appState, const [RoutineExercise('back-squat')]);
    await openWorkout(tester);
    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();

    final saveButton = tester.widget<GpButton>(find.widgetWithText(GpButton, 'SAVE WORKOUT'));
    expect(saveButton.onPressed, isNull);
    await closeApp(tester);
  });
}
