import 'models.dart';

// shortcut: ~30 curated exercises instead of the planned ~70; add more as the library grows.
const library = <Exercise>[
  // Legs
  Exercise(id: 'back-squat', name: 'Back squat', type: SetType.weightReps, area: Area.legs, equipment: Equipment.barbell, restSec: 120, barKg: 20,
      cues: ['Bar on upper back, feet shoulder-width', 'Sit down between your heels', 'Drive up through the whole foot'], mistake: 'Knees caving in on the way up'),
  Exercise(id: 'deadlift', name: 'Deadlift', type: SetType.weightReps, area: Area.legs, equipment: Equipment.barbell, restSec: 120, barKg: 20,
      cues: ['Bar over mid-foot', 'Flat back, chest up', 'Push the floor away'], mistake: 'Rounding the lower back'),
  Exercise(id: 'romanian-deadlift', name: 'Romanian deadlift', type: SetType.weightReps, area: Area.legs, equipment: Equipment.barbell, restSec: 120, barKg: 20,
      cues: ['Soft knees', 'Push hips back', 'Bar slides down the thighs'], mistake: 'Squatting the weight down'),
  Exercise(id: 'leg-press', name: 'Leg press', type: SetType.weightReps, area: Area.legs, equipment: Equipment.machine, restSec: 120, increment: 5,
      cues: ['Feet mid-platform', 'Lower until knees reach 90°', 'Press without locking out'], mistake: 'Lifting the hips off the seat'),
  Exercise(id: 'goblet-squat', name: 'Goblet squat', type: SetType.weightReps, area: Area.legs, equipment: Equipment.dumbbell, restSec: 90, increment: 2,
      cues: ['Hold the dumbbell at your chest', 'Elbows inside the knees', 'Stand tall at the top'], mistake: 'Heels lifting'),
  Exercise(id: 'db-lunge', name: 'Dumbbell lunge', type: SetType.weightReps, area: Area.legs, equipment: Equipment.dumbbell, restSec: 90, increment: 1,
      cues: ['Long step forward', 'Back knee towards the floor', 'Push back through the front heel'], mistake: 'Front knee caving in'),
  Exercise(id: 'leg-curl', name: 'Leg curl', type: SetType.weightReps, area: Area.legs, equipment: Equipment.machine, restSec: 90, increment: 5,
      cues: ['Pad above the heels', 'Curl all the way', 'Lower slowly'], mistake: 'Hips lifting off the pad'),
  Exercise(id: 'bw-squat', name: 'Bodyweight squat', type: SetType.repsOnly, area: Area.legs, equipment: Equipment.bodyweight, restSec: 60,
      cues: ['Feet shoulder-width', 'Sit back and down', 'Arms forward for balance'], mistake: 'Heels lifting'),
  Exercise(id: 'glute-bridge', name: 'Glute bridge', type: SetType.repsOnly, area: Area.legs, equipment: Equipment.bodyweight, restSec: 60,
      cues: ['Feet flat, knees bent', 'Squeeze and lift the hips', 'Pause at the top'], mistake: 'Arching the lower back'),
  // Push
  Exercise(id: 'bench-press', name: 'Bench press', type: SetType.weightReps, area: Area.push, equipment: Equipment.barbell, restSec: 120, barKg: 20,
      cues: ['Eyes under the bar, feet planted', 'Lower to mid-chest', 'Press up and slightly back'], mistake: 'Bouncing the bar off the chest'),
  Exercise(id: 'overhead-press', name: 'Overhead press', type: SetType.weightReps, area: Area.push, equipment: Equipment.barbell, restSec: 120, barKg: 20,
      cues: ['Bar on the front of the shoulders', 'Squeeze glutes', 'Press straight up, head through'], mistake: 'Leaning far back'),
  Exercise(id: 'incline-db-press', name: 'Incline dumbbell press', type: SetType.weightReps, area: Area.push, equipment: Equipment.dumbbell, restSec: 90, increment: 2,
      cues: ['Bench at 30°', 'Lower to upper chest', 'Press up and together'], mistake: 'Flaring elbows to 90°'),
  Exercise(id: 'db-shoulder-press', name: 'Dumbbell shoulder press', type: SetType.weightReps, area: Area.push, equipment: Equipment.dumbbell, restSec: 90, increment: 2,
      cues: ['Dumbbells at shoulder height', 'Press up', 'Lower with control'], mistake: 'Arching the back'),
  Exercise(id: 'lateral-raise', name: 'Lateral raise', type: SetType.weightReps, area: Area.push, equipment: Equipment.dumbbell, restSec: 60, increment: 1,
      cues: ['Slight bend in the elbows', 'Raise to shoulder height', 'Lower slowly'], mistake: 'Swinging the weight up'),
  Exercise(id: 'triceps-pushdown', name: 'Triceps pushdown', type: SetType.weightReps, area: Area.push, equipment: Equipment.cable, restSec: 60, increment: 2.5,
      cues: ['Elbows at your sides', 'Push down to straight arms', 'Control the way up'], mistake: 'Elbows drifting forward'),
  Exercise(id: 'cable-fly', name: 'Cable fly', type: SetType.weightReps, area: Area.push, equipment: Equipment.cable, restSec: 60, increment: 2.5,
      cues: ['Pulleys at chest height', 'Hug a big tree', 'Squeeze at the middle'], mistake: 'Bending the elbows into a press'),
  Exercise(id: 'push-up', name: 'Push-up', type: SetType.repsOnly, area: Area.push, equipment: Equipment.bodyweight, restSec: 60,
      cues: ['Hands under shoulders', 'Body in one line', 'Chest to just above the floor'], mistake: 'Hips sagging'),
  // Pull
  Exercise(id: 'barbell-row', name: 'Barbell row', type: SetType.weightReps, area: Area.pull, equipment: Equipment.barbell, restSec: 120, barKg: 20,
      cues: ['Hinge to about 45°', 'Pull to the lower ribs', 'Lower with control'], mistake: 'Standing up as you pull'),
  Exercise(id: 'lat-pulldown', name: 'Lat pulldown', type: SetType.weightReps, area: Area.pull, equipment: Equipment.cable, restSec: 90, increment: 5,
      cues: ['Grip a bit wider than shoulders', 'Pull to the upper chest', 'Let the arms straighten fully'], mistake: 'Leaning far back'),
  Exercise(id: 'seated-row', name: 'Seated cable row', type: SetType.weightReps, area: Area.pull, equipment: Equipment.cable, restSec: 90, increment: 5,
      cues: ['Sit tall', 'Pull to the belly', 'Squeeze the shoulder blades'], mistake: 'Rocking the torso'),
  Exercise(id: 'db-row', name: 'Dumbbell row', type: SetType.weightReps, area: Area.pull, equipment: Equipment.dumbbell, restSec: 90, increment: 2,
      cues: ['Hand and knee on the bench', 'Pull to the hip', 'Lower to a full stretch'], mistake: 'Twisting the torso'),
  Exercise(id: 'face-pull', name: 'Face pull', type: SetType.weightReps, area: Area.pull, equipment: Equipment.cable, restSec: 60, increment: 2.5,
      cues: ['Rope at face height', 'Pull to your forehead', 'Elbows high'], mistake: 'Using the lower back'),
  Exercise(id: 'db-curl', name: 'Dumbbell curl', type: SetType.weightReps, area: Area.pull, equipment: Equipment.dumbbell, restSec: 60, increment: 1,
      cues: ['Elbows at your sides', 'Curl up, palms up', 'Lower slowly'], mistake: 'Swinging the body'),
  Exercise(id: 'pull-up', name: 'Pull-up', type: SetType.repsOnly, area: Area.pull, equipment: Equipment.bodyweight, restSec: 90,
      cues: ['Hang with straight arms', 'Pull chest towards the bar', 'Lower all the way'], mistake: 'Half reps'),
  // Core
  Exercise(id: 'plank', name: 'Plank', type: SetType.hold, area: Area.core, equipment: Equipment.bodyweight, restSec: 60, increment: 5,
      cues: ['Elbows under shoulders', 'Body in one line', 'Squeeze glutes and belly'], mistake: 'Hips sagging'),
  Exercise(id: 'side-plank', name: 'Side plank', type: SetType.hold, area: Area.core, equipment: Equipment.bodyweight, restSec: 60, increment: 5,
      cues: ['Elbow under shoulder', 'Hips high', 'Breathe'], mistake: 'Hips dropping'),
  Exercise(id: 'hollow-hold', name: 'Hollow hold', type: SetType.hold, area: Area.core, equipment: Equipment.bodyweight, restSec: 60, increment: 5,
      cues: ['Lower back pressed down', 'Arms and legs long', 'Hold just off the floor'], mistake: 'Lower back lifting'),
  Exercise(id: 'dead-bug', name: 'Dead bug', type: SetType.repsOnly, area: Area.core, equipment: Equipment.bodyweight, restSec: 60,
      cues: ['On your back, arms up', 'Lower opposite arm and leg', 'Keep the back flat'], mistake: 'Back arching'),
  Exercise(id: 'bird-dog', name: 'Bird dog', type: SetType.repsOnly, area: Area.core, equipment: Equipment.bodyweight, restSec: 60,
      cues: ['On hands and knees', 'Reach opposite arm and leg', 'Hips level'], mistake: 'Rotating the hips'),
  Exercise(id: 'crunch', name: 'Crunch', type: SetType.repsOnly, area: Area.core, equipment: Equipment.bodyweight, restSec: 60,
      cues: ['Knees bent', 'Curl the ribs to the hips', 'Lower slowly'], mistake: 'Pulling on the neck'),
  // Cardio
  Exercise(id: 'treadmill', name: 'Treadmill run', type: SetType.timeDistance, area: Area.cardio, equipment: Equipment.machine, restSec: 0),
  Exercise(id: 'rower', name: 'Rowing machine', type: SetType.timeDistance, area: Area.cardio, equipment: Equipment.machine, restSec: 0),
];

