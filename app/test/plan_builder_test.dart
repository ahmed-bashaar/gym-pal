import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/builder_exercises.dart';
import 'package:gym_pal/data/exercise_library.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/muscle_map.dart';
import 'package:gym_pal/data/starter_plans.dart';
import 'package:gym_pal/data/storage.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/logic/builder_answers.dart';
import 'package:gym_pal/logic/plan_builder.dart';

const _gearSets = <String, Set<Gear>>{
  'nothing': {},
  'dumbbells only': {Gear.dumbbells},
  'dumbbells+bench+bar': {Gear.dumbbells, Gear.bench, Gear.pullupBar},
  'barbell+rack+bench': {Gear.barbell, Gear.rack, Gear.bench},
  'kettlebells only': {Gear.kettlebells},
  'kettlebells+bar': {Gear.kettlebells, Gear.pullupBar},
  'machines only': {Gear.machines},
  'full gym': {...Gear.values},
};

void main() {
  test('builder metadata covers only library exercises, all but the ones left out', () {
    final ids = {for (final e in library) e.id};
    expect(ids.containsAll(builderMeta.keys), isTrue);
    expect(ids.difference(builderMeta.keys.toSet()), {
      'ab-wheel',
      'jump-rope',
      'box-jump',
      'burpee',
      'preacher-curl',
      'ez-bar-curl',
    });
    expect(ids.every(muscleMap.containsKey), isTrue);
    expect(builderMeta['farmers-carry']!.fits({Gear.kettlebells}), isTrue);
    expect(builderMeta['farmers-carry']!.fits({Gear.dumbbells}), isTrue);
    expect(builderMeta['farmers-carry']!.fits({Gear.barbell}), isFalse);
    expect(builderMeta['bench-press']!.gear, {Gear.barbell, Gear.rack, Gear.bench});
    expect(builderMeta['pull-up']!.gear, {Gear.pullupBar});
    expect(builderMeta['incline-db-press']!.gear, {Gear.dumbbells, Gear.bench});
  });

  test('every combination gives a valid plan that takes about the time asked for', () {
    final appState = AppState(MemoryStorage());
    for (final MapEntry(key: label, value: gear) in _gearSets.entries) {
      for (var days = 2; days <= 6; days++) {
        for (final mins in BuilderAnswers.minutesChoices) {
          for (final goal in Goal.values) {
            for (final exp in Experience.values) {
              final a = BuilderAnswers(
                gear: gear,
                daysPerWeek: days,
                sessionMinutes: mins,
                goal: goal,
                experience: exp,
              );
              final why = '$label $days d $mins min ${goal.name} ${exp.name}';
              final d = buildPlan(a);
              expect(d.routines, hasLength(days), reason: why);
              expect(d.aim, days, reason: why);
              expect(d.name, endsWith(' · $days days'), reason: why);
              for (final (name, exs) in d.routines) {
                final strengthCount = exs.length - (goal == Goal.fitness ? 1 : 0);
                expect(strengthCount, inInclusiveRange(3, 7), reason: '$why $name');
                final routine = Routine(id: 'r', planId: 'p', name: name, exercises: exs);
                final tolerance = strengthCount == 7 ? 11 : 6; // a day has no more than 7 exercises
                expect(appState.estimateMinutes(routine), closeTo(mins, tolerance), reason: '$why $name');
                expect({for (final e in exs) e.exerciseId}, hasLength(exs.length), reason: '$why $name duplicates');
                for (final e in exs) {
                  expect(builderMeta[e.exerciseId]!.fits(gear), isTrue, reason: '$why $name ${e.exerciseId}');
                  expect(e.sets, inInclusiveRange(1, 10));
                  expect(e.repsMin, lessThanOrEqualTo(e.repsMax));
                  final type = library.firstWhere((x) => x.id == e.exerciseId).type;
                  if (type == SetType.hold) expect(e.start, isNotNull, reason: why);
                }
                if (goal == Goal.fitness) expect(builderMeta[exs.last.exerciseId]!.move, Move.cardio, reason: why);
                // New lifters never get a hard move, even when the easy ones run out.
                if (exp == Experience.newbie) {
                  for (final e in exs) {
                    expect(builderMeta[e.exerciseId]!.beginner, isTrue, reason: '$why $name ${e.exerciseId}');
                  }
                }
                // Gear that can't fill a day doesn't turn it into a core session.
                expect(
                  exs.where((e) => builderMeta[e.exerciseId]!.move == Move.core).length,
                  lessThanOrEqualTo(2),
                  reason: '$why $name core',
                );
                // Weighted picks start at a weight that suits the lift; barbells start at the bar.
                for (final e in exs) {
                  final ex = library.firstWhere((x) => x.id == e.exerciseId);
                  if (ex.type == SetType.weightReps) {
                    expect(e.start == null, ex.equipment == Equipment.barbell, reason: '$why ${ex.id}');
                  }
                }
                // Compounds before isolation in the slots that were filled from the plan's own patterns.
                expect(builderMeta[exs.first.exerciseId]!.move, isNot(Move.core), reason: why);
              }
            }
          }
        }
      }
    }
  });

  test('deterministic, splits named, sets by goal', () {
    const a = BuilderAnswers(
      gear: {...Gear.values},
      daysPerWeek: 4,
      sessionMinutes: 60,
      goal: Goal.strength,
      experience: Experience.experienced,
    );
    final d1 = buildPlan(a), d2 = buildPlan(a);
    String dump(Starter d) => jsonEncode([
      for (final (n, e) in d.routines) [n, for (final x in e) x.toJson()],
    ]);
    expect(dump(d1), dump(d2));
    expect(d1.name, 'Upper / Lower · 4 days');
    expect([for (final r in d1.routines) r.$1], ['Upper A', 'Lower A', 'Upper B', 'Lower B']);
    final upper = d1.routines.first.$2;
    expect(upper.first.exerciseId, 'bench-press');
    expect((upper.first.sets, upper.first.repsMin, upper.first.repsMax), (5, 3, 6)); // main compound +1 set
    expect((upper[2].sets, upper[2].repsMin), (4, 3)); // other compound
    expect((upper.last.sets, upper.last.repsMin, upper.last.repsMax), (3, 8, 12)); // isolation
    // A and B differ when alternatives exist.
    expect(
      d1.routines[0].$2.map((e) => e.exerciseId).toSet(),
      isNot(d1.routines[2].$2.map((e) => e.exerciseId).toSet()),
    );

    final newbie = buildPlan(a.copyWith(experience: Experience.newbie));
    expect((newbie.routines.first.$2.first.sets, newbie.routines.first.$2.first.repsMin), (3, 5));
    // Newbies get the beginner-friendly picks.
    for (final (_, exs) in newbie.routines) {
      for (final e in exs) {
        expect(builderMeta[e.exerciseId]!.beginner, isTrue, reason: e.exerciseId);
      }
    }
    expect(buildPlan(a.copyWith(daysPerWeek: 6)).routines.map((r) => r.$1), [
      'Push A',
      'Pull A',
      'Legs A',
      'Push B',
      'Pull B',
      'Legs B',
    ]);
    expect(buildPlan(a.copyWith(daysPerWeek: 5)).routines.map((r) => r.$1), ['Upper', 'Lower', 'Push', 'Pull', 'Legs']);
  });

  test('without gear for a Pull day, 5 and 6 days are upper and lower days; without gear for those, full body', () {
    const a = BuilderAnswers(
      gear: {Gear.dumbbells},
      daysPerWeek: 6,
      sessionMinutes: 75,
      goal: Goal.muscle,
      experience: Experience.newbie,
    );
    final d6 = buildPlan(a);
    expect(d6.name, 'Upper / Lower · 6 days');
    expect(d6.routines.map((r) => r.$1), ['Upper A', 'Lower A', 'Upper B', 'Lower B', 'Upper C', 'Lower C']);
    expect(buildPlan(a.copyWith(daysPerWeek: 5)).routines.map((r) => r.$1), [
      'Upper A',
      'Lower A',
      'Upper B',
      'Lower B',
      'Full body',
    ]);
    // Bodyweight can't fill upper days either (they'd be half core work).
    final bw = buildPlan(a.copyWith(gear: {}, daysPerWeek: 4));
    expect(bw.name, 'Full body · 4 days');
    expect(bw.routines.map((r) => r.$1), ['Full body A', 'Full body B', 'Full body C', 'Full body D']);
    final c = buildPlan(a.copyWith(gear: {}, daysPerWeek: 3)).routines[2].$2;
    expect(c.where((e) => builderMeta[e.exerciseId]!.move == Move.core), hasLength(1));
    expect(c.map((e) => e.exerciseId), contains('inverted-row'));
  });

  test('newbies skip a hard slot; pull days get rear-shoulder work; weights start by lift', () {
    const a = BuilderAnswers(
      gear: {...Gear.values},
      daysPerWeek: 6,
      sessionMinutes: 75,
      goal: Goal.muscle,
      experience: Experience.newbie,
    );
    final d = buildPlan(a);
    final ids = {
      for (final (_, exs) in d.routines)
        for (final e in exs) e.exerciseId,
    };
    expect(ids, isNot(contains('pull-up')));
    expect(ids, isNot(contains('chin-up')));
    final pullA = d.routines[1].$2.map((e) => e.exerciseId);
    expect(pullA, contains('face-pull'));
    expect(pullA, isNot(contains('lateral-raise')));
    expect(
      buildPlan(a.copyWith(experience: Experience.experienced)).routines[1].$2.map((e) => e.exerciseId),
      contains('pull-up'),
    );
    RoutineExercise slot(String id) =>
        [for (final (_, exs) in d.routines) ...exs].firstWhere((e) => e.exerciseId == id);
    expect(slot('lateral-raise').start, 5);
    expect(slot('lat-pulldown').start, 25);
    expect(slot('leg-press').start, 60);
    expect(slot('bench-press').start, isNull); // the bar
  });

  test('kettlebells fill squat, hinge and carry slots; never without them', () {
    const kb = BuilderAnswers(
      gear: {Gear.kettlebells},
      daysPerWeek: 3,
      sessionMinutes: 60,
      goal: Goal.muscle,
      experience: Experience.newbie,
    );
    final d = buildPlan(kb);
    expect(d.kit, Kit.dumbbells);
    final ids = {
      for (final (_, exs) in d.routines)
        for (final e in exs) e.exerciseId,
    };
    expect(ids, containsAll(['kb-goblet-squat', 'kb-swing', 'farmers-carry']));
    final kbIds = {
      for (final e in library)
        if (e.equipment == Equipment.kettlebell) e.id,
    };
    for (final MapEntry(key: label, value: gear) in _gearSets.entries) {
      if (gear.contains(Gear.kettlebells)) continue;
      for (var days = 2; days <= 6; days++) {
        final p = buildPlan(
          BuilderAnswers(
            gear: gear,
            daysPerWeek: days,
            sessionMinutes: 75,
            goal: Goal.muscle,
            experience: Experience.experienced,
          ),
        );
        for (final (_, exs) in p.routines) {
          for (final e in exs) {
            expect(kbIds, isNot(contains(e.exerciseId)), reason: '$label $days');
          }
        }
      }
    }
  });

  test('bodyweight fitness ends with a run', () {
    final d = buildPlan(
      const BuilderAnswers(
        gear: {},
        daysPerWeek: 3,
        sessionMinutes: 30,
        goal: Goal.fitness,
        experience: Experience.newbie,
      ),
    );
    expect(d.kit, Kit.none);
    expect(d.routines.first.$2.last.exerciseId, 'outdoor-run');
    expect(d.routines.first.$2.first.exerciseId, 'bw-squat');
  });

  test('answers JSON round-trips and falls back safely', () {
    const a = BuilderAnswers(
      gear: {Gear.dumbbells, Gear.bench},
      daysPerWeek: 5,
      sessionMinutes: 75,
      goal: Goal.fitness,
      experience: Experience.experienced,
    );
    final b = BuilderAnswers.fromJson(jsonDecode(jsonEncode(a.toJson())));
    expect(b.toJson(), a.toJson());
    expect(BuilderAnswers.fromJson(null).toJson(), BuilderAnswers.defaults.toJson());
    final odd = BuilderAnswers.fromJson({
      'gear': ['laser', 'rack'],
      'daysPerWeek': 9,
      'sessionMinutes': 50,
      'goal': 'x',
    });
    expect(odd.gear, {Gear.rack});
    expect(odd.daysPerWeek, 6);
    expect(odd.sessionMinutes, BuilderAnswers.defaults.sessionMinutes);
    expect(odd.goal, BuilderAnswers.defaults.goal);
  });

  group('store', () {
    late AppState st;
    setUp(() => st = AppState(MemoryStorage(), clock: () => DateTime(2026, 12, 18, 10)));

    test('a draft becomes an in-order plan with the aim; names stay unique', () {
      final d = buildPlan(BuilderAnswers.defaults);
      final p = st.addStarter(d);
      expect(p.when, When.inOrder);
      expect(p.weeklyAim, 3);
      expect(st.routinesOf(p).map((r) => r.name), ['Full body A', 'Full body B', 'Full body C']);
      expect(p.nextRoutineId, p.routineIds.first);
      expect(st.addStarter(d).name, '${d.name} 2');
    });

    test('deleteRoutine moves next to the following one (wraps)', () {
      final p = st.addStarter(buildPlan(BuilderAnswers.defaults));
      final [a, _, c] = st.routinesOf(p);
      p.nextRoutineId = c.id;
      st.deleteRoutine(c);
      expect(p.nextRoutineId, a.id);
    });

    test('savePlan saves everything at once and keeps workouts working', () async {
      final mem = MemoryStorage();
      st = AppState(mem, clock: () => DateTime(2026, 12, 18, 10));
      final p = st.addStarter(buildPlan(BuilderAnswers.defaults));
      final [a, b, c] = st.routinesOf(p);
      // Finish one on A so next is B, then start B.
      st.logSet(st.startWorkout(plan: p, routine: a).exercises.first, LoggedSet(weight: 20, reps: 8));
      st.finishActive();
      expect(p.nextRoutineId, b.id);
      final w = st.startWorkout(plan: p, routine: b);
      st.createPlan('Taken');
      expect(st.savePlan(p, 'taken', [(c.id, 'C', c.exercises)]), isFalse);
      expect(st.savePlan(p, 'Mine', []), isFalse);
      // B is in progress: leaving it out is refused, as the Plan sheet does.
      expect(st.savePlan(p, 'Mine', [(a.id, 'A', a.exercises), (c.id, 'C', c.exercises)]), isFalse);
      expect(p.routineIds, hasLength(3));
      expect(st.routines.containsKey(b.id), isTrue);
      st.logSet(w.exercises.first, LoggedSet(weight: 20, reps: 8));
      expect(st.finishActive(), isNotNull);
      expect(p.nextRoutineId, c.id);

      // Drop B now, reorder, rename, add a new one.
      expect(
        st.savePlan(p, ' Mine ', [
          (c.id, 'Third', [const RoutineExercise('plank', start: 30)]),
          (null, 'New', [const RoutineExercise('push-up'), const RoutineExercise('nope')]),
          (a.id, '', a.exercises),
        ]),
        isTrue,
      );
      expect(p.name, 'Mine');
      expect(p.routineIds.first, c.id);
      expect(p.routineIds.last, a.id);
      expect(p.nextRoutineId, c.id);
      expect(st.routines.containsKey(b.id), isFalse);
      expect(c.name, 'Third');
      expect(a.name, 'Full body A'); // blank name keeps the old one
      expect(st.routines[p.routineIds[1]]!.exercises.map((e) => e.exerciseId), ['push-up']); // unknown ids dropped
      expect(st.workouts.last.routineNameSnapshot, 'Full body B'); // History keeps its snapshot

      st.setBuilderAnswers(BuilderAnswers.defaults.copyWith(daysPerWeek: 5));
      await st.flush();
      final again = AppState(MemoryStorage(mem.data))..load();
      await Future<void>.delayed(Duration.zero);
      expect(again.builderAnswers.daysPerWeek, 5);
      expect(again.plan(p.id)!.routineIds, p.routineIds);
    });
  });
}
