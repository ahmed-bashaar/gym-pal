import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/storage.dart';
import 'package:gym_pal/data/store.dart';

import 'screen_tester.dart';

/// A routine with heavy bench press sets, then lighter ones: each keeps its own weights.
void main() {
  late AppState appState;
  late DateTime now;

  Workout startNext() {
    now = now.add(const Duration(days: 2));
    final plan = appState.plans.single;
    return appState.startWorkout(plan: plan, routine: appState.nextRoutine(plan));
  }

  void logAll(WorkoutExercise workoutExercise, double weight, int reps) {
    for (var i = 0; i < 3; i++) {
      appState.logSet(workoutExercise, LoggedSet(weight: weight, reps: reps));
    }
  }

  List<double?> targets(Workout workout) => [
    for (final workoutExercise in workout.exercises) appState.activeTarget(workoutExercise).weight,
  ];

  setUp(() {
    now = DateTime(2026, 12, 1, 10);
    appState = AppState(MemoryStorage(), clock: () => now);
    final workout = startWorkoutWith(appState, const [
      RoutineExercise('bench-press', repsMin: 5, repsMax: 5),
      RoutineExercise('bench-press', repsMin: 12, repsMax: 12),
    ]);
    logAll(workout.exercises[0], 100, 5);
    logAll(workout.exercises[1], 60, 12);
    appState.finishActive();
  });

  test('after a workout without the light sets', () {
    logAll(startNext().exercises[0], 102.5, 5);
    appState.finishActive();

    expect(targets(startNext()), [105, 62.5]);
  });

  test('after a workout without the heavy sets, also from a backup', () {
    final workout = startNext();
    appState.skipExercise(workout.exercises[0]);
    logAll(workout.exercises[1], 62.5, 12);
    appState.finishActive();
    appState.restore(AppState.parseBackup(jsonEncode(jsonDecode(appState.backupJson()))));

    expect(targets(startNext()), [102.5, 65]);
  });

  test('when the heavy sets are swapped for today', () {
    final workout = startNext();
    appState.swapExercise(workout.exercises[0], 'leg-press');
    expect(appState.activeTarget(workout.exercises[1]).weight, 62.5);

    appState.logSet(workout.exercises[1], LoggedSet(weight: 62.5, reps: 12));
    final routine = appState.routines[workout.routineId]!;
    appState.updateRoutine(routine, workout);
    expect(routine.exercises.map((slot) => slot.repsMax), [12, 12]);
    expect(routine.exercises.map((slot) => slot.exerciseId), ['leg-press', 'bench-press']);
  });

  test('when the heavy sets are swapped for good', () {
    final workout = startNext();
    appState.swapExercise(workout.exercises[0], 'leg-press', always: true);
    expect(appState.activeTarget(workout.exercises[1]).weight, 62.5);

    logAll(workout.exercises[1], 62.5, 12);
    appState.finishActive();
    expect(targets(startNext())[1], 65);
  });
}
