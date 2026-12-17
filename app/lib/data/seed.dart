import 'models.dart';

/// The curated library (~70). Ids are stored in workouts: never rename one.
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
  Exercise(id: 'treadmill', name: 'Treadmill run', type: SetType.timeDistance, area: Area.cardio, equipment: Equipment.machine, restSec: 0,
      cues: ['Start at a walk', 'Stand tall, look ahead', 'Short quick steps'], mistake: 'Holding the handrails'),
  Exercise(id: 'rower', name: 'Rowing machine', type: SetType.timeDistance, area: Area.cardio, equipment: Equipment.machine, restSec: 0,
      cues: ['Legs, then body, then arms', 'Arms, body, legs on the way back', 'Strap the feet in'], mistake: 'Pulling with the arms first'),
  // More legs (new entries go after the originals: tests pick the first of a type)
  Exercise(id: 'front-squat', name: 'Front squat', type: SetType.weightReps, area: Area.legs, equipment: Equipment.barbell, restSec: 120, barKg: 20,
      cues: ['Bar on the front of the shoulders, elbows high', 'Sit straight down', 'Keep the chest tall'], mistake: 'Elbows dropping'),
  Exercise(id: 'hip-thrust', name: 'Hip thrust', type: SetType.weightReps, area: Area.legs, equipment: Equipment.barbell, restSec: 90, barKg: 20,
      cues: ['Upper back on a bench, bar over the hips', 'Drive the hips up', 'Squeeze at the top, chin tucked'], mistake: 'Arching the lower back at the top'),
  Exercise(id: 'leg-extension', name: 'Leg extension', type: SetType.weightReps, area: Area.legs, equipment: Equipment.machine, restSec: 60, increment: 5,
      cues: ['Pad on the lower shins', 'Straighten the legs', 'Lower slowly'], mistake: 'Kicking the weight up'),
  Exercise(id: 'calf-raise', name: 'Standing calf raise', type: SetType.weightReps, area: Area.legs, equipment: Equipment.machine, restSec: 60, increment: 5,
      cues: ['Balls of the feet on the edge', 'Rise as high as you can', 'Lower to a full stretch'], mistake: 'Bouncing at the bottom'),
  Exercise(id: 'bulgarian-split-squat', name: 'Bulgarian split squat', type: SetType.weightReps, area: Area.legs, equipment: Equipment.dumbbell, restSec: 90, increment: 1,
      cues: ['Back foot on a bench', 'Drop the back knee straight down', 'Push up through the front heel'], mistake: 'Front knee caving in'),
  Exercise(id: 'step-up', name: 'Dumbbell step-up', type: SetType.weightReps, area: Area.legs, equipment: Equipment.dumbbell, restSec: 90, increment: 1,
      cues: ['Whole foot on the box', 'Stand up through the top leg', 'Step down with control'], mistake: 'Pushing off the back foot'),
  Exercise(id: 'db-rdl', name: 'Dumbbell Romanian deadlift', type: SetType.weightReps, area: Area.legs, equipment: Equipment.dumbbell, restSec: 90, increment: 2,
      cues: ['Soft knees', 'Push hips back', 'Dumbbells slide down the thighs'], mistake: 'Rounding the back'),
  Exercise(id: 'reverse-lunge', name: 'Reverse lunge', type: SetType.repsOnly, area: Area.legs, equipment: Equipment.bodyweight, restSec: 60,
      cues: ['Step back long', 'Back knee towards the floor', 'Drive up through the front heel'], mistake: 'Leaning far forward'),
  Exercise(id: 'wall-sit', name: 'Wall sit', type: SetType.hold, area: Area.legs, equipment: Equipment.bodyweight, restSec: 60, increment: 5,
      cues: ['Back flat on the wall', 'Thighs level with the floor', 'Knees over the ankles'], mistake: 'Hands pushing on the thighs'),
  Exercise(id: 'bw-calf-raise', name: 'Bodyweight calf raise', type: SetType.repsOnly, area: Area.legs, equipment: Equipment.bodyweight, restSec: 60,
      cues: ['Stand on a step edge', 'Rise as high as you can', 'Lower slowly'], mistake: 'Rushing the reps'),
  // More push
  Exercise(id: 'incline-bench', name: 'Incline bench press', type: SetType.weightReps, area: Area.push, equipment: Equipment.barbell, restSec: 120, barKg: 20,
      cues: ['Bench at 30°', 'Lower to the upper chest', 'Press up over the shoulders'], mistake: 'Bouncing the bar'),
  Exercise(id: 'close-grip-bench', name: 'Close-grip bench press', type: SetType.weightReps, area: Area.push, equipment: Equipment.barbell, restSec: 120, barKg: 20,
      cues: ['Hands shoulder-width', 'Elbows close to the body', 'Lower to the lower chest'], mistake: 'Grip so narrow the wrists bend'),
  Exercise(id: 'db-bench-press', name: 'Dumbbell bench press', type: SetType.weightReps, area: Area.push, equipment: Equipment.dumbbell, restSec: 90, increment: 2,
      cues: ['Dumbbells over the chest', 'Lower to chest level', 'Press up and together'], mistake: 'Flaring elbows to 90°'),
  Exercise(id: 'machine-chest-press', name: 'Machine chest press', type: SetType.weightReps, area: Area.push, equipment: Equipment.machine, restSec: 90, increment: 5,
      cues: ['Handles at mid-chest', 'Press without locking out', 'Return slowly'], mistake: 'Shoulders rolling forward'),
  Exercise(id: 'cable-lateral-raise', name: 'Cable lateral raise', type: SetType.weightReps, area: Area.push, equipment: Equipment.cable, restSec: 60, increment: 2.5,
      cues: ['Pulley low, handle in the far hand', 'Raise to shoulder height', 'Lower slowly'], mistake: 'Shrugging the shoulder up'),
  Exercise(id: 'overhead-triceps-ext', name: 'Overhead triceps extension', type: SetType.weightReps, area: Area.push, equipment: Equipment.dumbbell, restSec: 60, increment: 1,
      cues: ['One dumbbell in both hands overhead', 'Lower behind the head', 'Elbows point up'], mistake: 'Elbows flaring wide'),
  Exercise(id: 'db-skull-crusher', name: 'Dumbbell skull crusher', type: SetType.weightReps, area: Area.push, equipment: Equipment.dumbbell, restSec: 60, increment: 1,
      cues: ['Lie back, arms straight up', 'Bend only at the elbows', 'Lower beside the head'], mistake: 'Upper arms swinging'),
  Exercise(id: 'db-fly', name: 'Dumbbell fly', type: SetType.weightReps, area: Area.push, equipment: Equipment.dumbbell, restSec: 60, increment: 1,
      cues: ['Slight bend in the elbows', 'Open wide to a stretch', 'Hug back to the middle'], mistake: 'Turning it into a press'),
  // More pull
  Exercise(id: 'chin-up', name: 'Chin-up', type: SetType.repsOnly, area: Area.pull, equipment: Equipment.bodyweight, restSec: 90,
      cues: ['Palms facing you', 'Pull chin over the bar', 'Lower all the way'], mistake: 'Kicking the legs'),
  Exercise(id: 'inverted-row', name: 'Inverted row', type: SetType.repsOnly, area: Area.pull, equipment: Equipment.bodyweight, restSec: 90,
      cues: ['Under a bar or table edge', 'Body in one line', 'Pull chest to the bar'], mistake: 'Hips sagging'),
  Exercise(id: 'incline-db-row', name: 'Chest-supported dumbbell row', type: SetType.weightReps, area: Area.pull, equipment: Equipment.dumbbell, restSec: 90, increment: 2,
      cues: ['Chest on an incline bench', 'Pull to the hips', 'Squeeze the shoulder blades'], mistake: 'Lifting the chest off the bench'),
  Exercise(id: 'machine-row', name: 'Machine row', type: SetType.weightReps, area: Area.pull, equipment: Equipment.machine, restSec: 90, increment: 5,
      cues: ['Chest on the pad', 'Pull the elbows back', 'Return slowly'], mistake: 'Jerking the weight'),
  Exercise(id: 'barbell-curl', name: 'Barbell curl', type: SetType.weightReps, area: Area.pull, equipment: Equipment.barbell, restSec: 60, barKg: 20,
      cues: ['Elbows at your sides', 'Curl to the shoulders', 'Lower slowly'], mistake: 'Swinging the body'),
  Exercise(id: 'hammer-curl', name: 'Hammer curl', type: SetType.weightReps, area: Area.pull, equipment: Equipment.dumbbell, restSec: 60, increment: 1,
      cues: ['Palms facing each other', 'Curl up', 'Lower slowly'], mistake: 'Elbows drifting forward'),
  Exercise(id: 'rear-delt-fly', name: 'Rear delt fly', type: SetType.weightReps, area: Area.pull, equipment: Equipment.dumbbell, restSec: 60, increment: 1,
      cues: ['Hinge forward, flat back', 'Raise the arms out wide', 'Lead with the elbows'], mistake: 'Using momentum'),
  Exercise(id: 'db-shrug', name: 'Dumbbell shrug', type: SetType.weightReps, area: Area.pull, equipment: Equipment.dumbbell, restSec: 60, increment: 2,
      cues: ['Arms long at your sides', 'Shoulders up to the ears', 'Pause, then lower'], mistake: 'Rolling the shoulders'),
  // More core
  Exercise(id: 'mountain-climber', name: 'Mountain climber', type: SetType.repsOnly, area: Area.core, equipment: Equipment.bodyweight, restSec: 60,
      cues: ['Hands under shoulders', 'Drive one knee to the chest', 'Switch legs, hips low'], mistake: 'Hips piking up'),
  Exercise(id: 'russian-twist', name: 'Russian twist', type: SetType.repsOnly, area: Area.core, equipment: Equipment.bodyweight, restSec: 60,
      cues: ['Sit, lean back a little', 'Turn the chest side to side', 'Keep the back straight'], mistake: 'Moving only the arms'),
  Exercise(id: 'leg-raise', name: 'Lying leg raise', type: SetType.repsOnly, area: Area.core, equipment: Equipment.bodyweight, restSec: 60,
      cues: ['Lower back pressed down', 'Raise straight legs', 'Lower slowly'], mistake: 'Lower back lifting'),
  Exercise(id: 'hanging-knee-raise', name: 'Hanging knee raise', type: SetType.repsOnly, area: Area.core, equipment: Equipment.bodyweight, restSec: 60,
      cues: ['Hang with straight arms', 'Bring the knees up', 'Lower without swinging'], mistake: 'Swinging'),
  Exercise(id: 'ab-wheel', name: 'Ab wheel rollout', type: SetType.repsOnly, area: Area.core, equipment: Equipment.bodyweight, restSec: 60,
      cues: ['Start on your knees', 'Roll out with a flat back', 'Pull back with the belly'], mistake: 'Hips sagging'),
  Exercise(id: 'cable-crunch', name: 'Cable crunch', type: SetType.weightReps, area: Area.core, equipment: Equipment.cable, restSec: 60, increment: 2.5,
      cues: ['Kneel, rope beside the head', 'Curl the ribs to the hips', 'Return slowly'], mistake: 'Pulling with the arms'),
  Exercise(id: 'pallof-press', name: 'Pallof press', type: SetType.weightReps, area: Area.core, equipment: Equipment.cable, restSec: 60, increment: 2.5,
      cues: ['Stand side-on to the pulley', 'Press the handle straight out', 'Do not let it turn you'], mistake: 'Twisting towards the cable'),
  // More cardio
  Exercise(id: 'exercise-bike', name: 'Exercise bike', type: SetType.timeDistance, area: Area.cardio, equipment: Equipment.machine, restSec: 0,
      cues: ['Seat at hip height', 'Slight bend at the bottom', 'Steady cadence'], mistake: 'Seat too low'),
  Exercise(id: 'elliptical', name: 'Elliptical', type: SetType.timeDistance, area: Area.cardio, equipment: Equipment.machine, restSec: 0,
      cues: ['Stand tall', 'Push and pull the handles', 'Whole foot on the pedals'], mistake: 'Leaning on the handles'),
  Exercise(id: 'stair-climber', name: 'Stair climber', type: SetType.timeDistance, area: Area.cardio, equipment: Equipment.machine, restSec: 0,
      cues: ['Stand tall', 'Whole foot on each step', 'Light hands on the rails'], mistake: 'Hanging on the rails'),
  Exercise(id: 'outdoor-run', name: 'Run', type: SetType.timeDistance, area: Area.cardio, equipment: Equipment.bodyweight, restSec: 0,
      cues: ['Easy pace you can talk at', 'Short quick steps', 'Relaxed shoulders'], mistake: 'Starting too fast'),
  Exercise(id: 'jump-rope', name: 'Jump rope', type: SetType.timeDistance, area: Area.cardio, equipment: Equipment.bodyweight, restSec: 0,
      cues: ['Elbows close, turn from the wrists', 'Small jumps', 'Land on the balls of the feet'], mistake: 'Jumping too high'),
  Exercise(id: 'pike-push-up', name: 'Pike push-up', type: SetType.repsOnly, area: Area.push, equipment: Equipment.bodyweight, restSec: 60,
      cues: ['Hips high, body in an upside-down V', 'Lower the top of your head toward the floor', 'Press back up through the shoulders'], mistake: 'Letting the hips drop into a normal push-up'),
  Exercise(id: 'bench-dip', name: 'Bench dip', type: SetType.repsOnly, area: Area.push, equipment: Equipment.bodyweight, restSec: 60,
      cues: ['Hands on the edge of a bench or chair', 'Lower until elbows reach about 90°', 'Push back up to straight arms'], mistake: 'Shoulders rolling forward at the bottom'),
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

