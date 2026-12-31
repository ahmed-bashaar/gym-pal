import '../data/models.dart';
import '../data/seed.dart';

enum Goal { strength, muscle, fitness }

enum Experience { newbie, experienced }

/// The plan builder's questions. Stored as the last answers (see AppState.builderAnswers).
class BuilderAnswers {
  /// Empty = no equipment.
  final Set<Gear> gear;
  final int daysPerWeek; // 2..6
  final int sessionMinutes; // 30, 45, 60 or 75 (75 = 75+)
  final Goal goal;
  final Experience experience;

  const BuilderAnswers({
    required this.gear,
    required this.daysPerWeek,
    required this.sessionMinutes,
    required this.goal,
    required this.experience,
  });

  static const minutesChoices = [30, 45, 60, 75];

  static const defaults = BuilderAnswers(
    gear: {...Gear.values},
    daysPerWeek: 3,
    sessionMinutes: 45,
    goal: Goal.muscle,
    experience: Experience.newbie,
  );

  BuilderAnswers copyWith({
    Set<Gear>? gear,
    int? daysPerWeek,
    int? sessionMinutes,
    Goal? goal,
    Experience? experience,
  }) => BuilderAnswers(
    gear: gear ?? this.gear,
    daysPerWeek: daysPerWeek ?? this.daysPerWeek,
    sessionMinutes: sessionMinutes ?? this.sessionMinutes,
    goal: goal ?? this.goal,
    experience: experience ?? this.experience,
  );

  Map<String, Object?> toJson() => {
    'gear': [
      for (final g in Gear.values)
        if (gear.contains(g)) g.name,
    ],
    'daysPerWeek': daysPerWeek,
    'sessionMinutes': sessionMinutes,
    'goal': goal.name,
    'experience': experience.name,
  };

  /// Never throws: anything missing or odd falls back to [defaults].
  factory BuilderAnswers.fromJson(Object? j) {
    if (j is! Map) return defaults;
    final d = defaults;
    final days = j['daysPerWeek'], mins = j['sessionMinutes'], gear = j['gear'];
    return BuilderAnswers(
      gear: gear is List ? {for (final g in gear) ?Gear.values.asNameMap()[g]} : d.gear,
      daysPerWeek: days is num ? days.toInt().clamp(2, 6) : d.daysPerWeek,
      sessionMinutes: minutesChoices.contains(mins) ? (mins as num).toInt() : d.sessionMinutes,
      goal: Goal.values.asNameMap()[j['goal']] ?? d.goal,
      experience: Experience.values.asNameMap()[j['experience']] ?? d.experience,
    );
  }
}

const _compound = {
  Move.squat,
  Move.hinge,
  Move.lunge,
  Move.horizontalPush,
  Move.verticalPush,
  Move.horizontalPull,
  Move.verticalPull,
};

const _hp = Move.horizontalPush, _vp = Move.verticalPush, _hl = Move.horizontalPull, _vl = Move.verticalPull;

/// Pattern slots per routine kind, compounds first; a session takes the first n.
const _slots = <String, List<Move>>{
  'fullA': [Move.squat, _hp, _hl, Move.hinge, Move.shoulderIso, Move.triceps, Move.core],
  'fullB': [Move.hinge, _vp, _vl, Move.lunge, Move.biceps, Move.legIso, Move.core],
  'fullC': [Move.lunge, _hp, _vl, Move.squat, Move.chestIso, Move.biceps, Move.core],
  'upperA': [_hp, _hl, _vp, _vl, Move.shoulderIso, Move.triceps, Move.biceps],
  'upperB': [_vp, _vl, _hp, _hl, Move.chestIso, Move.biceps, Move.triceps],
  'lowerA': [Move.squat, Move.hinge, Move.lunge, Move.legIso, Move.calves, Move.core, Move.core],
  'lowerB': [Move.hinge, Move.squat, Move.lunge, Move.legIso, Move.calves, Move.core, Move.core],
  'push': [_hp, _vp, _hp, Move.chestIso, Move.shoulderIso, Move.triceps, Move.triceps],
  'pull': [_vl, _hl, _hl, _vl, Move.rearShoulder, Move.biceps, Move.biceps],
  'legs': [Move.squat, Move.hinge, Move.lunge, Move.legIso, Move.legIso, Move.calves, Move.core],
};

