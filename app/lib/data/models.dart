// Plain data classes with JSON. Dates are local calendar days stored as
// "yyyy-mm-dd" strings and handled as UTC-midnight DateTimes (see day.dart).

import '../logic/units.dart';
import 'day.dart';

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
    restSec: _whole(json['restSec'], or: 90, min: 0),
    increment: _amount(json['increment']) ?? _defaultIncrement,
    barKg: _amount(json['barKg']),
    custom: true,
  );
}

/// One exercise slot in a routine: how many sets and the rep range.
class RoutineExercise {
  static const maxSets = 10;
  static const maxReps = 100;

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

  factory RoutineExercise.fromJson(Map<String, Object?> json) {
    final repsMin = _whole(json['repsMin'], or: _defaultRepsMin, min: 1, max: maxReps);
    return RoutineExercise(
      json['exerciseId'] as String,
      sets: _whole(json['sets'], or: _defaultSets, min: 1, max: maxSets),
      repsMin: repsMin,
      repsMax: _whole(json['repsMax'], or: _defaultRepsMax, min: repsMin, max: maxReps),
      start: _amount(json['start']),
    );
  }
}

/// One workout of a [Plan], such as "Push day". The app calls it a workout, and a plan a routine;
/// the code and the saved file keep the names from before.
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
  static const _everyDay = 0x7f;
  static const _maxEveryN = 365;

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

  factory Plan.fromJson(Map<String, Object?> json) {
    final when = _enumByName(When.values, json['when'], When.inOrder);
    final days = _whole(json['days'], or: 0, min: 0, max: _everyDay);
    final createdOn = _day(json['createdOn']) ?? dayKey(DateTime.now());
    return Plan(
      id: json['id'] as String,
      name: json['name'] as String,
      kit: _enumByName(Kit.values, json['kit'], Kit.gym),
      when: when == When.setDays && days == 0 ? When.inOrder : when,
      days: days,
      everyN: _whole(json['everyN'], or: _defaultEveryN, min: 1, max: _maxEveryN),
      weeklyAim: json['weeklyAim'] == null ? null : _whole(json['weeklyAim'], or: 1, min: 1, max: 7),
      routineIds: [for (final id in (json['routineIds'] as List? ?? const [])) id as String],
      nextRoutineId: json['nextRoutineId'] as String? ?? '',
      createdOn: createdOn,
      whenChangedOn: _day(json['whenChangedOn']) ?? createdOn,
      reminderOn: json['reminderOn'] as bool? ?? false,
      reminderMinutes: _whole(json['reminderMinutes'], or: _defaultReminderMinutes, min: 0, max: 24 * 60 - 1),
    );
  }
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
    weight: _loggedKg(json['weight']),
    reps: _amount(json['reps'])?.toInt(),
    seconds: _amount(json['seconds'])?.toInt(),
    distanceKm: _amount(json['distanceKm']),
    pr: json['pr'] as bool? ?? false,
  );
}

class WorkoutExercise {
  static const _defaultPlanned = 3;
  static const _maxPlanned = 100;

  final String exerciseId;

  /// Planned number of sets (logged may exceed it via "+ Add set").
  int planned;
  List<LoggedSet> logged;
  bool skipped;

  /// Which entry of [exerciseId] in its routine this follows, 0 for the first; null unless the routine has it
  /// more than once.
  int? occurrence;

  WorkoutExercise(
    this.exerciseId, {
    this.planned = _defaultPlanned,
    List<LoggedSet>? logged,
    this.skipped = false,
    this.occurrence,
  }) : logged = logged ?? [];

  Map<String, Object?> toJson() => {
    'exerciseId': exerciseId,
    'planned': planned,
    'logged': [for (final loggedSet in logged) loggedSet.toJson()],
    'skipped': skipped,
    'occurrence': ?occurrence,
  };

