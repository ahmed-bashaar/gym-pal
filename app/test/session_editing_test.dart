import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/storage.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/screens/session.dart';
import 'package:gym_pal/screens/set_steppers.dart';
import 'package:gym_pal/ui/app_scope.dart';
import 'package:gym_pal/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

import 'screen_tester.dart';

void main() {
  late AppState appState;
  setUp(() => appState = AppState(MemoryStorage()));

  Widget appWith(Widget home) => AppScope(
    state: appState,
    child: MaterialApp(theme: gpTheme(Brightness.light), home: home),
  );

  Workout finishWorkoutWith(Map<String, List<LoggedSet>> setsByExerciseId) {
    final workout = appState.startWorkout();
    appState.addExercises(setsByExerciseId.keys.toList());
    for (final workoutExercise in workout.exercises) {
      for (final loggedSet in setsByExerciseId[workoutExercise.exerciseId]!) {
        appState.logSet(workoutExercise, loggedSet);
      }
    }
    return appState.finishActive()!;
  }

  testWidgets('the distance of a past run can be corrected', (tester) async {
    setPhone(tester);
    final run = LoggedSet(seconds: 1200, distanceKm: 3);
    final workout = finishWorkoutWith({
      'treadmill': [run],
    });
    await tester.pumpWidget(appWith(SessionScreen(workout: workout)));
    await tester.tap(find.textContaining('3 km'));
    await tester.pump();

    await tester.tap(find.byTooltip('More distance'));
    await tester.pump();

    expect(run.distanceKm, greaterThan(3));
    await closeApp(tester);
  });

  test('Undo puts a deleted set back with its exercise, in place', () {
    final squat = LoggedSet(weight: 60, reps: 8);
    final bench = LoggedSet(weight: 40, reps: 8);
    final workout = finishWorkoutWith({
      'back-squat': [squat],
      'bench-press': [bench],
    });

    final undo = appState.deleteSet(workout.exercises.first, squat, inWorkout: workout);
    expect([for (final exercise in workout.exercises) exercise.exerciseId], ['bench-press']);
    undo();

    expect([for (final exercise in workout.exercises) exercise.exerciseId], ['back-squat', 'bench-press']);
    expect(workout.exercises.first.logged, [squat]);
  });

  test('Undo after the workout itself was deleted does nothing', () {
    final sets = [LoggedSet(weight: 60, reps: 8), LoggedSet(weight: 60, reps: 7)];
    final workout = finishWorkoutWith({'back-squat': sets});
    final undo = appState.deleteSet(workout.exercises.first, sets.last, inWorkout: workout);

    appState.deleteWorkout(workout);
    undo();

    expect(workout.exercises.first.logged, [sets.first]);
  });

  const smallValues = [('plank', 'Less hold time', 3), ('treadmill', 'Less time', 20)];
  for (final (exerciseId, button, seconds) in smallValues) {
    testWidgets('"$button" never makes a short time longer: $exerciseId', (tester) async {
      final loggedSet = LoggedSet(seconds: seconds);
      await tester.pumpWidget(
        appWith(
          Scaffold(
            body: SetSteppers(
              exercise: appState.exercise(exerciseId),
              values: loggedSet,
              units: 'kg',
              onChange: (change) => change(loggedSet),
            ),
          ),
        ),
      );

      await tester.tap(find.byTooltip(button));
      await tester.pump();

      expect(loggedSet.seconds, lessThanOrEqualTo(seconds));
    });
  }
}
