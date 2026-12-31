import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../logic/builder_answers.dart';
import 'app_data.dart';
import 'day.dart';
import 'exercise_setup.dart';
import 'models.dart';
import 'plan_actions.dart';
import 'state_json.dart';
import 'storage.dart';
import 'workout_actions.dart';

enum _Preference { theme, restAlert, keepScreenOn, units, builderAnswers }

/// A parsed backup file, not yet applied (see [AppState.parseBackup]).
typedef Backup = ({AppState data, DateTime? exportedAt});

/// App state: the data and its actions, saved to [storage] on every change.
/// This file holds loading, saving, backup and restore, and the preferences.
class AppState extends AppData with StateJson, ExerciseSetup, PlanActions, WorkoutActions {
  AppState(this.storage, {super.clock}) : super(units: defaultUnits);

  final Storage storage;

  /// From the locale (lb in the US); tests pin it to kg in flutter_test_config.dart.
  static String defaultUnits = PlatformDispatcher.instance.locale.countryCode == 'US' ? 'lb' : 'kg';

  /// Set by the shell to go back to Train after [resetData].
  void Function()? onReset;

  /// Called by the shell at midnight and on resume so "today" re-renders.
  void tick() => notifyListeners();

  // ---------- load ----------

  /// Set when the saved file could not be read (see [copyKept] and [savesBlocked]).
  Object? loadError;

  /// The unreadable file was kept aside (gympal.bad-(millis).json) before starting fresh.
  bool copyKept = false;

  /// True when the saved file could be neither read nor kept aside: nothing is
  /// written until [retryRead] succeeds (or restore/reset replace it), so the real
  /// file is never overwritten.
  bool savesBlocked = false;

  /// The last write failed (a full phone); the next change or app pause tries again.
  bool saveFailed = false;

  /// Changed by the user while [savesBlocked]: [retryRead] keeps these over the file's.
  final _changedWhileBlocked = <_Preference>{};

  /// Never throws: main() awaits it before runApp.
  Future<void> load() async {
    loadError = null;
    copyKept = false;
    savesBlocked = false;

    String? raw;
    try {
      raw = await storage.read();
    } catch (e) {
      debugPrint('Read failed, starting empty: $e');
      loadError = e;
      savesBlocked = true;
    }
    if (raw != null) await _loadFrom(raw);
    notifyListeners();
  }

  Future<void> _loadFrom(String raw) async {
    try {
      readJson(jsonDecode(raw) as Map<String, Object?>);
    } catch (e) {
      debugPrint('Load failed, starting empty: $e');
      loadError = e;
      _startEmpty();
      if (!await _keepAside(raw)) savesBlocked = true;
    }
  }

  void _startEmpty() {
    _clearTrainingData();
    overrides.clear();
    defaultRest.clear();
    theme = 'system';
    restAlert = 'both';
    keepScreenOn = true;
    units = defaultUnits;
    lastBackupOn = null;
    builderAnswers = BuilderAnswers.defaults;
  }

  void _clearTrainingData() {
    exercises.removeWhere((_, exercise) => exercise.custom);
    plans.clear();
    routines.clear();
    workouts.clear();
    active = null;
  }

  /// Copies the unreadable file's content next to it. False when that failed too.
  Future<bool> _keepAside(String raw) async {
    try {
      await storage.backup(raw);
      copyKept = true;
      return true;
    } catch (e) {
      debugPrint('Keeping the unreadable file failed: $e');
      return false;
    }
  }

  /// While [savesBlocked], reads the saved file again (resume, every save). Once it
  /// reads, its data is added to what was entered since and saving resumes; a file
  /// that reads but can't be parsed is kept aside first.
  Future<void> retryRead() async {
    if (!savesBlocked) return;

    final String? raw;
    try {
      raw = await storage.read();
    } catch (_) {
      return;
    }
    if (!savesBlocked) return; // restored or reset while it was read
    if (raw != null) {
      try {
        final json = (jsonDecode(raw) as Map).cast<String, Object?>();
        _addFrom(_parse(json));
      } catch (_) {
        if (!await _keepAside(raw)) return;
      }
    }
    savesBlocked = false;
    changed();
  }

  /// Adds what [saved] has and this session lacks; objects already on screen stay as they are.
  void _addFrom(AppState saved) {
    exercises.addAll({...saved.exercises, ...exercises});
    routines.addAll({...saved.routines, ...routines});

    final newPlans = [...plans];
    final planIds = {for (final plan in plans) plan.id};
    plans.insertAll(0, saved.plans.where((plan) => !planIds.contains(plan.id)));
    for (final plan in newPlans) {
      plan.name = uniquePlanName(plan.name, except: plan);
    }

    final newWorkouts = [...workouts, ?active];
    final workoutIds = {for (final workout in workouts) workout.id};
    workouts.insertAll(0, saved.workouts.where((workout) => !workoutIds.contains(workout.id)));
    _takeActive(saved.active);
    newWorkouts.forEach(remarkPrsOf);

    for (final MapEntry(key: exerciseId, value: savedSettings) in saved.overrides.entries) {
      overrides[exerciseId] = {...savedSettings, ...?overrides[exerciseId]};
    }
    defaultRest.addAll({...saved.defaultRest, ...defaultRest});
    lastBackupOn ??= saved.lastBackupOn;
    _takePreferences(saved, except: _changedWhileBlocked);
  }