  factory WorkoutExercise.fromJson(Map<String, Object?> json) => WorkoutExercise(
    json['exerciseId'] as String,
    planned: _whole(json['planned'], or: _defaultPlanned, min: 0, max: _maxPlanned),
    logged: [
      for (final loggedSet in (json['logged'] as List? ?? const []))
        LoggedSet.fromJson((loggedSet as Map).cast<String, Object?>()),
    ],
    skipped: json['skipped'] as bool? ?? false,
    occurrence: json['occurrence'] == null ? null : _whole(json['occurrence'], or: 0, min: 0),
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

  /// When the latest set was logged; null in files from before it was kept.
  DateTime? lastSetAt;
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
    this.lastSetAt,
    required this.exercises,
    this.repeat = false,
  });

  /// Name of a workout that follows no plan.
  static const oneTimeName = 'One-time workout';

  /// What [oneTimeName] was before; still in older files and backups.
  static const _oldOneTimeName = 'Free workout';

  /// With no set logged for this long, the workout was over and Finish was forgotten.
  static const _forgottenAfter = Duration(hours: 1);

  /// A set logged this long after the one before was done back then and entered late.
  static const _enteredLateAfter = Duration(hours: 4);

  int get loggedSets => exercises.fold(0, (count, exercise) => count + exercise.logged.length);

  /// Moves the time of the last set to [now], unless that set was only entered late.
  void markSetLogged(DateTime now) {
    final lastSetAt = this.lastSetAt;
    final isEnteredLate = lastSetAt != null && now.difference(lastSetAt) > _enteredLateAfter;
    if (!isEnteredLate) this.lastSetAt = now;
  }

  /// When this workout ends if it is finished [now]: at its last set if Finish was forgotten.
  DateTime endIfFinished(DateTime now) {
    final lastSetAt = this.lastSetAt;
    final isForgotten = lastSetAt != null && now.difference(lastSetAt) > _forgottenAfter;
    return isForgotten ? lastSetAt : now;
  }

  /// A workout with 0 logged sets never counts.
  bool get counts => loggedSets > 0;

  /// What Update routine keeps: everything but "Skip it today" before a set was logged. Exercises
  /// merely left unlogged (a workout cut short) stay in the routine.
  List<WorkoutExercise> get keptExercises => [
    for (final workoutExercise in exercises)
      if (!workoutExercise.skipped || workoutExercise.logged.isNotEmpty) workoutExercise,
  ];

  Map<String, Object?> toJson() => {
    'id': id,
    'planId': planId,
    'routineId': routineId,
    'planNameSnapshot': planNameSnapshot,
    'routineNameSnapshot': routineNameSnapshot,
    'localDate': localDate,
    // UTC, so a flight to another time zone does not move them.
    'startedAt': startedAt.toUtc().toIso8601String(),
    'finishedAt': finishedAt?.toUtc().toIso8601String(),
    'lastSetAt': ?lastSetAt?.toUtc().toIso8601String(),
    'exercises': [for (final exercise in exercises) exercise.toJson()],
    if (repeat) 'repeat': true,
  };

  factory Workout.fromJson(Map<String, Object?> json) {
    final startedAt = DateTime.parse(json['startedAt'] as String).toLocal();
    final finishedAt = json['finishedAt'] as String?;
    final lastSetAt = json['lastSetAt'] as String?;
    final planId = json['planId'] as String?;
    final savedName = json['routineNameSnapshot'] as String? ?? 'Workout';
    return Workout(
      id: json['id'] as String,
      planId: planId,
      routineId: json['routineId'] as String?,
      planNameSnapshot: json['planNameSnapshot'] as String?,
      routineNameSnapshot: planId == null && savedName == _oldOneTimeName ? oneTimeName : savedName,
      localDate: _day(json['localDate']) ?? dayKey(startedAt),
      startedAt: startedAt,
      finishedAt: finishedAt == null ? null : DateTime.parse(finishedAt).toLocal(),
      lastSetAt: lastSetAt == null ? null : DateTime.parse(lastSetAt).toLocal(),
      exercises: [
        for (final exercise in (json['exercises'] as List? ?? const []))
          WorkoutExercise.fromJson((exercise as Map).cast<String, Object?>()),
      ],
      repeat: json['repeat'] == true,
    );
  }
}

// ---------- reading odd values of an edited or damaged file ----------

/// The whole number [json] holds, kept between [min] and [max]; [or] when there is none.
int _whole(Object? json, {required int or, required int min, int max = 1 << 31}) {
  final number = json as num?;
  if (number == null || !number.isFinite) return or.clamp(min, max);
  return number.toInt().clamp(min, max);
}

/// A weight, count, time or distance: never negative or infinite.
double? _amount(Object? json) {
  final number = (json as num?)?.toDouble();
  return number == null || !number.isFinite || number < 0 ? null : number;
}

double? _loggedKg(Object? json) {
  final kg = _amount(json);
  return kg == null ? null : withoutPoundError(kg);
}

String? _day(Object? json) => isDayKey(json) ? json as String : null;

T _enumByName<T extends Enum>(List<T> values, Object? name, T fallback) =>
    values.firstWhere((value) => value.name == name, orElse: () => fallback);
