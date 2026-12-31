import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/starter_plans.dart';
import 'package:gym_pal/data/storage.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/main.dart';
import 'package:gym_pal/screens/exercise_picker.dart';
import 'package:gym_pal/screens/plan_sheet.dart';
import 'package:gym_pal/screens/routine_picker.dart';
import 'package:gym_pal/screens/session_set_editor.dart';
import 'package:gym_pal/screens/set_steppers.dart';
import 'package:gym_pal/screens/settings.dart';
import 'package:gym_pal/ui/app_scope.dart';
import 'package:gym_pal/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

import 'screen_tester.dart';

/// Reading fails until [isLocked] is cleared.
class _LockedStorage extends MemoryStorage {
  bool isLocked = true;

  _LockedStorage(super.data);

  @override
  Future<String?> read() async => isLocked ? throw StateError('locked') : data;
}

/// The biggest value each set type may hold.
LoggedSet _biggestSet(SetType type) => switch (type) {
  SetType.weightReps || SetType.repsOnly => LoggedSet(weight: 999, reps: 999),
  SetType.hold => LoggedSet(seconds: 3600),
  SetType.timeDistance => LoggedSet(seconds: 24 * 3600, distanceKm: 999),
};

const _exerciseIdByType = {
  SetType.weightReps: 'bench-press',
  SetType.repsOnly: 'push-up',
  SetType.hold: 'plank',
  SetType.timeDistance: 'outdoor-run',
};