// Plain-language muscle names.
const _thighF = 'Front of thighs', _thighB = 'Back of thighs', _glutes = 'Glutes', _calves = 'Calves';
const _chest = 'Chest', _shF = 'Front of shoulders', _shS = 'Side of shoulders', _shB = 'Back of shoulders';
const _armB = 'Back of arms', _armF = 'Front of arms', _upBack = 'Upper back', _lats = 'Sides of back', _lowBack = 'Lower back';
const _belly = 'Belly', _sides = 'Sides of belly', _forearms = 'Forearms', _heart = 'Heart and lungs';

/// Muscles each library exercise works, main ones first. Custom exercises have none.
const muscleMap = <String, List<String>>{
  'back-squat': [_thighF, _glutes, _lowBack],
  'deadlift': [_thighB, _glutes, _lowBack, _upBack],
  'romanian-deadlift': [_thighB, _glutes, _lowBack],
  'leg-press': [_thighF, _glutes],
  'goblet-squat': [_thighF, _glutes, _belly],
  'db-lunge': [_thighF, _glutes],
  'leg-curl': [_thighB],
  'bw-squat': [_thighF, _glutes],
  'glute-bridge': [_glutes, _thighB],
  'bench-press': [_chest, _shF, _armB],
  'overhead-press': [_shF, _armB, _upBack],
  'incline-db-press': [_chest, _shF, _armB],
  'db-shoulder-press': [_shF, _armB],
  'lateral-raise': [_shS],
  'triceps-pushdown': [_armB],
  'cable-fly': [_chest, _shF],
  'push-up': [_chest, _shF, _armB],
  'barbell-row': [_upBack, _lats, _armF],
  'lat-pulldown': [_lats, _armF],
  'seated-row': [_upBack, _lats, _armF],
  'db-row': [_lats, _upBack, _armF],
  'face-pull': [_shB, _upBack],
  'db-curl': [_armF],
  'pull-up': [_lats, _armF, _upBack],
  'plank': [_belly, _lowBack],
  'side-plank': [_sides, _belly],
  'hollow-hold': [_belly],
  'dead-bug': [_belly],
  'bird-dog': [_lowBack, _belly, _glutes],
  'crunch': [_belly],
  'treadmill': [_heart, _thighF, _calves],
  'rower': [_heart, _upBack, _thighF],
  'front-squat': [_thighF, _glutes, _upBack],
  'hip-thrust': [_glutes, _thighB],
  'leg-extension': [_thighF],
  'calf-raise': [_calves],
  'bulgarian-split-squat': [_thighF, _glutes],
  'step-up': [_thighF, _glutes],
  'db-rdl': [_thighB, _glutes, _lowBack],
  'reverse-lunge': [_thighF, _glutes],
  'wall-sit': [_thighF],
  'bw-calf-raise': [_calves],
  'incline-bench': [_chest, _shF, _armB],
  'close-grip-bench': [_armB, _chest],
  'db-bench-press': [_chest, _shF, _armB],
  'machine-chest-press': [_chest, _shF, _armB],
  'cable-lateral-raise': [_shS],
  'overhead-triceps-ext': [_armB],
  'db-skull-crusher': [_armB],
  'db-fly': [_chest, _shF],
  'chin-up': [_lats, _armF],
  'inverted-row': [_upBack, _lats, _armF],
  'incline-db-row': [_upBack, _lats, _armF],
  'machine-row': [_upBack, _lats, _armF],
  'barbell-curl': [_armF],
  'hammer-curl': [_armF, _forearms],
  'rear-delt-fly': [_shB, _upBack],
  'db-shrug': [_upBack],
  'mountain-climber': [_belly, _heart, _shF],
  'russian-twist': [_sides, _belly],
  'leg-raise': [_belly],
  'hanging-knee-raise': [_belly, _forearms],
  'ab-wheel': [_belly, _lats],
  'cable-crunch': [_belly],
  'pallof-press': [_sides, _belly],
  'exercise-bike': [_heart, _thighF],
  'elliptical': [_heart, _thighF, _glutes],
  'stair-climber': [_heart, _glutes, _thighF],
  'outdoor-run': [_heart, _thighF, _calves],
  'jump-rope': [_heart, _calves],
  'pike-push-up': [_shF, _armB],
  'bench-dip': [_armB, _chest],
};