/// A curated plan the user can add. Routines are copied on add.
class Starter {
  final String name;
  final String who;
  final Kit kit;
  final When when;
  final int? aim;
  final int everyN;
  final List<(String, List<RoutineExercise>)> routines;

  /// Starters of the same family do the same job (e.g. the main gym program);
  /// adding a second one offers to remove the first.
  final String family;
  const Starter(this.name, this.who, this.kit, this.routines,
      {required this.family, this.when = When.inOrder, this.aim, this.everyN = 2});
}

const _hold = RoutineExercise.new;

final starters = <Starter>[
  Starter('Full Body', 'New to lifting, 3 days a week', Kit.gym, aim: 3, family: 'gym', [
    ('Full Body A', [RoutineExercise('back-squat', start: 20), RoutineExercise('bench-press', start: 20), RoutineExercise('barbell-row', start: 20), RoutineExercise('plank', sets: 3, start: 30)]),
    ('Full Body B', [RoutineExercise('deadlift', start: 40, sets: 2), RoutineExercise('overhead-press', start: 20), RoutineExercise('lat-pulldown', start: 25), RoutineExercise('db-lunge', start: 6)]),
  ]),
  Starter('Full Body 2 days', 'New to lifting, 2 days a week', Kit.gym, aim: 2, family: 'gym', [
    ('Full Body A', [RoutineExercise('back-squat', start: 20), RoutineExercise('bench-press', start: 20), RoutineExercise('seated-row', start: 25), RoutineExercise('plank', start: 30)]),
    ('Full Body B', [RoutineExercise('romanian-deadlift', start: 30), RoutineExercise('db-shoulder-press', start: 6), RoutineExercise('lat-pulldown', start: 25), RoutineExercise('dead-bug')]),
  ]),
  Starter('Push / Pull / Legs', '3 days, some experience', Kit.gym, aim: 3, family: 'gym', [
    ('Push day', [RoutineExercise('bench-press', start: 40), RoutineExercise('overhead-press', start: 25), RoutineExercise('incline-db-press', start: 12), RoutineExercise('lateral-raise', start: 5), RoutineExercise('triceps-pushdown', start: 15)]),
    ('Pull day', [RoutineExercise('barbell-row', start: 40), RoutineExercise('lat-pulldown', start: 35), RoutineExercise('seated-row', start: 30), RoutineExercise('face-pull', start: 15), RoutineExercise('db-curl', start: 8)]),
    ('Legs day', [RoutineExercise('back-squat', start: 40), RoutineExercise('romanian-deadlift', start: 40), RoutineExercise('leg-press', start: 60), RoutineExercise('leg-curl', start: 20)]),
  ]),
  Starter('Upper / Lower', '4 days, some experience', Kit.gym, aim: 4, family: 'gym', [
    ('Upper', [RoutineExercise('bench-press', start: 40), RoutineExercise('barbell-row', start: 40), RoutineExercise('db-shoulder-press', start: 10), RoutineExercise('lat-pulldown', start: 35)]),
    ('Lower', [RoutineExercise('back-squat', start: 40), RoutineExercise('romanian-deadlift', start: 40), RoutineExercise('db-lunge', start: 8), RoutineExercise('plank', start: 30)]),
  ]),
  Starter('Dumbbell full body', 'Home or hotel, dumbbells only', Kit.dumbbells, aim: 3, family: 'dumbbells', [
    ('Dumbbell A', [RoutineExercise('goblet-squat', start: 10), RoutineExercise('incline-db-press', start: 8), RoutineExercise('db-row', start: 10), RoutineExercise('plank', start: 30)]),
    ('Dumbbell B', [RoutineExercise('db-lunge', start: 6), RoutineExercise('db-shoulder-press', start: 6), RoutineExercise('db-curl', start: 6), RoutineExercise('dead-bug')]),
  ]),
  Starter('Bodyweight', 'No equipment, anywhere', Kit.none, aim: 3, family: 'bodyweight', [
    ('Bodyweight A', [RoutineExercise('bw-squat'), RoutineExercise('push-up', repsMin: 5), RoutineExercise('glute-bridge'), RoutineExercise('plank', start: 30)]),
    ('Bodyweight B', [RoutineExercise('bw-squat'), RoutineExercise('pull-up', repsMin: 3, repsMax: 8), RoutineExercise('bird-dog'), RoutineExercise('side-plank', start: 20)]),
  ]),
  Starter('Core at home', '10 min · no equipment', Kit.none, when: When.everyN, everyN: 2, family: 'core', [
    ('Core A', [_hold('plank', start: 30), RoutineExercise('dead-bug'), RoutineExercise('bird-dog'), _hold('hollow-hold', start: 20)]),
    ('Core B', [_hold('side-plank', start: 20), RoutineExercise('crunch'), RoutineExercise('glute-bridge'), _hold('plank', start: 30)]),
  ]),
];