/// (routine name, slot kind, variant): the variant picks a different
/// alternative per pattern so A and B routines differ when they can.
const _splits = <int, (String, List<(String, String, int)>)>{
  2: ('Full body', [('Full body A', 'fullA', 0), ('Full body B', 'fullB', 1)]),
  3: ('Full body', [('Full body A', 'fullA', 0), ('Full body B', 'fullB', 1), ('Full body C', 'fullC', 2)]),
  4: (
    'Upper / Lower',
    [('Upper A', 'upperA', 0), ('Lower A', 'lowerA', 0), ('Upper B', 'upperB', 1), ('Lower B', 'lowerB', 1)],
  ),
  5: (
    'Upper / Lower + Push / Pull / Legs',
    [('Upper', 'upperA', 0), ('Lower', 'lowerA', 0), ('Push', 'push', 1), ('Pull', 'pull', 1), ('Legs', 'legs', 1)],
  ),
  6: (
    'Push / Pull / Legs',
    [
      ('Push A', 'push', 0),
      ('Pull A', 'pull', 0),
      ('Legs A', 'legs', 0),
      ('Push B', 'push', 1),
      ('Pull B', 'pull', 1),
      ('Legs B', 'legs', 1),
    ],
  ),
};

/// Full-body days fall back on these before core work when their own patterns run out.
const _fullFallback = [Move.squat, Move.hinge, Move.lunge, _hp, _hl, _vp, Move.legIso, Move.triceps, Move.calves];

/// For 5 and 6 days when the gear can't fill the split's days (they would fall
/// through to extra core work): upper and lower days instead. Still thin: full body.
const _thinSplits = <int, (String, List<(String, String, int)>)>{
  5: (
    'Upper / Lower + Full body',
    [
      ('Upper A', 'upperA', 0),
      ('Lower A', 'lowerA', 0),
      ('Upper B', 'upperB', 1),
      ('Lower B', 'lowerB', 1),
      ('Full body', 'fullA', 2),
    ],
  ),
  6: (
    'Upper / Lower',
    [
      ('Upper A', 'upperA', 0),
      ('Lower A', 'lowerA', 0),
      ('Upper B', 'upperB', 1),
      ('Lower B', 'lowerB', 1),
      ('Upper C', 'upperA', 2),
      ('Lower C', 'lowerB', 2),
    ],
  ),
};

/// Hold start seconds, like the starters use.
const _holdStart = {'side-plank': 20.0, 'hollow-hold': 20.0};

/// First-session kg where the equipment default below is off, like the starters use.
const _kgStart = {
  'leg-press': 60.0,
  'lat-pulldown': 25.0,
  'seated-row': 25.0,
  'machine-row': 25.0,
  'face-pull': 15.0,
  'triceps-pushdown': 15.0,
  'goblet-squat': 10.0,
  'db-row': 10.0,
  'db-rdl': 10.0,
  'db-curl': 6.0,
  'hammer-curl': 6.0,
  'kb-swing': 12.0,
  'kb-goblet-squat': 12.0,
  'calf-raise': 20.0,
};

/// First-session kg for a weighted pick; null for barbells (they start at the bar).
double? _startKg(Exercise ex, bool compound) =>
    _kgStart[ex.id] ??
    switch (ex.equipment) {
      Equipment.dumbbell || Equipment.kettlebell => compound ? 8 : 5,
      Equipment.cable || Equipment.machine => compound ? 20 : 10,
      _ => null,
    };

/// Exercises per routine for a session length (fitness cardio comes on top).
int slotCount(BuilderAnswers a) => switch (a.sessionMinutes) {
  30 => a.goal == Goal.strength ? 3 : 4, // strength rests longer
  45 => 5,
  60 => 6,
  _ => 7,
};