  /// With another workout going on by now, [savedActive] is closed with the sets it has.
  void _takeActive(Workout? savedActive) {
    if (active == null) {
      active = savedActive;
      return;
    }
    if (savedActive == null || !savedActive.counts) return;
    savedActive.finishedAt = savedActive.startedAt; // when its last set was logged is not known
    savedActive.exercises.removeWhere((workoutExercise) => workoutExercise.logged.isEmpty);
    workouts.add(savedActive);
  }

  void _takePreferences(AppState other, {Set<_Preference> except = const {}}) {
    if (!except.contains(_Preference.theme)) theme = other.theme;
    if (!except.contains(_Preference.restAlert)) restAlert = other.restAlert;
    if (!except.contains(_Preference.keepScreenOn)) keepScreenOn = other.keepScreenOn;
    if (!except.contains(_Preference.units)) units = other.units;
    if (!except.contains(_Preference.builderAnswers)) builderAnswers = other.builderAnswers;
  }

  /// Parsing into a throwaway state keeps this one untouched when [json] is bad.
  static AppState _parse(Map<String, Object?> json) => AppState(MemoryStorage())..readJson(json);

  // ---------- save ----------

  Future<void>? _pendingSave;
  bool _hasUnsavedChanges = false;

  @override
  @protected
  void changed() {
    notifyListeners();
    _hasUnsavedChanges = true;
    _pendingSave ??= _save();
  }

  /// Waits for pending writes (tests, app pause); retries a failed save.
  Future<void> flush() {
    if (_hasUnsavedChanges) _pendingSave ??= _save();
    return _pendingSave ?? Future.value();
  }

  Future<void> _save() async {
    await null; // a failure before the first wait would clear _pendingSave before it is set
    try {
      if (savesBlocked) await retryRead();
      while (_hasUnsavedChanges && !savesBlocked) {
        _hasUnsavedChanges = false;
        await storage.write(jsonEncode(toJson()));
        _setSaveFailed(false);
      }
    } catch (e) {
      _hasUnsavedChanges = true; // the next change retries the write
      debugPrint('Save failed: $e');
      _setSaveFailed(true);
    } finally {
      _pendingSave = null;
    }
  }

  void _setSaveFailed(bool failed) {
    if (saveFailed == failed) return;
    saveFailed = failed;
    notifyListeners();
  }

  // ---------- backup, restore and reset ----------

  /// The backup file's content: the full state plus when it was made.
  String backupJson() => jsonEncode({...toJson(), 'exportedAt': now.toUtc().toIso8601String()});

  void markBackedUp() {
    lastBackupOn = dayKey(today);
    changed();
  }

  /// Parses a backup file without touching this state. Throws [NewerVersionException]
  /// for a newer file and FormatException (or a type error) for anything else.
  static Backup parseBackup(String raw) {
    final json = jsonDecode(raw);
    if (json is! Map || json['schemaVersion'] is! num || json['workouts'] is! List) {
      throw const FormatException('Not a Gym Pal backup');
    }
    final data = _parse(json.cast<String, Object?>());
    final exportedAt = DateTime.tryParse(json['exportedAt'] as String? ?? '');
    return (data: data, exportedAt: exportedAt?.toLocal());
  }

  /// Replaces everything with [backup] at once; this phone's active workout is dropped.
  void restore(Backup backup) {
    final restored = backup.data;
    _clearTrainingData();
    exercises.addEntries(restored.exercises.entries.where((entry) => entry.value.custom));
    plans.addAll(restored.plans);
    routines.addAll(restored.routines);
    workouts.addAll(restored.workouts);
    // A backup made mid-workout brings that workout back, so its sets are not lost.
    if (restored.active?.counts == true) active = restored.active;

    overrides
      ..clear()
      ..addAll(restored.overrides);
    defaultRest
      ..clear()
      ..addAll(restored.defaultRest);
    lastBackupOn = restored.lastBackupOn ?? lastBackupOn;
    _takePreferences(restored);

    savesBlocked = false; // the user confirmed replacing everything, the unreadable file too
    changed();
  }

  /// Clears plans, routines, workouts, custom exercises and the active workout.
  /// Preferences (theme, units, workout settings, exercise settings) stay.
  void resetData() {
    _clearTrainingData();
    overrides.removeWhere((exerciseId, _) => !exercises.containsKey(exerciseId));
    savesBlocked = false; // the user confirmed replacing everything, the unreadable file too
    changed();
    onReset?.call();
  }

  // ---------- preferences ----------

  void _preferenceChanged(_Preference preference) {
    if (savesBlocked) _changedWhileBlocked.add(preference);
    changed();
  }

  void setTheme(String theme) {
    this.theme = theme;
    _preferenceChanged(_Preference.theme);
  }

  void setUnits(String units) {
    assert(units == 'kg' || units == 'lb');
    this.units = units;
    _preferenceChanged(_Preference.units);
  }

  void setWorkoutPrefs({String? alert, bool? screenOn}) {
    if (alert != null) {
      restAlert = alert;
      _preferenceChanged(_Preference.restAlert);
    }
    if (screenOn != null) {
      keepScreenOn = screenOn;
      _preferenceChanged(_Preference.keepScreenOn);
    }
  }

  void setBuilderAnswers(BuilderAnswers answers) {
    builderAnswers = answers;
    _preferenceChanged(_Preference.builderAnswers);
  }

  // ---------- workouts ----------

  @visibleForTesting
  void debugAddWorkout(Workout workout) {
    workouts.add(workout);
    changed();
  }
}
