import 'package:flutter/foundation.dart';

import '../logic/builder_answers.dart';
import 'app_data.dart';
import 'day.dart';
import 'exercise_setup.dart';
import 'models.dart';

const schemaVersion = 2;

/// A file written by a newer Gym Pal (still a FormatException for load).
class NewerVersionException extends FormatException {
  const NewerVersionException() : super('Update Gym Pal to restore this file');
}

/// The saved file's format: how [AppData] becomes JSON and comes back.
mixin StateJson on AppData {
  Map<String, Object?> toJson() => {
    'schemaVersion': schemaVersion,
    'customExercises': [
      for (final exercise in exercises.values)
        if (exercise.custom) exercise.toJson(),
    ],
    'plans': [for (final plan in plans) plan.toJson()],
    'routines': [for (final routine in routines.values) routine.toJson()],
    'workouts': [for (final workout in workouts) workout.toJson()],
    'active': active?.toJson(),
    'theme': theme,
    'restAlert': restAlert,
    'keepScreenOn': keepScreenOn,
    'units': units,
    'lastBackupOn': lastBackupOn,
    'exerciseOverrides': overrides,
    'defaultRest': defaultRest,
    'builderAnswers': builderAnswers.toJson(),
  };

  /// Replaces the data with what [json] holds. Throws [NewerVersionException] for a
  /// newer file and other errors for bad values; the data is then half replaced.
  @protected
  void readJson(Map<String, Object?> json) {
    final version = (json['schemaVersion'] as num?)?.toInt() ?? 1;
    if (version > schemaVersion) throw const NewerVersionException();

    for (final exercise in _objects(json, 'customExercises').map(Exercise.fromJson)) {
      final isInLibrary = exercises[exercise.id]?.custom == false;
      if (!isInLibrary) exercises[exercise.id] = exercise;
    }
    plans
      ..clear()
      ..addAll(_objects(json, 'plans').map(Plan.fromJson));
    routines
      ..clear()
      ..addEntries(_objects(json, 'routines').map(Routine.fromJson).map((routine) => MapEntry(routine.id, routine)));
    workouts
      ..clear()
      ..addAll(_objects(json, 'workouts').map(Workout.fromJson));

    _readPreferences(json);
    _readExerciseSettings(json);

    final activeJson = json['active'];
    active = activeJson == null ? null : Workout.fromJson((activeJson as Map).cast<String, Object?>());

    _dropUnknownExercises();
    _dropDanglingRoutineIds();
  }

  void _readPreferences(Map<String, Object?> json) {
    final savedTheme = json['theme'];
    theme = savedTheme is String ? savedTheme : 'system';

    final savedAlert = json['restAlert'];
    final isKnownAlert = const ['vibrate', 'sound', 'both'].contains(savedAlert);
    restAlert = isKnownAlert ? savedAlert as String : 'both';

    keepScreenOn = json['keepScreenOn'] != false;

    final savedUnits = json['units'];
    if (savedUnits is String && (savedUnits == 'kg' || savedUnits == 'lb')) units = savedUnits;

    final savedBackupDay = json['lastBackupOn'];
    lastBackupOn = isDayKey(savedBackupDay) ? savedBackupDay as String : null;
    builderAnswers = BuilderAnswers.fromJson(json['builderAnswers']);
  }

  void _readExerciseSettings(Map<String, Object?> json) {
    final savedOverrides = json['exerciseOverrides'] as Map? ?? const {};
    // Copied eagerly so a bad value fails here, not later inside exercise().
    overrides
      ..clear()
      ..addAll({
        for (final MapEntry(key: exerciseId, value: settings) in savedOverrides.entries)
          if (exercises.containsKey(exerciseId))
            exerciseId as String: {
              for (final MapEntry(key: name, :value) in (settings as Map).entries)
                if ((value as num).isFinite && value > 0) name as String: value,
            },
      });

    final savedRest = json['defaultRest'] as Map? ?? const {};
    defaultRest
      ..clear()
      ..addAll({
        for (final MapEntry(key: category, value: seconds) in savedRest.entries)
          if (restBaseline.containsKey(category)) category as String: clampRestSeconds((seconds as num).toInt()),
      });
  }

  /// Repair: exercises the library no longer has leave routines and the active
  /// workout. Logged sets always stay (see ExerciseSetup.exercise).
  void _dropUnknownExercises() {
    for (final routine in routines.values) {
      routine.exercises.removeWhere((slot) => !exercises.containsKey(slot.exerciseId));
    }
    active?.exercises.removeWhere(
      (workoutExercise) => workoutExercise.logged.isEmpty && !exercises.containsKey(workoutExercise.exerciseId),
    );
  }

  /// Repair: a plan only lists routines that exist, each routine once and in one plan,
  /// its nextRoutineId is one of them, and a plan left without routines goes.
  void _dropDanglingRoutineIds() {
    final listedIds = <String>{};
    for (final plan in plans) {
      plan.routineIds.removeWhere((id) => !routines.containsKey(id) || !listedIds.add(id));
      if (plan.routineIds.isEmpty) continue;
      if (!plan.routineIds.contains(plan.nextRoutineId)) plan.nextRoutineId = plan.routineIds.first;
    }
    plans.removeWhere((plan) => plan.routineIds.isEmpty);
  }
}

List<Map<String, Object?>> _objects(Map<String, Object?> json, String key) => [
  for (final object in json[key] as List? ?? const []) (object as Map).cast<String, Object?>(),
];