void main() {
  late AppState appState;

  setUp(() => appState = AppState(MemoryStorage(), clock: () => DateTime(2026, 12, 7, 10)));

  Widget app(Widget body) => AppScope(
    state: appState,
    child: MaterialApp(
      theme: gpTheme(Brightness.light),
      home: Scaffold(body: SingleChildScrollView(child: body)),
    ),
  );

  Widget opener(void Function(BuildContext) open) => Builder(
    builder: (context) => TextButton(onPressed: () => open(context), child: const Text('open')),
  );

  testWidgets('a routine with one exercise says "1 exercise" in the plan sheet', (tester) async {
    final plan = appState.addStarter(starters.first);
    final routine = appState.nextRoutine(plan);
    routine.exercises = [routine.exercises.first];

    await tester.pumpWidget(app(opener((context) => openPlanSheet(context, plan))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.textContaining('1 exercise ·'), findsOneWidget);
    expect(find.textContaining('1 exercises'), findsNothing);
  });

  testWidgets('the exercise picker sorts names without looking at case', (tester) async {
    appState.addCustomExercise('aardvark press', SetType.weightReps, Area.push);
    await tester.pumpWidget(app(opener(showExercisePicker)));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('aardvark press'), findsOneWidget); // first in the list, so built without scrolling
  });

  group('no value goes past its limit', () {
    for (final type in SetType.values) {
      testWidgets('with + in the workout: ${type.name}', (tester) async {
        final values = _biggestSet(type);
        final before = jsonEncode(values.toJson());
        await tester.pumpWidget(
          app(
            SetSteppers(
              exercise: appState.exercise(_exerciseIdByType[type]!),
              values: values,
              units: 'kg',
              onChange: (change) => change(values),
            ),
          ),
        );
        for (final plus in find.byIcon(Icons.add).evaluate().toList()) {
          await tester.tap(find.byWidget(plus.widget));
        }
        expect(jsonEncode(values.toJson()), before);
      });

      testWidgets('with + in History: ${type.name}', (tester) async {
        final workout = appState.startWorkout();
        appState.addExercises([_exerciseIdByType[type]!]);
        final workoutExercise = workout.exercises.first;
        final loggedSet = _biggestSet(type);
        appState.logSet(workoutExercise, loggedSet);
        appState.finishActive();
        final before = jsonEncode(loggedSet.toJson());

        await tester.pumpWidget(
          app(
            SessionSetEditor(
              workout: workout,
              workoutExercise: workoutExercise,
              loggedSet: loggedSet,
              onClose: () {},
              onDeleteWorkout: () {},
            ),
          ),
        );
        for (final plus in find.byIcon(Icons.add).evaluate().toList()) {
          await tester.tap(find.byWidget(plus.widget));
        }
        expect(jsonEncode(loggedSet.toJson()), before);
      });
    }

    testWidgets('with a typed distance', (tester) async {
      final values = LoggedSet(seconds: 60, distanceKm: 5);
      await tester.pumpWidget(
        app(
          SetSteppers(
            exercise: appState.exercise('outdoor-run'),
            values: values,
            units: 'kg',
            onChange: (change) => change(values),
          ),
        ),
      );
      await tester.tap(find.text('5'));
      await tester.pumpAndSettle();
      for (var i = 0; i < 6; i++) {
        await tester.tap(find.text('9'));
      }
      await tester.tap(find.text('DONE'));
      await tester.pumpAndSettle();
      expect(values.distanceKm, 999);
    });
  });

  testWidgets('the History set editor spaces reps-only sets like the others', (tester) async {
    final moreWeight = find.byTooltip(RegExp(r'More (added )?weight'));
    double gapAboveButtons() => tester.getTopLeft(find.byType(Wrap).last).dy - tester.getBottomLeft(moreWeight).dy;

    final workout = appState.startWorkout();
    appState.addExercises(['bench-press', 'push-up']);
    final gaps = <double>[];
    for (final workoutExercise in workout.exercises) {
      final loggedSet = LoggedSet(weight: 20, reps: 5);
      appState.logSet(workoutExercise, loggedSet);
      await tester.pumpWidget(
        app(
          SessionSetEditor(
            workout: workout,
            workoutExercise: workoutExercise,
            loggedSet: loggedSet,
            onClose: () {},
            onDeleteWorkout: () {},
          ),
        ),
      );
      gaps.add(gapAboveButtons());
    }
    final repsStepperAndGap = tester.getSize(moreWeight).height + space2;
    expect(gaps.first - gaps.last, repsStepperAndGap);
  });

  test('settings changed while the file was unreadable stay, the others come from the file', () async {
    final saved = AppState(MemoryStorage())
      ..setTheme('light')
      ..setWorkoutPrefs(alert: 'sound');
    final storage = _LockedStorage(jsonEncode(saved.toJson()));
    final reopened = AppState(storage);
    await reopened.load();
    reopened.setTheme('dark');
    await reopened.flush();

    storage.isLocked = false;
    await reopened.retryRead();

    expect(reopened.theme, 'dark');
    expect(reopened.restAlert, 'sound');
  });

  test('an exercise setting changed while the file was unreadable leaves its other settings alone', () async {
    final saved = AppState(MemoryStorage())..setOverride('bench-press', barKg: 15);
    final storage = _LockedStorage(jsonEncode(saved.toJson()));
    final reopened = AppState(storage);
    await reopened.load();
    reopened.setOverride('bench-press', restSec: 180);

    storage.isLocked = false;
    await reopened.retryRead();

    expect(reopened.exercise('bench-press').barKg, 15);
    expect(reopened.exercise('bench-press').restSec, 180);
  });

  testWidgets('no backup is made while the saved data can’t be read', (tester) async {
    setPhone(tester);
    final storage = _LockedStorage('{}');
    final appState = AppState(storage);
    await appState.load();
    await tester.pumpWidget(
      AppScope(
        state: appState,
        child: MaterialApp(theme: gpTheme(Brightness.light), home: const SettingsScreen()),
      ),
    );

    await tester.scrollUntilVisible(find.text('Back up to file'), 200);
    await tester.tap(find.text('Back up to file'));
    await tester.pumpAndSettle();

    expect(find.text('Can’t read your saved data, so no backup was made.'), findsOneWidget);
    expect(appState.lastBackupOn, isNull);
    await closeApp(tester);
  });

  test('a routine done in another year says so in the picker', () {
    var now = DateTime(2025, 12, 3, 10);
    final appState = AppState(MemoryStorage(), clock: () => now);
    final workout = startWorkoutWith(appState, const [RoutineExercise('back-squat')]);
    appState
      ..logSet(workout.exercises.single, LoggedSet(weight: 60, reps: 5))
      ..finishActive();
    now = DateTime(2026, 12, 31, 10);

    expect(lastLabel(appState, appState.routines.values.single), 'last 3 Dec 2025');
  });

  testWidgets('Train and History give a workout the same minutes', (tester) async {
    setPhone(tester);
    var now = DateTime(2026, 12, 3, 10);
    final appState = AppState(MemoryStorage(), clock: () => now);
    final workout = startWorkoutWith(appState, const [RoutineExercise('back-squat')]);
    appState.logSet(workout.exercises.single, LoggedSet(weight: 60, reps: 5));
    now = now.add(const Duration(minutes: 42, seconds: 40));
    appState.finishActive();

    await openApp(tester, appState);
    expect(find.textContaining('43 min'), findsOneWidget);
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.textContaining('43 min'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('a day change in the first minute after opening refreshes "today"', (tester) async {
    var now = DateTime(2026, 12, 7, 10);
    final openedState = AppState(MemoryStorage(), clock: () => now);
    await tester.pumpWidget(GymPalApp(state: openedState));
    var refreshCount = 0;
    openedState.addListener(() => refreshCount++);

    now = DateTime(2026, 12, 8, 10);
    await tester.pump(const Duration(minutes: 1));

    expect(refreshCount, 1);
  });
}
