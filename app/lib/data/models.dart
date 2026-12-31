// Plain data classes with JSON. Dates are local calendar days stored as
// "yyyy-mm-dd" strings and handled as UTC-midnight DateTimes (see day.dart).

enum SetType { weightReps, repsOnly, hold, timeDistance }

enum Kit { gym, dumbbells, none }

enum When { inOrder, setDays, everyN }

enum Area { legs, push, pull, core, cardio }

enum Equipment { barbell, dumbbell, kettlebell, cable, machine, bodyweight }

class Exercise {
  static const _defaultIncrement = 2.5;

  final String id;
  final String name;
  final SetType type;
  final Area area;
  final Equipment equipment;

  /// Default rest in seconds.
  final int restSec;

  /// Weight stepper increment in kg (holds: seconds step).
  final double increment;

  /// Bar weight in kg for barbell lifts.
  final double? barKg;
  final List<String> cues;
  final String? mistake;
  final bool custom;

  const Exercise({
    required this.id,
    required this.name,
    required this.type,
    required this.area,
    required this.equipment,
    required this.restSec,
    this.increment = _defaultIncrement,
    this.barKg,
    this.cues = const [],
    this.mistake,
    this.custom = false,
  });

  /// The same exercise with per-exercise settings applied (see AppState.exercise).
  Exercise copyWith({int? restSec, double? increment, double? barKg}) => Exercise(
    id: id,
    name: name,
    type: type,
    area: area,
    equipment: equipment,
    restSec: restSec ?? this.restSec,
    increment: increment ?? this.increment,
    barKg: barKg ?? this.barKg,
    cues: cues,
    mistake: mistake,
    custom: custom,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'type': type.name,
    'area': area.name,
    'equipment': equipment.name,
    'restSec': restSec,
    'increment': increment,
    'barKg': barKg,
    'custom': custom,
  };

  factory Exercise.fromJson(Map<String, Object?> json) => Exercise(
    id: json['id'] as String,
    name: json['name'] as String,
    type: _enumByName(SetType.values, json['type'], SetType.weightReps),
    area: _enumByName(Area.values, json['area'], Area.push),
    equipment: _enumByName(Equipment.values, json['equipment'], Equipment.bodyweight),
    restSec: (json['restSec'] as num?)?.toInt() ?? 90,
    increment: (json['increment'] as num?)?.toDouble() ?? _defaultIncrement,
    barKg: (json['barKg'] as num?)?.toDouble(),
    custom: json['custom'] as bool? ?? true,
  );
}

/// One exercise slot in a routine: how many sets and the rep range.
class RoutineExercise {
  static const _defaultSets = 3;
  static const _defaultRepsMin = 8;
  static const _defaultRepsMax = 12;

  final String exerciseId;
  final int sets;
  final int repsMin;
  final int repsMax;

  /// First-ever starting weight suggestion (kg) or hold seconds.
  final double? start;

  const RoutineExercise(
    this.exerciseId, {
    this.sets = _defaultSets,
    this.repsMin = _defaultRepsMin,
    this.repsMax = _defaultRepsMax,
    this.start,
  });

  Map<String, Object?> toJson() => {
    'exerciseId': exerciseId,
    'sets': sets,
    'repsMin': repsMin,
    'repsMax': repsMax,
    'start': start,
  };

  factory RoutineExercise.fromJson(Map<String, Object?> json) => RoutineExercise(
    json['exerciseId'] as String,
    sets: (json['sets'] as num?)?.toInt() ?? _defaultSets,
    repsMin: (json['repsMin'] as num?)?.toInt() ?? _defaultRepsMin,
    repsMax: (json['repsMax'] as num?)?.toInt() ?? _defaultRepsMax,
    start: (json['start'] as num?)?.toDouble(),
  );
}

class Routine {
  final String id;
  final String planId;
  String name;
  List<RoutineExercise> exercises;

  Routine({required this.id, required this.planId, required this.name, required this.exercises});

  Map<String, Object?> toJson() => {
    'id': id,
    'planId': planId,
    'name': name,
    'exercises': [for (final exercise in exercises) exercise.toJson()],
  };

  factory Routine.fromJson(Map<String, Object?> json) => Routine(
    id: json['id'] as String,
    planId: json['planId'] as String,
    name: json['name'] as String,
    exercises: [
      for (final slot in (json['exercises'] as List? ?? const []))
        RoutineExercise.fromJson((slot as Map).cast<String, Object?>()),
    ],
  );
}

class Plan {
  static const _defaultEveryN = 2;
  static const _defaultReminderMinutes = 18 * 60;

  final String id;
  String name;
  Kit kit;
  When when;

  /// 7-bit mask, bit i = weekday i with Monday = 0. Never 0 when when == setDays.
  int days;

  /// Days between workouts when when == everyN.
  int everyN;
  int? weeklyAim;
  List<String> routineIds;
  String nextRoutineId;
  final String createdOn;
  String whenChangedOn;

  /// Local reminder on due days (off by default). Minutes after midnight.
  bool reminderOn;
  int reminderMinutes;

