/// Gear the plan builder asks about. Bodyweight floor work needs none.
enum Gear { barbell, rack, bench, dumbbells, kettlebells, cable, machines, pullupBar }

/// Movement pattern of a library exercise, for the plan builder.
/// Iso = isolation: trains one muscle group on its own.
enum Move {
  squat,
  hinge,
  lunge,
  horizontalPush,
  verticalPush,
  horizontalPull,
  verticalPull,
  chestIso,
  shoulderIso,
  rearShoulder,
  triceps,
  biceps,
  legIso,
  calves,
  core,
  cardio,
}

/// Plan builder facts about one library exercise.
class BuilderMeta {
  final Move move;

  /// All of these are needed.
  final Set<Gear> gear;

  /// Stable and simple to learn: the only ones new lifters get.
  final bool beginner;

  /// Also needs at least one of these (e.g. dumbbells or kettlebells). Empty = no extra need.
  final Set<Gear> anyOf;

  const BuilderMeta(this.move, this.gear, {this.beginner = true, this.anyOf = const {}});

  bool fits(Set<Gear> availableGear) {
    final hasOneOfAnyOf = anyOf.isEmpty || anyOf.any(availableGear.contains);
    return availableGear.containsAll(gear) && hasOneOfAnyOf;
  }
}

/// Library exercises the builder may pick; within a pattern, map order is
/// preference order. Custom exercises are never here. Left out on purpose:
/// ab-wheel, jump-rope, box-jump, preacher-curl and ez-bar-curl (need gear the
/// builder doesn't ask about), burpee (no conditioning slot; cardio slots are timed).
const builderMeta = <String, BuilderMeta>{
  'back-squat': BuilderMeta(Move.squat, {Gear.barbell, Gear.rack}),
  'front-squat': BuilderMeta(Move.squat, {Gear.barbell, Gear.rack}, beginner: false),
  'leg-press': BuilderMeta(Move.squat, {Gear.machines}),
  'hack-squat': BuilderMeta(Move.squat, {Gear.machines}),
  'smith-squat': BuilderMeta(Move.squat, {Gear.machines}),
  'goblet-squat': BuilderMeta(Move.squat, {Gear.dumbbells}),
  'kb-goblet-squat': BuilderMeta(Move.squat, {Gear.kettlebells}),
  'bw-squat': BuilderMeta(Move.squat, {}),
  'deadlift': BuilderMeta(Move.hinge, {Gear.barbell}, beginner: false),
  'sumo-deadlift': BuilderMeta(Move.hinge, {Gear.barbell}, beginner: false),
  'romanian-deadlift': BuilderMeta(Move.hinge, {Gear.barbell}),
  'hip-thrust': BuilderMeta(Move.hinge, {Gear.barbell, Gear.bench}),
  'good-morning': BuilderMeta(Move.hinge, {Gear.barbell, Gear.rack}, beginner: false),
  'db-rdl': BuilderMeta(Move.hinge, {Gear.dumbbells}),
  'kb-swing': BuilderMeta(Move.hinge, {Gear.kettlebells}),
  'glute-bridge': BuilderMeta(Move.hinge, {}),
  'bulgarian-split-squat': BuilderMeta(Move.lunge, {Gear.dumbbells, Gear.bench}, beginner: false),
  'barbell-lunge': BuilderMeta(Move.lunge, {Gear.barbell, Gear.rack}, beginner: false),
  'db-lunge': BuilderMeta(Move.lunge, {Gear.dumbbells}),
  'step-up': BuilderMeta(Move.lunge, {Gear.dumbbells, Gear.bench}),
  'reverse-lunge': BuilderMeta(Move.lunge, {}),
  'bench-press': BuilderMeta(Move.horizontalPush, {Gear.barbell, Gear.rack, Gear.bench}),
  'db-bench-press': BuilderMeta(Move.horizontalPush, {Gear.dumbbells, Gear.bench}),
  'incline-bench': BuilderMeta(Move.horizontalPush, {Gear.barbell, Gear.rack, Gear.bench}, beginner: false),
  'incline-db-press': BuilderMeta(Move.horizontalPush, {Gear.dumbbells, Gear.bench}),
  'machine-chest-press': BuilderMeta(Move.horizontalPush, {Gear.machines}),
  'push-up': BuilderMeta(Move.horizontalPush, {}),
  'overhead-press': BuilderMeta(Move.verticalPush, {Gear.barbell, Gear.rack}),
  'db-shoulder-press': BuilderMeta(Move.verticalPush, {Gear.dumbbells}),
  'arnold-press': BuilderMeta(Move.verticalPush, {Gear.dumbbells}, beginner: false),
  'pike-push-up': BuilderMeta(Move.verticalPush, {}, beginner: false),
  'barbell-row': BuilderMeta(Move.horizontalPull, {Gear.barbell}, beginner: false),
  't-bar-row': BuilderMeta(Move.horizontalPull, {Gear.barbell}, beginner: false),
  'seated-row': BuilderMeta(Move.horizontalPull, {Gear.cable}),
  'db-row': BuilderMeta(Move.horizontalPull, {Gear.dumbbells}),
  'incline-db-row': BuilderMeta(Move.horizontalPull, {Gear.dumbbells, Gear.bench}),
  'machine-row': BuilderMeta(Move.horizontalPull, {Gear.machines}),
  'inverted-row': BuilderMeta(Move.horizontalPull, {}),
  'pull-up': BuilderMeta(Move.verticalPull, {Gear.pullupBar}, beginner: false),
  'lat-pulldown': BuilderMeta(Move.verticalPull, {Gear.cable}),
  'chin-up': BuilderMeta(Move.verticalPull, {Gear.pullupBar}, beginner: false),
  'cable-fly': BuilderMeta(Move.chestIso, {Gear.cable}),
  'db-fly': BuilderMeta(Move.chestIso, {Gear.dumbbells, Gear.bench}),
  'pec-deck': BuilderMeta(Move.chestIso, {Gear.machines}),
  'db-pullover': BuilderMeta(Move.chestIso, {Gear.dumbbells, Gear.bench}),
  'lateral-raise': BuilderMeta(Move.shoulderIso, {Gear.dumbbells}),
  'face-pull': BuilderMeta(Move.rearShoulder, {Gear.cable}),
  'cable-lateral-raise': BuilderMeta(Move.shoulderIso, {Gear.cable}),
  'rear-delt-fly': BuilderMeta(Move.rearShoulder, {Gear.dumbbells}),
  'db-shrug': BuilderMeta(Move.shoulderIso, {Gear.dumbbells}),
  'upright-row': BuilderMeta(Move.shoulderIso, {Gear.barbell}, beginner: false),
  'triceps-pushdown': BuilderMeta(Move.triceps, {Gear.cable}),
  'overhead-triceps-ext': BuilderMeta(Move.triceps, {Gear.dumbbells}),
  'close-grip-bench': BuilderMeta(Move.triceps, {Gear.barbell, Gear.rack, Gear.bench}, beginner: false),
  'dip': BuilderMeta(Move.triceps, {Gear.pullupBar}, beginner: false),
  'db-skull-crusher': BuilderMeta(Move.triceps, {Gear.dumbbells, Gear.bench}),
  'bench-dip': BuilderMeta(Move.triceps, {}),
  'db-curl': BuilderMeta(Move.biceps, {Gear.dumbbells}),
  'barbell-curl': BuilderMeta(Move.biceps, {Gear.barbell}),
  'hammer-curl': BuilderMeta(Move.biceps, {Gear.dumbbells}),
  'cable-curl': BuilderMeta(Move.biceps, {Gear.cable}),
  'leg-curl': BuilderMeta(Move.legIso, {Gear.machines}),
  'leg-extension': BuilderMeta(Move.legIso, {Gear.machines}),
  'hip-abduction': BuilderMeta(Move.legIso, {Gear.machines}),
  'hip-adduction': BuilderMeta(Move.legIso, {Gear.machines}),
  'wall-sit': BuilderMeta(Move.legIso, {}),
  'calf-raise': BuilderMeta(Move.calves, {Gear.machines}),
  'seated-calf-raise': BuilderMeta(Move.calves, {Gear.machines}),
  'bw-calf-raise': BuilderMeta(Move.calves, {}),
  'plank': BuilderMeta(Move.core, {}),
  // Core slots double as the loaded-carry slot.
  'farmers-carry': BuilderMeta(Move.core, {}, anyOf: {Gear.dumbbells, Gear.kettlebells}),
  'dead-bug': BuilderMeta(Move.core, {}),
  'cable-crunch': BuilderMeta(Move.core, {Gear.cable}),
  'hanging-knee-raise': BuilderMeta(Move.core, {Gear.pullupBar}, beginner: false),
  'pallof-press': BuilderMeta(Move.core, {Gear.cable}),
  'side-plank': BuilderMeta(Move.core, {}),
  'bird-dog': BuilderMeta(Move.core, {}),
  'crunch': BuilderMeta(Move.core, {}),
  'leg-raise': BuilderMeta(Move.core, {}),
  'hollow-hold': BuilderMeta(Move.core, {}, beginner: false),
  'russian-twist': BuilderMeta(Move.core, {}),
  'mountain-climber': BuilderMeta(Move.core, {}),
  'treadmill': BuilderMeta(Move.cardio, {Gear.machines}),
  'rower': BuilderMeta(Move.cardio, {Gear.machines}),
  'exercise-bike': BuilderMeta(Move.cardio, {Gear.machines}),
  'elliptical': BuilderMeta(Move.cardio, {Gear.machines}),
  'stair-climber': BuilderMeta(Move.cardio, {Gear.machines}),
  'outdoor-run': BuilderMeta(Move.cardio, {}),
};
