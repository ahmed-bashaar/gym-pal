import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../logic/personal_records.dart';
import '../logic/routine_slots.dart';
import '../logic/schedule.dart';
import '../logic/targets.dart';
import 'app_data.dart';
import 'day.dart';
import 'exercise_setup.dart';
import 'models.dart';

/// Sets one or more values of a set.
typedef SetChange = void Function(LoggedSet loggedSet);

/// The workout in progress, from start to finish, and changes to finished ones.
mixin WorkoutActions on AppData, ExerciseSetup {
  // ---------- start and finish ----------

  /// [repeat]: Repeat from History, which never moves the rotation.
  Workout startWorkout({Plan? plan, Routine? routine, bool repeat = false}) {
    assert(active == null, 'only one workout at a time');
    final workout = Workout(
      id: newId('w'),
      planId: plan?.id,
      routineId: routine?.id,
      planNameSnapshot: plan?.name,
      routineNameSnapshot: routine?.name ?? Workout.oneTimeName,
      localDate: dayKey(today),
      startedAt: now,
      repeat: repeat,
      exercises: [
        for (final slot in routine?.exercises ?? const <RoutineExercise>[])
          WorkoutExercise(slot.exerciseId, planned: slot.sets),
      ],
    );
    _noteOccurrences(workout);
    active = workout;
    changed();
    return workout;
  }

  /// Saves the active workout. A workout with 0 logged sets is dropped.
  Workout? finishActive() {
    final workout = active;
    if (workout == null) return null;
    active = null;
    if (!workout.counts) {
      changed();
      return null;
    }

    workout.finishedAt = workout.endIfFinished(now);
    _noteOccurrences(workout);
    workout.exercises.removeWhere((workoutExercise) => workoutExercise.logged.isEmpty);
    workouts.add(workout);
    final trainedPlan = plan(workout.planId);
    if (trainedPlan != null) advanceRotation(trainedPlan, workout);
    changed();
    return workout;
  }

  /// Notes which entry of its routine each exercise follows, where the routine has it more than once: a swap
  /// or an exercise left out would shift the count in [occurrenceOf].
  void _noteOccurrences(Workout workout) {
    final slots = routines[workout.routineId]?.exercises ?? const <RoutineExercise>[];
    for (final workoutExercise in workout.exercises) {
      final isRepeated = slots.where((slot) => slot.exerciseId == workoutExercise.exerciseId).length > 1;
      workoutExercise.occurrence = isRepeated ? occurrenceOf(workoutExercise, workout) : null;
    }
  }

  /// "Not this one?" and Discard: drops the workout, changes nothing.
  void dropActive() {
    active = null;
    changed();
  }

  // ---------- targets ----------

  /// [occurrence]: see [occurrenceOf].
  Target targetFor(String exerciseId, {RoutineExercise? slot, String? planId, int occurrence = 0}) => target(
    exercise(exerciseId),
    slot ?? RoutineExercise(exerciseId),
    workouts,
    planId: planId,
    occurrence: occurrence,
    units: units,
  );

  Target activeTarget(WorkoutExercise workoutExercise) {
    final exerciseId = workoutExercise.exerciseId;
    final occurrence = occurrenceOf(workoutExercise, active!);
    return targetFor(
      exerciseId,
      slot: slotFor(active!, exerciseId, occurrence: occurrence),
      planId: active!.planId,
      occurrence: occurrence,
    );
  }

  /// Routine slot for an exercise of [workout] (rep range, start weight).
  RoutineExercise slotFor(Workout workout, String exerciseId, {int occurrence = 0}) =>
      slotIn(routines[workout.routineId], exerciseId, occurrence: occurrence) ?? RoutineExercise(exerciseId);

  // ---------- sets ----------

  /// Logs a set and returns it (pr is set).
  LoggedSet logSet(WorkoutExercise workoutExercise, LoggedSet loggedSet) {
    workoutExercise.logged.add(loggedSet);
    active!.markSetLogged(now);
    _remarkPrs(workoutExercise.exerciseId, active!);
    changed();
    return loggedSet;
  }

  /// [inWorkout]: the finished workout holding [loggedSet] (History edits); defaults to the active one.
  void editSet(WorkoutExercise workoutExercise, LoggedSet loggedSet, SetChange change, {Workout? inWorkout}) {
    change(loggedSet);
    _remarkPrs(workoutExercise.exerciseId, (inWorkout ?? active)!);
    changed();
  }

  /// [inWorkout] as for [editSet]; a finished workout keeps no exercise without sets. Returns the undo.
  VoidCallback deleteSet(WorkoutExercise workoutExercise, LoggedSet loggedSet, {Workout? inWorkout}) {
    final workout = (inWorkout ?? active)!;
    final setIndex = workoutExercise.logged.indexOf(loggedSet);
    final exerciseIndex = workout.exercises.indexOf(workoutExercise);

    workoutExercise.logged.remove(loggedSet); // the planned count stays, so the set re-opens
    if (inWorkout != null && workoutExercise.logged.isEmpty) inWorkout.exercises.remove(workoutExercise);
    loggedSet.pr = false;
    _remarkPrs(workoutExercise.exerciseId, workout);
    changed();
    return () => _putSetBack(workout, exerciseIndex, workoutExercise, setIndex, loggedSet);
  }

  /// Does nothing once the workout is gone, or the exercise was swapped in the one in progress.
  void _putSetBack(
    Workout workout,
    int exerciseIndex,
    WorkoutExercise workoutExercise,
    int setIndex,
    LoggedSet loggedSet,
  ) {
    final isActive = workout == active;
    if (!isActive && !workouts.contains(workout)) return;

    final exercises = workout.exercises;
    if (!exercises.contains(workoutExercise)) {
      if (isActive) return;
      exercises.insert(math.min(exerciseIndex, exercises.length), workoutExercise);
    }
    workoutExercise.logged.insert(math.min(setIndex, workoutExercise.logged.length), loggedSet);
    _remarkPrs(workoutExercise.exerciseId, workout);
    changed();
  }

  void addSet(WorkoutExercise workoutExercise) {
    workoutExercise.planned++;
    changed();
  }

  // ---------- exercises of the active workout ----------

  void addExercises(List<String> exerciseIds) {
    for (final id in exerciseIds) {
      active!.exercises.add(WorkoutExercise(id, planned: newSlot(exercise(id)).sets));
    }
    changed();
  }

  void skipExercise(WorkoutExercise workoutExercise) {
    workoutExercise.skipped = true;
    changed();
  }

  /// Replaces [workoutExercise] in the active workout with [newExerciseId] (same
  /// planned sets), and with [always] also in its routine. Only before a set is
  /// logged; returns false otherwise.
  bool swapExercise(WorkoutExercise workoutExercise, String newExerciseId, {bool always = false}) {
    final workout = active;
    if (workout == null || workoutExercise.logged.isNotEmpty) return false;
    final index = workout.exercises.indexOf(workoutExercise);
    if (index < 0) return false;

    final routine = routines[workout.routineId];
    if (always && routine != null) {
      final slot = slotIn(routine, workoutExercise.exerciseId, occurrence: occurrenceOf(workoutExercise, workout));
      _swapInRoutine(routine, slot, newExerciseId);
    }
    workout.exercises[index] = WorkoutExercise(newExerciseId, planned: workoutExercise.planned);
    changed();
    return true;
  }

  void _swapInRoutine(Routine routine, RoutineExercise? oldSlot, String newExerciseId) {
    if (oldSlot == null) return;
    // The start weight belonged to the old exercise, so it is not carried over.
    routine.exercises[routine.exercises.indexOf(oldSlot)] = RoutineExercise(
      newExerciseId,
      sets: oldSlot.sets,
      repsMin: oldSlot.repsMin,
      repsMax: oldSlot.repsMax,
    );
  }

  // ---------- finished workouts ----------

  /// Deletes a finished workout; returns it for Undo. Never moves the rotation.
  Workout deleteWorkout(Workout workout) {
    workouts.remove(workout);
    remarkPrsOf(workout);
    changed();
    return workout;
  }

  void restoreWorkout(Workout workout) {
    workouts.add(workout);
    remarkPrsOf(workout);
    changed();
  }

  @protected
  void remarkPrsOf(Workout workout) {
    final exerciseIds = {for (final workoutExercise in workout.exercises) workoutExercise.exerciseId};
    for (final id in exerciseIds) {
      _remarkPrs(id, workout);
    }
  }

  void _remarkPrs(String exerciseId, Workout workout) =>
      remarkPrs(exercise(exerciseId), changed: workout, finished: workouts, active: active);
}
