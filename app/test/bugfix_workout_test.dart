import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/starter_plans.dart';
import 'package:gym_pal/data/storage.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/logic/number_format.dart';
import 'package:gym_pal/logic/reminders.dart';
import 'package:gym_pal/platform/notifications.dart';
import 'package:gym_pal/platform/session_file.dart';
import 'package:gym_pal/platform/time_zone.dart';
import 'package:gym_pal/screens/workout.dart';
import 'package:gym_pal/screens/workout_session.dart';
import 'package:gym_pal/ui/app_scope.dart';
import 'package:gym_pal/ui/theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/data/latest.dart' as tzdata;

Starter _starter(String name) => starters.firstWhere((s) => s.name == name);

Widget _app(AppState st, Widget home) => AppScope(
  state: st,
  child: MaterialApp(theme: gpTheme(Brightness.light), home: home),
);

Finder _ci(String s) => find.textContaining(RegExp(RegExp.escape(s), caseSensitive: false));

Future<void> _close(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 6));
}

void main() {
  testWidgets('W1: Undo of a set after the workout is gone does nothing', (t) async {
    final st = AppState(MemoryStorage());
    final p = st.addStarter(starters.first);
    st.startWorkout(plan: p, routine: st.nextRoutine(p));
    await t.pumpWidget(
      _app(
        st,
        Scaffold(
          body: Builder(
            builder: (c) => TextButton(
              onPressed: () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => const WorkoutScreen())),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.tap(find.text('LOG SET 1 OF 3'));
    await t.pump();
    await t.tap(find.byTooltip('Minimize'));
    await t.pumpAndSettle();
    st.dropActive(); // Discard from the Train card, which leaves the snackbar up
    await t.pump();
    expect(_ci('Undo'), findsOneWidget);
    await t.tap(_ci('Undo'));
    await t.pump();
    expect(t.takeException(), isNull);
    await _close(t);
  });

  testWidgets('W2: a skip can be undone, and Add set brings a skipped exercise back', (t) async {
    final st = AppState(MemoryStorage());
    final p = st.addStarter(starters.first);
    final w = st.startWorkout(plan: p, routine: st.nextRoutine(p));
    final first = w.exercises.first;
    await t.pumpWidget(_app(st, const WorkoutScreen()));
    await t.pump();
    await t.tap(find.byTooltip('Can’t do this? Swap'));
    await t.pumpAndSettle();
    await t.tap(_ci('Skip today').last);
    await t.pumpAndSettle();
    expect(first.skipped, isTrue);
    await t.tap(_ci('Undo'));
    await t.pumpAndSettle();
    expect((first.skipped, first.planned), (false, 3));
    expect(find.text('LOG SET 1 OF 3'), findsOneWidget);

    // Skip again, jump back to it and tap Add set.
    // GpButton ignores a second tap within 1 real second.
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1100)));
    await t.tap(find.byTooltip('Can’t do this? Swap'));
    await t.pumpAndSettle();
    await t.tap(_ci('Skip today').last);
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 6)); // let the snackbar go
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Skipped'), 200, scrollable: find.byType(Scrollable).first);
    // "Visible" can still mean just under the pinned Log set bar; move it clear.
    await t.drag(find.byType(Scrollable).first, const Offset(0, -150));
    await t.pumpAndSettle();
    await t.tap(find.text('Skipped'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(_ci('Add set').last, 200, scrollable: find.byType(Scrollable).first);
    await t.tap(_ci('Add set').last);
    await t.pumpAndSettle();
    expect((first.skipped, first.planned), (false, 3));
    expect(find.text('LOG SET 1 OF 3'), findsOneWidget);
    await _close(t);
  });

  testWidgets('W4: a cold start returns to the exercise, rest and draft', (t) async {
    final st = AppState(MemoryStorage());
    final p = st.addStarter(starters.first);
    st.startWorkout(plan: p, routine: st.nextRoutine(p));
    await t.pumpWidget(_app(st, const WorkoutScreen()));
    await t.pump();
    await t.tap(find.text('LOG SET 1 OF 3'));
    await t.pump();
    await t.tap(find.byTooltip('More weight'));
    await t.pump();
    expect(find.text('Next: 22.5 kg × 12'), findsOneWidget);

    // Process killed: in-memory session gone, the sidecar is all that is left.
    await t.pumpWidget(const SizedBox());
    debugColdStartSession();
    await t.pumpWidget(_app(st, const WorkoutScreen()));
    await t.pump(const Duration(seconds: 1));
    await t.pump();
    expect(find.text('Next: 22.5 kg × 12'), findsOneWidget); // rest band and draft are back
    await t.tap(find.byTooltip('Skip rest'));
    await t.pump();

    // The exercise being viewed comes back too.
    await t.scrollUntilVisible(find.text('Bench press'), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('Bench press'));
    await t.pump();
    await t.pumpWidget(const SizedBox());
    debugColdStartSession();
    await t.pumpWidget(_app(st, const WorkoutScreen()));
    await t.pump(const Duration(seconds: 1));
    await t.pump();
    expect(_ci('· 2 of'), findsOneWidget);
    await _close(t);
  });

  testWidgets('W5: a hold that ended long ago asks before logging', (t) async {
    final st = AppState(MemoryStorage());
    final p = st.addStarter(_starter('Core at home'));
    final w = st.startWorkout(plan: p, routine: st.nextRoutine(p)); // plank first
    await t.pumpWidget(_app(st, const WorkoutScreen()));
    await t.pump();
    final target = w.exercises.first.logged.isEmpty ? nextDraft(st, w.exercises.first).seconds! : 0;
    // A hold started 10 minutes ago (e.g. minimized or killed mid-hold).
    await t.pumpWidget(const SizedBox());
    debugColdStartSession();
    sessionFile.write({
      'workoutId': w.id,
      'index': 0,
      'holdStart': DateTime.now().subtract(const Duration(minutes: 10)).millisecondsSinceEpoch,
    });
    await t.pumpWidget(_app(st, const WorkoutScreen()));
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(find.text('Log the hold? ${formatSeconds(target)}'), findsOneWidget);
    expect(w.exercises.first.logged, isEmpty);
    await t.tap(_ci('Discard').last);
    await t.pumpAndSettle();
    expect(w.exercises.first.logged, isEmpty);
    expect(find.text('START HOLD · 1 OF 3'), findsOneWidget);
    await _close(t);
  });

  testWidgets('R7: a hold that ended while minimized asks, even within the grace', (t) async {
    final st = AppState(MemoryStorage());
    final p = st.addStarter(_starter('Core at home'));
    final w = st.startWorkout(plan: p, routine: st.nextRoutine(p)); // plank first
    await t.pumpWidget(_app(st, const WorkoutScreen()));
    await t.pump();
    final target = nextDraft(st, w.exercises.first).seconds!;
    await t.pumpWidget(const SizedBox()); // Minimize
    debugColdStartSession();
    sessionFile.write({
      'workoutId': w.id,
      'index': 0,
      // Ended 12 s ago: inside the 30 s grace, but nobody saw it end.
      'holdStart': DateTime.now().subtract(Duration(seconds: 3 + target + 12)).millisecondsSinceEpoch,
    });
    await t.pumpWidget(_app(st, const WorkoutScreen()));
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(find.text('Log the hold? ${formatSeconds(target)}'), findsOneWidget);
    expect(w.exercises.first.logged, isEmpty);
    await t.tap(_ci('Discard').last);
    await t.pumpAndSettle();
    await _close(t);
  });

  testWidgets('W7: no "Always" for an exercise the routine does not have', (t) async {
    final st = AppState(MemoryStorage());
    final p = st.addStarter(starters.first);
    final w = st.startWorkout(plan: p, routine: st.nextRoutine(p));
    st.swapExercise(w.exercises.first, 'leg-press'); // just today: leg press is not in the routine
    await t.pumpWidget(_app(st, const WorkoutScreen()));
    await t.pump();
    await t.tap(find.byTooltip('Can’t do this? Swap'));
    await t.pumpAndSettle();
    expect(find.textContaining('Always'), findsNothing);
    await _close(t);
  });

  testWidgets('M3: the set-number column keeps "10" on one line at 200% text', (t) async {
    final st = AppState(MemoryStorage());
    final p = st.addStarter(starters.first);
    final w = st.startWorkout(plan: p, routine: st.nextRoutine(p));
    w.exercises.first.planned = 10;
    t.view.physicalSize = const Size(360, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      AppScope(
        state: st,
        child: MaterialApp(
          theme: gpTheme(Brightness.light),
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: const WorkoutScreen(),
        ),
      ),
    );
    await t.pump();
    await t.scrollUntilVisible(find.text('10'), 200, scrollable: find.byType(Scrollable).first);
    final size = t.getSize(find.text('10'));
    expect(size.height, lessThan(size.width * 1.5)); // one line, not "1" over "0"
    expect(t.takeException(), isNull);
    await _close(t);
  });

  test('W6/PLAT-1: legacy and unknown zone ids map to real IANA zones', () {
    tzdata.initializeTimeZones();
    expect(resolveZone('Europe/Berlin', const Duration(hours: 1)).name, 'Europe/Berlin');
    expect(resolveZone('Asia/Calcutta', const Duration(hours: 5, minutes: 30)).name, 'Asia/Kolkata');
    expect(resolveZone('GMT', Duration.zero).name, 'Etc/UTC');
    expect(resolveZone('US/Pacific', const Duration(hours: -8)).name, 'America/Los_Angeles');
    expect(resolveZone('Mars/Base', const Duration(hours: 5)).name, 'Etc/GMT-5'); // reversed sign
    expect(resolveZone('Mars/Base', const Duration(hours: -3)).name, 'Etc/GMT+3');
    final odd = resolveZone('Mars/Base', const Duration(hours: 5, minutes: 45));
    expect(odd.name, isNot('local'));
    expect(odd.timeZone(DateTime.now().millisecondsSinceEpoch).offset, const Duration(hours: 5, minutes: 45));
    for (final id in [
      'Asia/Saigon',
      'Europe/Kiev',
      'America/Buenos_Aires',
      'Asia/Katmandu',
      'Asia/Rangoon',
      'UTC',
      'US/Eastern',
    ]) {
      expect(() => resolveZone(id, Duration.zero), returnsNormally, reason: id);
      expect(
        resolveZone(id, const Duration(hours: 13)).name,
        isNot(startsWith('Etc/GMT-13')),
        reason: id,
      ); // the alias wins over the offset
    }
  });

  test('PLAT-3: iOS keeps the soonest reminders, across plans', () {
    final now = DateTime(2026, 1, 1);
    final list = [
      for (var pi = 0; pi < 4; pi++)
        for (var i = 0; i < 21; i++)
          Reminder(
            id: pi * 100 + i,
            planId: 'p$pi',
            at: now.add(Duration(days: i, hours: pi + 1)),
            title: '',
            body: '',
          ),
    ];
    final kept = soonestReminders(list, iosMaxReminders);
    expect(kept.length, iosMaxReminders);
    expect(kept.map((r) => r.planId).toSet(), {'p0', 'p1', 'p2', 'p3'}); // plan 1 is not starved
    expect(kept.last.at.isBefore(list.firstWhere((r) => r.id == 20).at), isTrue);
  });
}
