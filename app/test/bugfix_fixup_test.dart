import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/seed.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/logic/schedule.dart';
import 'package:gym_pal/logic/units.dart';
import 'package:gym_pal/main.dart';
import 'package:gym_pal/platform/first_run.dart';
import 'package:material_ui/material_ui.dart';

/// Read fails until [readable] is set, like a briefly locked file.
class _FlakyRead extends MemoryStorage {
  _FlakyRead(super.data);
  bool readable = false;
  @override
  Future<String?> read() async => readable ? data : throw StateError('locked');
}

void main() {
  group('R1 week start without app localizations', () {
    test('first weekday comes from the device locale', () {
      expect(localeWeekFirstDay('en_GB'), 0);
      expect(localeWeekFirstDay('en_US'), 6);
      expect(localeWeekFirstDay('de_DE'), 0);
      expect(localeWeekFirstDay('xx_YY'), 6);
    });

    testWidgets('an Arabic phone still lays out left to right in English', (t) async {
      t.platformDispatcher.localesTestValue = [const Locale('ar')];
      addTearDown(t.platformDispatcher.clearAllTestValues);
      firstRun = FirstRun(true);
      final st = AppState(MemoryStorage())..addStarter(starters.first);
      await t.pumpWidget(GymPalApp(state: st));
      await t.pump();
      final ctx = t.element(find.text('Train').first);
      expect(Directionality.of(ctx), TextDirection.ltr);
      expect(MaterialLocalizations.of(ctx).okButtonLabel, 'OK');
      await st.flush();
    });
  });

  group('targets', () {
    late DateTime now;
    late AppState st;
    void bench(List<(double, int)> sets) {
      final w = st.startWorkout();
      st.addExercises(['bench-press']);
      for (final (kg, r) in sets) {
        st.logSet(w.exercises.first, LoggedSet(weight: kg, reps: r));
      }
      st.finishActive();
      now = now.add(const Duration(days: 2));
    }

    setUp(() {
      now = DateTime(2026, 12, 1, 10);
      st = AppState(MemoryStorage(), clock: () => now);
    });

    test('R2: a warm-up set below the working weight does not block progress', () {
      bench([(60, 12), (70, 12), (70, 12), (70, 12)]);
      final t = st.targetFor('bench-press');
      expect(t.up, isTrue);
      expect(t.weight, greaterThan(70));
    });

    test('R5: the +1 rep weight never rounds above the last top weight', () {
      st.setUnits('lb');
      bench([for (var i = 0; i < 3; i++) (fromDisplay(137.5, 'lb'), 8)]);
      final t = st.targetFor('bench-press');
      expect(t.reps, 9);
      expect(toDisplay(t.weight!, 'lb'), closeTo(135, 1e-6));
    });
  });

  group('R3 blocked saves recover', () {
    final good = jsonEncode((AppState(MemoryStorage())..addStarter(starters.first)).toJson());

    test('a later readable file is merged with what was entered meanwhile, then saved', () async {
      final mem = _FlakyRead(good);
      final s = AppState(mem);
      await s.load();
      expect(s.savesBlocked, isTrue);
      final w = s.startWorkout();
      s.addExercises(['bench-press']);
      s.logSet(w.exercises.first, LoggedSet(weight: 60, reps: 8));
      s.finishActive();
      await s.flush();
      expect(mem.data, good); // still unreadable: untouched
      mem.readable = true;
      s.setTheme('dark');
      await s.flush();
      expect(s.savesBlocked, isFalse);
      final saved = AppState(MemoryStorage(mem.data));
      await saved.load();
      expect(saved.plans, hasLength(1)); // the file's own data
      expect(saved.workouts.map((x) => x.id), [w.id]); // and the workout logged while blocked
    });

    test('restoring a backup while blocked replaces the unreadable file', () async {
      final mem = _FlakyRead(good);
      final s = AppState(mem);
      await s.load();
      final b = AppState(MemoryStorage())..setTheme('dark');
      s.restore(AppState.parseBackup(b.backupJson()));
      await s.flush();
      expect(s.savesBlocked, isFalse);
      expect(mem.data, contains('"dark"'));
    });
  });
}