List<String> musclesOf(String id) => muscleMap[id] ?? const [];

/// Gear the plan builder asks about. Bodyweight floor work needs none.
enum Gear { barbell, rack, bench, dumbbells, cable, machines, pullupBar }

/// Movement pattern of a library exercise, for the plan builder.
enum Move { squat, hinge, lunge, horizontalPush, verticalPush, horizontalPull, verticalPull, chestIso, shoulderIso, triceps, biceps, legIso, calves, core, cardio }

/// Plan builder facts about one library exercise.
class BuilderMeta {
  final Move move;
  final Set<Gear> gear;

  /// Stable and simple to learn: preferred for newbies.
  final bool beginner;
  const BuilderMeta(this.move, this.gear, {this.beginner = true});
}

const _bb = Gear.barbell, _rack = Gear.rack, _bench = Gear.bench, _db = Gear.dumbbells;
const _cable = Gear.cable, _mach = Gear.machines, _bar = Gear.pullupBar;

/// Library exercises the builder may pick; within a pattern, map order is
/// preference order. Custom exercises are never here. Left out on purpose:
/// ab-wheel and jump-rope (need gear the builder doesn't ask about).
const builderMeta = <String, BuilderMeta>{
  'back-squat': BuilderMeta(Move.squat, {_bb, _rack}),
  'front-squat': BuilderMeta(Move.squat, {_bb, _rack}, beginner: false),
  'leg-press': BuilderMeta(Move.squat, {_mach}),
  'goblet-squat': BuilderMeta(Move.squat, {_db}),
  'bw-squat': BuilderMeta(Move.squat, {}),
  'deadlift': BuilderMeta(Move.hinge, {_bb}, beginner: false),
  'romanian-deadlift': BuilderMeta(Move.hinge, {_bb}),
  'hip-thrust': BuilderMeta(Move.hinge, {_bb, _bench}),
  'db-rdl': BuilderMeta(Move.hinge, {_db}),
  'glute-bridge': BuilderMeta(Move.hinge, {}),
  'bulgarian-split-squat': BuilderMeta(Move.lunge, {_db, _bench}, beginner: false),
  'db-lunge': BuilderMeta(Move.lunge, {_db}),
  'step-up': BuilderMeta(Move.lunge, {_db, _bench}),
  'reverse-lunge': BuilderMeta(Move.lunge, {}),
  'bench-press': BuilderMeta(Move.horizontalPush, {_bb, _rack, _bench}),
  'db-bench-press': BuilderMeta(Move.horizontalPush, {_db, _bench}),
  'incline-bench': BuilderMeta(Move.horizontalPush, {_bb, _rack, _bench}, beginner: false),
  'incline-db-press': BuilderMeta(Move.horizontalPush, {_db, _bench}),
  'machine-chest-press': BuilderMeta(Move.horizontalPush, {_mach}),
  'push-up': BuilderMeta(Move.horizontalPush, {}),
  'overhead-press': BuilderMeta(Move.verticalPush, {_bb, _rack}),
  'db-shoulder-press': BuilderMeta(Move.verticalPush, {_db}),
  'pike-push-up': BuilderMeta(Move.verticalPush, {}, beginner: false),
  'barbell-row': BuilderMeta(Move.horizontalPull, {_bb}, beginner: false),
  'seated-row': BuilderMeta(Move.horizontalPull, {_cable}),
  'db-row': BuilderMeta(Move.horizontalPull, {_db}),
  'incline-db-row': BuilderMeta(Move.horizontalPull, {_db, _bench}),
  'machine-row': BuilderMeta(Move.horizontalPull, {_mach}),
  'inverted-row': BuilderMeta(Move.horizontalPull, {}),
  'pull-up': BuilderMeta(Move.verticalPull, {_bar}, beginner: false),
  'lat-pulldown': BuilderMeta(Move.verticalPull, {_cable}),
  'chin-up': BuilderMeta(Move.verticalPull, {_bar}, beginner: false),
  'cable-fly': BuilderMeta(Move.chestIso, {_cable}),
  'db-fly': BuilderMeta(Move.chestIso, {_db, _bench}),
  'lateral-raise': BuilderMeta(Move.shoulderIso, {_db}),
  'face-pull': BuilderMeta(Move.shoulderIso, {_cable}),
  'cable-lateral-raise': BuilderMeta(Move.shoulderIso, {_cable}),
  'rear-delt-fly': BuilderMeta(Move.shoulderIso, {_db}),
  'db-shrug': BuilderMeta(Move.shoulderIso, {_db}),
  'triceps-pushdown': BuilderMeta(Move.triceps, {_cable}),
  'overhead-triceps-ext': BuilderMeta(Move.triceps, {_db}),
  'close-grip-bench': BuilderMeta(Move.triceps, {_bb, _rack, _bench}, beginner: false),
  'db-skull-crusher': BuilderMeta(Move.triceps, {_db, _bench}),
  'bench-dip': BuilderMeta(Move.triceps, {}),
  'db-curl': BuilderMeta(Move.biceps, {_db}),
  'barbell-curl': BuilderMeta(Move.biceps, {_bb}),
  'hammer-curl': BuilderMeta(Move.biceps, {_db}),
  'leg-curl': BuilderMeta(Move.legIso, {_mach}),
  'leg-extension': BuilderMeta(Move.legIso, {_mach}),
  'wall-sit': BuilderMeta(Move.legIso, {}),
  'calf-raise': BuilderMeta(Move.calves, {_mach}),
  'bw-calf-raise': BuilderMeta(Move.calves, {}),
  'plank': BuilderMeta(Move.core, {}),
  'dead-bug': BuilderMeta(Move.core, {}),
  'cable-crunch': BuilderMeta(Move.core, {_cable}),
  'hanging-knee-raise': BuilderMeta(Move.core, {_bar}, beginner: false),
  'pallof-press': BuilderMeta(Move.core, {_cable}),
  'side-plank': BuilderMeta(Move.core, {}),
  'bird-dog': BuilderMeta(Move.core, {}),
  'crunch': BuilderMeta(Move.core, {}),
  'leg-raise': BuilderMeta(Move.core, {}),
  'hollow-hold': BuilderMeta(Move.core, {}, beginner: false),
  'russian-twist': BuilderMeta(Move.core, {}),
  'mountain-climber': BuilderMeta(Move.core, {}),
  'treadmill': BuilderMeta(Move.cardio, {_mach}),
  'rower': BuilderMeta(Move.cardio, {_mach}),
  'exercise-bike': BuilderMeta(Move.cardio, {_mach}),
  'elliptical': BuilderMeta(Move.cardio, {_mach}),
  'stair-climber': BuilderMeta(Move.cardio, {_mach}),
  'outdoor-run': BuilderMeta(Move.cardio, {}),
};