  Plan({
    required this.id,
    required this.name,
    required this.kit,
    required this.when,
    this.days = 0,
    this.everyN = _defaultEveryN,
    this.weeklyAim,
    required this.routineIds,
    required this.nextRoutineId,
    required this.createdOn,
    required this.whenChangedOn,
    this.reminderOn = false,
    this.reminderMinutes = _defaultReminderMinutes,
  });

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'kit': kit.name,
    'when': when.name,
    'days': days,
    'everyN': everyN,
    'weeklyAim': weeklyAim,
    'routineIds': routineIds,
    'nextRoutineId': nextRoutineId,
    'createdOn': createdOn,
    'whenChangedOn': whenChangedOn,
    'reminderOn': reminderOn,
    'reminderMinutes': reminderMinutes,
  };

  factory Plan.fromJson(Map<String, Object?> json) => Plan(
    id: json['id'] as String,
    name: json['name'] as String,
    kit: _enumByName(Kit.values, json['kit'], Kit.gym),
    when: _enumByName(When.values, json['when'], When.inOrder),
    days: (json['days'] as num?)?.toInt() ?? 0,
    everyN: (json['everyN'] as num?)?.toInt() ?? _defaultEveryN,
    weeklyAim: (json['weeklyAim'] as num?)?.toInt(),
    routineIds: [for (final id in (json['routineIds'] as List? ?? const [])) id as String],
    nextRoutineId: json['nextRoutineId'] as String? ?? '',
    createdOn: json['createdOn'] as String,
    whenChangedOn: json['whenChangedOn'] as String? ?? json['createdOn'] as String,
    reminderOn: json['reminderOn'] as bool? ?? false,
    reminderMinutes: (json['reminderMinutes'] as num?)?.toInt() ?? _defaultReminderMinutes,
  );
}

class LoggedSet {
  /// In kg, whatever unit is shown.
  double? weight;
  int? reps;
  int? seconds;
  double? distanceKm;

  /// Personal record: the best ever when it was logged.
  bool pr;

  LoggedSet({this.weight, this.reps, this.seconds, this.distanceKm, this.pr = false});

  Map<String, Object?> toJson() => {
    'weight': weight,
    'reps': reps,
    'seconds': seconds,
    'distanceKm': distanceKm,
    'pr': pr,
  };

  factory LoggedSet.fromJson(Map<String, Object?> json) => LoggedSet(
    weight: (json['weight'] as num?)?.toDouble(),
    reps: (json['reps'] as num?)?.toInt(),
    seconds: (json['seconds'] as num?)?.toInt(),
    distanceKm: (json['distanceKm'] as num?)?.toDouble(),
    pr: json['pr'] as bool? ?? false,
  );
}

class WorkoutExercise {
  static const _defaultPlanned = 3;

  final String exerciseId;

  /// Planned number of sets (logged may exceed it via "+ Add set").
  int planned;
  List<LoggedSet> logged;
  bool skipped;

  WorkoutExercise(this.exerciseId, {this.planned = _defaultPlanned, List<LoggedSet>? logged, this.skipped = false})
    : logged = logged ?? [];

  Map<String, Object?> toJson() => {
    'exerciseId': exerciseId,
    'planned': planned,
    'logged': [for (final loggedSet in logged) loggedSet.toJson()],
    'skipped': skipped,
  };

  factory WorkoutExercise.fromJson(Map<String, Object?> json) => WorkoutExercise(
    json['exerciseId'] as String,
    planned: (json['planned'] as num?)?.toInt() ?? _defaultPlanned,
    logged: [
      for (final loggedSet in (json['logged'] as List? ?? const []))
        LoggedSet.fromJson((loggedSet as Map).cast<String, Object?>()),
    ],
    skipped: json['skipped'] as bool? ?? false,
  );
}

class Workout {
  final String id;
  String? planId;
  String? routineId;
  String? planNameSnapshot;
  String routineNameSnapshot;

  /// Local date at start, "yyyy-mm-dd". A workout belongs to the day it started.
  final String localDate;
  final DateTime startedAt;
  DateTime? finishedAt;
  List<WorkoutExercise> exercises;

  /// Started with Repeat from History: never moves the plan's rotation.
  final bool repeat;

  Workout({
    required this.id,
    this.planId,
    this.routineId,
    this.planNameSnapshot,
    required this.routineNameSnapshot,
    required this.localDate,
    required this.startedAt,
    this.finishedAt,
    required this.exercises,
    this.repeat = false,
  });

  int get loggedSets => exercises.fold(0, (count, exercise) => count + exercise.logged.length);

  /// A workout with 0 logged sets never counts.
  bool get counts => loggedSets > 0;

  Map<String, Object?> toJson() => {
    'id': id,
    'planId': planId,
    'routineId': routineId,
    'planNameSnapshot': planNameSnapshot,
    'routineNameSnapshot': routineNameSnapshot,
    'localDate': localDate,
    'startedAt': startedAt.toIso8601String(),
    'finishedAt': finishedAt?.toIso8601String(),
    'exercises': [for (final exercise in exercises) exercise.toJson()],
    if (repeat) 'repeat': true,
  };

  factory Workout.fromJson(Map<String, Object?> json) => Workout(
    id: json['id'] as String,
    planId: json['planId'] as String?,
    routineId: json['routineId'] as String?,
    planNameSnapshot: json['planNameSnapshot'] as String?,
    routineNameSnapshot: json['routineNameSnapshot'] as String? ?? 'Workout',
    localDate: json['localDate'] as String,
    startedAt: DateTime.parse(json['startedAt'] as String),
    finishedAt: json['finishedAt'] == null ? null : DateTime.parse(json['finishedAt'] as String),
    exercises: [
      for (final exercise in (json['exercises'] as List? ?? const []))
        WorkoutExercise.fromJson((exercise as Map).cast<String, Object?>()),
    ],
    repeat: json['repeat'] == true,
  );
}

T _enumByName<T extends Enum>(List<T> values, Object? name, T fallback) =>
    values.firstWhere((value) => value.name == name, orElse: () => fallback);