/// Builds a draft plan from [a]. Deterministic; add it with AppState.addStarter.
Starter buildPlan(BuilderAnswers a) {
  final days = a.daysPerWeek.clamp(2, 6);
  final n = slotCount(a);
  final newbie = a.experience == Experience.newbie;

  /// Best candidate for [move] not in [used], shifted by [variant].
  String? pick(Move move, Set<String> used, int variant) {
    var c = [
      for (final MapEntry(:key, :value) in builderMeta.entries)
        if (value.move == move && value.fits(a.gear) && !used.contains(key)) key,
    ];
    // New lifters only get beginner moves; with none left the slot falls through.
    if (newbie) c = c.where((id) => builderMeta[id]!.beginner).toList();
    return c.isEmpty ? null : c[variant % c.length];
  }

  RoutineExercise slot(String id, bool main) {
    final ex = library.firstWhere((e) => e.id == id);
    final compound = _compound.contains(builderMeta[id]!.move);
    final extra = main && compound && !newbie ? 1 : 0;
    final (sets, lo, hi) = switch (a.goal) {
      Goal.strength when compound => newbie ? (3, 5, 8) : (4, 3, 6),
      Goal.strength => (3, 8, 12),
      Goal.muscle when compound => (3, 8, 12),
      Goal.muscle => (3, 10, 15),
      Goal.fitness => (2, 10, 15),
    };
    final start = switch (ex.type) {
      SetType.hold => _holdStart[id] ?? 30,
      SetType.weightReps => _startKg(ex, compound),
      _ => null,
    };
    return RoutineExercise(id, sets: sets + extra, repsMin: lo, repsMax: hi, start: start);
  }

  List<RoutineExercise> routine(String kind, int variant) {
    final slots = _slots[kind]!;
    final used = <String>{};
    final exs = <RoutineExercise>[];
    // Patterns with nothing left fall through to the next slot; bodyweight core always fills up.
    for (final move in [
      ...slots,
      ...slots.where((m) => m != Move.core),
      if (kind.startsWith('full')) ..._fullFallback,
      ...List.filled(n, Move.core),
    ]) {
      if (exs.length == n) break;
      final id = pick(move, used, variant);
      if (id == null) continue;
      used.add(id);
      exs.add(slot(id, exs.length < 2));
    }
    if (a.goal == Goal.fitness) {
      final id = pick(Move.cardio, used, 0)!; // outdoor-run needs nothing
      exs.add(RoutineExercise(id, sets: 1, start: a.sessionMinutes <= 30 ? 600 : 900));
    }
    return exs;
  }

  int core(Iterable<Move> moves) => moves.where((m) => m == Move.core).length;

  /// A split is thin when the gear can't fill a day, so it gets more core work than its patterns have.
  (String, List<(String, List<RoutineExercise>)>, bool) build((String, List<(String, String, int)>) split) {
    final out = [for (final (name, kind, variant) in split.$2) (name, kind, routine(kind, variant))];
    final thin = out.any((r) => core(r.$3.map((e) => builderMeta[e.exerciseId]!.move)) > core(_slots[r.$2]!));
    return (split.$1, [for (final (name, _, exs) in out) (name, exs)], thin);
  }

  final splits = [
    _splits[days]!,
    ?_thinSplits[days],
    if (days > 3)
      ('Full body', [for (var i = 0; i < days; i++) ('Full body ${'ABCDEF'[i]}', 'full${'ABC'[i % 3]}', i)]),
  ];
  final built = splits.map(build); // lazy: stops at the first split that fills
  final (planName, out, _) = built.firstWhere((b) => !b.$3, orElse: () => built.last);

  final g = a.gear;
  final kit = g.any(const {Gear.barbell, Gear.rack, Gear.cable, Gear.machines}.contains)
      ? Kit.gym
      : g.contains(Gear.dumbbells) || g.contains(Gear.kettlebells)
      ? Kit.dumbbells
      : Kit.none;
  return Starter(
    '$planName · $days days',
    '$days days · ${a.sessionMinutes == 75 ? '75+' : a.sessionMinutes} min',
    kit,
    out,
    family: 'builder',
    aim: days,
  );
}
