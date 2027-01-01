import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/builder_exercises.dart';
import 'package:gym_pal/data/exercise_library.dart';
import 'package:gym_pal/data/exercise_setup.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/storage.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/logic/builder_answers.dart';

/// Files on people's phones hold these names. Add new ones; a changed or removed one loses saved workouts.
const _savedExerciseIds = {
  'ab-wheel',
  'arnold-press',
  'back-squat',
  'barbell-curl',
  'barbell-lunge',
  'barbell-row',
  'bench-dip',
  'bench-press',
  'bird-dog',
  'box-jump',
  'bulgarian-split-squat',
  'burpee',
  'bw-calf-raise',
  'bw-squat',
  'cable-crunch',
  'cable-curl',
  'cable-fly',
  'cable-lateral-raise',
  'calf-raise',
  'chin-up',
  'close-grip-bench',
  'crunch',
  'db-bench-press',
  'db-curl',
  'db-fly',
  'db-lunge',
  'db-pullover',
  'db-rdl',
  'db-row',
  'db-shoulder-press',
  'db-shrug',
  'db-skull-crusher',
  'dead-bug',
  'deadlift',
  'dip',
  'elliptical',
  'exercise-bike',
  'ez-bar-curl',
  'face-pull',
  'farmers-carry',
  'front-squat',
  'glute-bridge',
  'goblet-squat',
  'good-morning',
  'hack-squat',
  'hammer-curl',
  'hanging-knee-raise',
  'hip-abduction',
  'hip-adduction',
  'hip-thrust',
  'hollow-hold',
  'incline-bench',
  'incline-db-press',
  'incline-db-row',
  'inverted-row',
  'jump-rope',
  'kb-goblet-squat',
  'kb-swing',
  'lat-pulldown',
  'lateral-raise',
  'leg-curl',
  'leg-extension',
  'leg-press',
  'leg-raise',
  'machine-chest-press',
  'machine-row',
  'mountain-climber',
  'outdoor-run',
  'overhead-press',
  'overhead-triceps-ext',
  'pallof-press',
  'pec-deck',
  'pike-push-up',
  'plank',
  'preacher-curl',
  'pull-up',
  'push-up',
  'rear-delt-fly',
  'reverse-lunge',
  'romanian-deadlift',
  'rower',
  'russian-twist',
  'seated-calf-raise',
  'seated-row',
  'side-plank',
  'smith-squat',
  'stair-climber',
  'step-up',
  'sumo-deadlift',
  't-bar-row',
  'treadmill',
  'triceps-pushdown',
  'upright-row',
  'wall-sit',
};

/// One file per released version, written by that version with the same workouts in it. Never edit them.
const _versions = ['0.1.0', '1.0.0-rc.1'];

String _savedFile(String version) => File('test/saved_files/$version.json').readAsStringSync();

Future<AppState> _load(String version) async {
  final appState = AppState(MemoryStorage(_savedFile(version)), clock: () => DateTime.utc(2026, 12, 18, 10, 5));
  await appState.load();
  return appState;
}

List<String> _names(List<Enum> values) => [for (final value in values) value.name];

void main() {
  for (final version in _versions) {
    test('a file saved by $version loads in full', () async {
      final appState = await _load(version);
      expect(appState.savesBlocked, isFalse);

      final plan = appState.plans.first;
      expect([for (final plan in appState.plans) plan.name], ['Full Body', 'Core at home']);
      expect((plan.when, plan.days, plan.reminderOn, plan.reminderMinutes), (When.setDays, 21, true, 18 * 60 + 30));
      expect(appState.nextRoutine(plan).name, 'Full Body B');

      final [fromPlan, oneTime, ...] = appState.workouts;
      final squats = fromPlan.exercises.first;
      expect((fromPlan.routineNameSnapshot, fromPlan.localDate), ('Full Body A', '2026-12-14'));
      expect([for (final set in squats.logged) (set.weight, set.reps)], [(60, 8), (62.5, 8)]);
      expect(fromPlan.exercises.last.logged.single.seconds, 45);

      final [run, pullUp, sled] = oneTime.exercises;
      expect(oneTime.routineNameSnapshot, 'One-time workout');
      expect((run.logged.single.seconds, run.logged.single.distanceKm), (1500, 5));
      expect((pullUp.logged.single.reps, pullUp.logged.single.weight), (8, 5));
      expect(appState.exercise(sled.exerciseId).name, 'Sled push');

      expect(appState.active?.exercises.first.logged.single.weight, 80);
      expect(
        (appState.theme, appState.units, appState.restAlert, appState.keepScreenOn),
        ('dark', 'lb', 'sound', false),
      );
      expect(appState.exercise('back-squat').restSec, 150);
      expect(appState.defaultRest, {'big': 180});
      expect(appState.builderAnswers.goal, Goal.strength);
      expect(appState.lastBackupOn, '2026-12-18');
    });
  }

  test('what is saved only now and then loads too', () async {
    final appState = await _load('1.0.0-rc.1');
    final repeated = appState.workouts.last;
    expect(repeated.repeat, isTrue);
    expect([for (final exercise in repeated.exercises) exercise.occurrence], [0, 1]);
    expect(appState.overrides['back-squat']?.keys, containsAll(['barKg_kg', 'barKg_lb', 'inc_lb', 'restSec']));
  });

  test('loading and saving again changes nothing', () async {
    final savedJson = jsonDecode(_savedFile(_versions.last)) as Map..remove('exportedAt');
    final appState = await _load(_versions.last);
    expect(jsonDecode(jsonEncode(appState.toJson())), savedJson);
  });

  test('every exercise id ever saved is still in the library', () {
    expect({for (final exercise in library) exercise.id}, _savedExerciseIds);
  });

  test('the names of saved choices stay as they are', () {
    expect(_names(SetType.values), ['weightReps', 'repsOnly', 'hold', 'timeDistance']);
    expect(_names(Kit.values), ['gym', 'dumbbells', 'none']);
    expect(_names(When.values), ['inOrder', 'setDays', 'everyN']);
    expect(_names(Area.values), ['legs', 'push', 'pull', 'core', 'cardio']);
    expect(_names(Equipment.values), ['barbell', 'dumbbell', 'kettlebell', 'cable', 'machine', 'bodyweight']);
    expect(_names(Goal.values), ['strength', 'muscle', 'fitness']);
    expect(_names(Experience.values), ['newbie', 'experienced']);
    expect(restBaseline.keys, ['big', 'small', 'bodyweight']);
    expect(_names(Gear.values), [
      'barbell',
      'rack',
      'bench',
      'dumbbells',
      'kettlebells',
      'cable',
      'machines',
      'pullupBar',
    ]);
  });
}
