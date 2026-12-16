import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/seed.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/logic/targets.dart';
import 'package:gym_pal/screens/finish.dart';

class _FlakyStorage extends MemoryStorage {
  bool fail = true;
  @override
  Future<void> write(String d) async {
    if (fail) throw const FileSystemLikeError();
    return super.write(d);
  }
}

class FileSystemLikeError implements Exception {
  const FileSystemLikeError();
}

void main() {
  test('a failed save is retried on the next change', () async {
    final mem = _FlakyStorage();
    final st = AppState(mem, clock: () => DateTime(2026, 12, 18, 10));
    st.addStarter(starters.first);
    await st.flush(); // no unhandled error
    expect(mem.data, isNull);
    mem.fail = false;
    st.setTheme('dark');
    await st.flush();
    expect(mem.data, contains('Full Body'));
  });

  group('PR recompute', () {
    late AppState st;
    late Workout w;
    late WorkoutExercise e;
    setUp(() {
      st = AppState(MemoryStorage(), clock: () => DateTime(2026, 12, 18, 10));
      final p = st.addStarter(starters.first);
      final r = st.nextRoutine(p);
      final old = st.startWorkout(plan: p, routine: r);
      st.logSet(old.exercises.first, LoggedSet(weight: 70, reps: 8));
      st.finishActive();
      w = st.startWorkout(plan: p, routine: r);
      e = w.exercises.first;
    });

    test('only the best set of a session keeps pr', () {
      final a = st.logSet(e, LoggedSet(weight: 80, reps: 8));
      expect(a.pr, isTrue);
      final b = st.logSet(e, LoggedSet(weight: 85, reps: 8));
      expect([a.pr, b.pr], [false, true]);
      st.logSet(e, LoggedSet(weight: 85, reps: 8)); // a tie keeps the first
      expect(b.pr, isTrue);
      expect(e.logged.where((s) => s.pr), hasLength(1));
    });

    test('edit and delete move pr back', () {
      final a = st.logSet(e, LoggedSet(weight: 80, reps: 8));
      final b = st.logSet(e, LoggedSet(weight: 85, reps: 8));
      st.editSet(e, b, weight: 60);
      expect([a.pr, b.pr], [true, false]);
      st.editSet(e, b, weight: 90);
      st.deleteSet(e, b);
      expect(a.pr, isTrue);
    });

    test('History edits recompute that workout', () {
      final a = st.logSet(e, LoggedSet(weight: 80, reps: 8));
      final b = st.logSet(e, LoggedSet(weight: 85, reps: 8));
      final done = st.finishActive()!;
      st.editSet(e, b, weight: 50, inWorkout: done);
      expect([a.pr, b.pr], [true, false]);
      st.deleteSet(e, a, inWorkout: done);
      expect(b.pr, isFalse);
    });
  });

  test('updateRoutine takes the workout exercises and keeps known settings', () {
    final st = AppState(MemoryStorage(), clock: () => DateTime(2026, 12, 18, 10));
    final p = st.addStarter(starters.first);
    final r = st.nextRoutine(p);
    final kept = r.exercises.first;
    final w = st.startWorkout(plan: p, routine: r);
    st.logSet(w.exercises.first, LoggedSet(weight: 20, reps: 10));
    st.addExercises(['plank']);
    st.logSet(w.exercises.last, LoggedSet(seconds: 30));
    for (final e in w.exercises.skip(1).take(w.exercises.length - 3)) {
      st.skipExercise(e);
    }
    final ks = AppState.keptExercises(w);
    st.finishActive();
    st.updateRoutine(r, ks);
    // Skipped ones go; the unlogged one that was not skipped stays.
    expect(r.exercises.map((x) => x.exerciseId), [kept.exerciseId, ks[1].exerciseId, 'plank']);
    expect(identical(r.exercises.first, kept), isTrue);
  });

  group('next time words', () {
    final bench = library.firstWhere((x) => x.type == SetType.weightReps);
    final sets = [LoggedSet(weight: 82.5, reps: 8)];
    test('weight up', () {
      expect(nextTimeWords(bench, sets, const Target(weight: 85, reps: 8, firstTime: false, up: true)),
          'next time 85 kg');
    });
    test('reps up', () {
      expect(nextTimeWords(bench, sets, const Target(weight: 82.5, reps: 9, firstTime: false, up: true)),
          'same weight, aim for +1 rep');
    });
    test('hold', () {
      final hold = library.firstWhere((x) => x.type == SetType.hold);
      expect(nextTimeWords(hold, [LoggedSet(seconds: 45)], const Target(seconds: 50, firstTime: false)),
          'next time 0:50');
    });
  });
}
