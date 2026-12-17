// Plain data classes with JSON. Dates are local calendar days stored as
// "yyyy-mm-dd" strings and handled as UTC-midnight DateTimes (see day.dart).

enum SetType { weightReps, repsOnly, hold, timeDistance }

enum Kit { gym, dumbbells, none }

enum When { inOrder, setDays, everyN }

enum Area { legs, push, pull, core, cardio }

enum Equipment { barbell, dumbbell, kettlebell, cable, machine, bodyweight }

T _enum<T extends Enum>(List<T> values, Object? name, T fallback) =>
    values.firstWhere((v) => v.name == name, orElse: () => fallback);

class Exercise {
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
    this.increment = 2.5,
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

  factory Exercise.fromJson(Map<String, Object?> j) => Exercise(
        id: j['id'] as String,
        name: j['name'] as String,
        type: _enum(SetType.values, j['type'], SetType.weightReps),
        area: _enum(Area.values, j['area'], Area.push),
        equipment: _enum(Equipment.values, j['equipment'], Equipment.bodyweight),
        restSec: (j['restSec'] as num?)?.toInt() ?? 90,
        increment: (j['increment'] as num?)?.toDouble() ?? 2.5,
        barKg: (j['barKg'] as num?)?.toDouble(),
        custom: j['custom'] as bool? ?? true,
      );
}

/// One exercise slot in a routine: how many sets and the rep range.
class RoutineExercise {
  final String exerciseId;
  final int sets;
  final int repsMin;
  final int repsMax;

  /// First-ever starting weight suggestion (kg) or hold seconds.
  final double? start;

  const RoutineExercise(this.exerciseId,
      {this.sets = 3, this.repsMin = 8, this.repsMax = 12, this.start});

  Map<String, Object?> toJson() => {
        'exerciseId': exerciseId,
        'sets': sets,
        'repsMin': repsMin,
        'repsMax': repsMax,
        'start': start,
      };

  factory RoutineExercise.fromJson(Map<String, Object?> j) => RoutineExercise(
        j['exerciseId'] as String,
        sets: (j['sets'] as num?)?.toInt() ?? 3,
        repsMin: (j['repsMin'] as num?)?.toInt() ?? 8,
        repsMax: (j['repsMax'] as num?)?.toInt() ?? 12,
        start: (j['start'] as num?)?.toDouble(),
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
        'exercises': [for (final e in exercises) e.toJson()],
      };

  factory Routine.fromJson(Map<String, Object?> j) => Routine(
        id: j['id'] as String,
        planId: j['planId'] as String,
        name: j['name'] as String,
        exercises: [
          for (final e in (j['exercises'] as List? ?? const []))
            RoutineExercise.fromJson((e as Map).cast<String, Object?>())
        ],
      );
}

class Plan {
  final String id;
  String name;
  Kit kit;
  When when;

  /// 7-bit mask, bit i = weekday i with Monday = 0. Never 0 when when == setDays.
  int days;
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
    this.everyN = 2,
    this.weeklyAim,
    required this.routineIds,
    required this.nextRoutineId,
    required this.createdOn,
    required this.whenChangedOn,
    this.reminderOn = false,
    this.reminderMinutes = 18 * 60,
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

  factory Plan.fromJson(Map<String, Object?> j) => Plan(
        id: j['id'] as String,
        name: j['name'] as String,
        kit: _enum(Kit.values, j['kit'], Kit.gym),
        when: _enum(When.values, j['when'], When.inOrder),
        days: (j['days'] as num?)?.toInt() ?? 0,
        everyN: (j['everyN'] as num?)?.toInt() ?? 2,
        weeklyAim: (j['weeklyAim'] as num?)?.toInt(),
        routineIds: [for (final r in (j['routineIds'] as List? ?? const [])) r as String],
        nextRoutineId: j['nextRoutineId'] as String? ?? '',
        createdOn: j['createdOn'] as String,
        whenChangedOn: j['whenChangedOn'] as String? ?? j['createdOn'] as String,
        reminderOn: j['reminderOn'] as bool? ?? false,
        reminderMinutes: (j['reminderMinutes'] as num?)?.toInt() ?? 18 * 60,
      );
}

class LoggedSet {
  double? weight;
  int? reps;
  int? seconds;
  double? distanceKm;
  bool pr;

  LoggedSet({this.weight, this.reps, this.seconds, this.distanceKm, this.pr = false});

  Map<String, Object?> toJson() =>
      {'weight': weight, 'reps': reps, 'seconds': seconds, 'distanceKm': distanceKm, 'pr': pr};

  factory LoggedSet.fromJson(Map<String, Object?> j) => LoggedSet(
        weight: (j['weight'] as num?)?.toDouble(),
        reps: (j['reps'] as num?)?.toInt(),
        seconds: (j['seconds'] as num?)?.toInt(),
        distanceKm: (j['distanceKm'] as num?)?.toDouble(),
        pr: j['pr'] as bool? ?? false,
      );
}

class WorkoutExercise {
  final String exerciseId;

  /// Planned number of sets (logged may exceed it via "+ Add set").
  int planned;
  List<LoggedSet> logged;
  bool skipped;

  WorkoutExercise(this.exerciseId, {this.planned = 3, List<LoggedSet>? logged, this.skipped = false})
      : logged = logged ?? [];

  Map<String, Object?> toJson() => {
        'exerciseId': exerciseId,
        'planned': planned,
        'logged': [for (final s in logged) s.toJson()],
        'skipped': skipped,
      };

  factory WorkoutExercise.fromJson(Map<String, Object?> j) => WorkoutExercise(
        j['exerciseId'] as String,
        planned: (j['planned'] as num?)?.toInt() ?? 3,
        logged: [
          for (final s in (j['logged'] as List? ?? const []))
            LoggedSet.fromJson((s as Map).cast<String, Object?>())
        ],
        skipped: j['skipped'] as bool? ?? false,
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

  int get loggedSets => exercises.fold(0, (n, e) => n + e.logged.length);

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
        'exercises': [for (final e in exercises) e.toJson()],
        if (repeat) 'repeat': true,
      };

  factory Workout.fromJson(Map<String, Object?> j) => Workout(
        id: j['id'] as String,
        planId: j['planId'] as String?,
        routineId: j['routineId'] as String?,
        planNameSnapshot: j['planNameSnapshot'] as String?,
        routineNameSnapshot: j['routineNameSnapshot'] as String? ?? 'Workout',
        localDate: j['localDate'] as String,
        startedAt: DateTime.parse(j['startedAt'] as String),
        finishedAt: j['finishedAt'] == null ? null : DateTime.parse(j['finishedAt'] as String),
        exercises: [
          for (final e in (j['exercises'] as List? ?? const []))
            WorkoutExercise.fromJson((e as Map).cast<String, Object?>())
        ],
        repeat: j['repeat'] == true,
      );
}
