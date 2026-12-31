import 'models.dart';

/// One routine of a [Starter]. Copied when the plan is added.
typedef StarterRoutine = (String name, List<RoutineExercise> exercises);

/// A plan the user can add: a curated one or a plan builder draft. Routines are copied on add.
class Starter {
  final String name;

  /// Who it is for, as a short line: "3 days · New to lifting".
  final String who;
  final Kit kit;
  final When when;

  /// Workouts a week to aim for.
  final int? aim;
  final int everyN;
  final List<StarterRoutine> routines;

  /// Starters of the same family do the same job (e.g. the main gym program);
  /// adding a second one offers to remove the first.
  final String family;

  const Starter(
    this.name,
    this.who,
    this.kit,
    this.routines, {
    required this.family,
    this.when = When.inOrder,
    this.aim,
    this.everyN = 2,
  });
}

/// The curated plans.
final starters = <Starter>[
  Starter('Full Body', '3 days · New to lifting', Kit.gym, aim: 3, family: 'gym', [
    (
      'Full Body A',
      [
        RoutineExercise('back-squat', start: 20),
        RoutineExercise('bench-press', start: 20),
        RoutineExercise('barbell-row', start: 20),
        RoutineExercise('plank', sets: 3, start: 30),
      ],
    ),
    (
      'Full Body B',
      [
        RoutineExercise('deadlift', start: 40, sets: 2),
        RoutineExercise('overhead-press', start: 20),
        RoutineExercise('lat-pulldown', start: 25),
        RoutineExercise('db-lunge', start: 6),
      ],
    ),
  ]),
  Starter('Full Body 2 days', '2 days · New to lifting', Kit.gym, aim: 2, family: 'gym', [
    (
      'Full Body A',
      [
        RoutineExercise('back-squat', start: 20),
        RoutineExercise('bench-press', start: 20),
        RoutineExercise('seated-row', start: 25),
        RoutineExercise('plank', start: 30),
      ],
    ),
    (
      'Full Body B',
      [
        RoutineExercise('romanian-deadlift', start: 30),
        RoutineExercise('db-shoulder-press', start: 6),
        RoutineExercise('lat-pulldown', start: 25),
        RoutineExercise('dead-bug'),
      ],
    ),
  ]),
  Starter('Push / Pull / Legs', '3 days · Some experience', Kit.gym, aim: 3, family: 'gym', [
    (
      'Push day',
      [
        RoutineExercise('bench-press', start: 40),
        RoutineExercise('overhead-press', start: 25),
        RoutineExercise('incline-db-press', start: 12),
        RoutineExercise('lateral-raise', start: 5),
        RoutineExercise('triceps-pushdown', start: 15),
      ],
    ),
    (
      'Pull day',
      [
        RoutineExercise('barbell-row', start: 40),
        RoutineExercise('lat-pulldown', start: 35),
        RoutineExercise('seated-row', start: 30),
        RoutineExercise('face-pull', start: 15),
        RoutineExercise('db-curl', start: 8),
      ],
    ),
    (
      'Legs day',
      [
        RoutineExercise('back-squat', start: 40),
        RoutineExercise('romanian-deadlift', start: 40),
        RoutineExercise('leg-press', start: 60),
        RoutineExercise('leg-curl', start: 20),
      ],
    ),
  ]),
  Starter('Upper / Lower', '4 days · Some experience', Kit.gym, aim: 4, family: 'gym', [
    (
      'Upper',
      [
        RoutineExercise('bench-press', start: 40),
        RoutineExercise('barbell-row', start: 40),
        RoutineExercise('db-shoulder-press', start: 10),
        RoutineExercise('lat-pulldown', start: 35),
      ],
    ),
    (
      'Lower',
      [
        RoutineExercise('back-squat', start: 40),
        RoutineExercise('romanian-deadlift', start: 40),
        RoutineExercise('db-lunge', start: 8),
        RoutineExercise('plank', start: 30),
      ],
    ),
  ]),
  Starter('Dumbbell full body', '3 days · Home or hotel', Kit.dumbbells, aim: 3, family: 'dumbbells', [
    (
      'Dumbbell A',
      [
        RoutineExercise('goblet-squat', start: 10),
        RoutineExercise('incline-db-press', start: 8),
        RoutineExercise('db-row', start: 10),
        RoutineExercise('plank', start: 30),
      ],
    ),
    (
      'Dumbbell B',
      [
        RoutineExercise('db-lunge', start: 6),
        RoutineExercise('db-shoulder-press', start: 6),
        RoutineExercise('db-curl', start: 6),
        RoutineExercise('dead-bug'),
      ],
    ),
  ]),
  Starter('Bodyweight', '3 days · Anywhere', Kit.none, aim: 3, family: 'bodyweight', [
    (
      'Bodyweight A',
      [
        RoutineExercise('bw-squat'),
        RoutineExercise('push-up', repsMin: 5),
        RoutineExercise('glute-bridge'),
        RoutineExercise('plank', start: 30),
      ],
    ),
    (
      'Bodyweight B',
      [
        RoutineExercise('bw-squat'),
        RoutineExercise('pull-up', repsMin: 3, repsMax: 8),
        RoutineExercise('bird-dog'),
        RoutineExercise('side-plank', start: 20),
      ],
    ),
  ]),
  Starter('Core at home', 'Every other day', Kit.none, when: When.everyN, everyN: 2, family: 'core', [
    (
      'Core A',
      [
        RoutineExercise('plank', start: 30),
        RoutineExercise('dead-bug'),
        RoutineExercise('bird-dog'),
        RoutineExercise('hollow-hold', start: 20),
      ],
    ),
    (
      'Core B',
      [
        RoutineExercise('side-plank', start: 20),
        RoutineExercise('crunch'),
        RoutineExercise('glute-bridge'),
        RoutineExercise('plank', start: 30),
      ],
    ),
  ]),
];
