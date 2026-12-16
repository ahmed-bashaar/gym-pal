import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/seed.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/main.dart';
import 'package:gym_pal/platform/first_run.dart';
import 'package:gym_pal/screens/setup.dart';
import 'package:gym_pal/screens/shell.dart';
import 'package:gym_pal/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(AppState st) => AppScope(
      state: st,
      child: MaterialApp(theme: gpTheme(Brightness.light), home: const Shell()),
    );

void main() {
  test('setup picks a starter for each answer', () {
    expect(setupStarter(2, Kit.gym).name, 'Full Body 2 days');
    expect(setupStarter(3, Kit.gym).name, 'Full Body');
    expect(setupStarter(4, Kit.gym).name, 'Upper / Lower');
    expect(setupStarter(4, Kit.dumbbells).name, 'Dumbbell full body');
    expect(setupStarter(2, Kit.none).name, 'Bodyweight');
  });

  test('library: unique ids, curated entries have 3 cues and a mistake, starters resolve', () {
    final ids = library.map((e) => e.id).toSet();
    expect(ids.length, library.length);
    expect(library.length, greaterThanOrEqualTo(65));
    for (final e in library) {
      expect((e.cues.length, e.mistake != null), (3, true), reason: e.id);
      if (e.equipment == Equipment.barbell) expect(e.barKg, isNotNull, reason: e.id);
    }
    for (final s in starters) {
      for (final (_, exs) in s.routines) {
        for (final x in exs) {
          expect(ids, contains(x.exerciseId));
        }
      }
    }
  });

  testWidgets('3 days + Full gym adds Full Body and lands on Train', (t) async {
    firstRun = FirstRun(false);
    final st = AppState(MemoryStorage());
    await t.pumpWidget(_app(st));
    await t.pump();
    expect(find.text('HOW MANY DAYS A WEEK?'), findsOneWidget);
    await t.tap(find.text('3 days'));
    await t.pump();
    await t.tap(find.text('Full gym'));
    await t.pump();
    expect(find.text('FULL BODY'), findsOneWidget);
    expect(find.text('In order, about 3 a week'.toUpperCase()), findsOneWidget);
    expect(find.text('NEXT'), findsOneWidget);
    await t.tap(find.text('lb'));
    await t.pump();
    expect(st.units, 'lb');
    await t.tap(find.text('START USING IT'));
    await t.pumpAndSettle();
    expect(st.plans.single.name, 'Full Body');
    expect((st.plans.single.kit, st.plans.single.weeklyAim), (Kit.gym, 3));
    expect(find.text('TRAIN'), findsOneWidget);
    await st.flush();
  });

  testWidgets('dumbbells on 2 days sets the aim to 2; back returns to Q1', (t) async {
    firstRun = FirstRun(false);
    final st = AppState(MemoryStorage());
    await t.pumpWidget(_app(st));
    await t.pump();
    await t.tap(find.text('4 days'));
    await t.pump();
    await t.tap(find.byTooltip('Back'));
    await t.pump();
    await t.tap(find.text('2 days'));
    await t.pump();
    await t.tap(find.text('Dumbbells only'));
    await t.pump();
    await t.tap(find.text('START USING IT'));
    await t.pumpAndSettle();
    expect((st.plans.single.name, st.plans.single.weeklyAim), ('Dumbbell full body', 2));
    await st.flush();
  });

  testWidgets('Skip leaves no plans and shows the Train empty state', (t) async {
    firstRun = FirstRun(false);
    final st = AppState(MemoryStorage());
    await t.pumpWidget(_app(st));
    await t.pump();
    await t.tap(find.text('Skip, I’ll log my own'));
    await t.pumpAndSettle();
    expect(st.plans, isEmpty);
    expect(find.text('No plan yet'), findsOneWidget);
    expect(await firstRun.isDone(), isTrue);
  });
}
