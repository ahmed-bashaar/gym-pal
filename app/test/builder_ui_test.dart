import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/builder_exercises.dart';
import 'package:gym_pal/data/exercise_library.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/starter_plans.dart';
import 'package:gym_pal/data/storage.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/logic/builder_answers.dart';
import 'package:gym_pal/logic/plan_builder.dart';
import 'package:gym_pal/screens/build_plan.dart';
import 'package:gym_pal/screens/plan_editor.dart';
import 'package:gym_pal/screens/plan_sheet.dart';
import 'package:gym_pal/screens/shell.dart';
import 'package:gym_pal/ui/app_scope.dart';
import 'package:gym_pal/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(AppState st, [Widget home = const Shell()]) => AppScope(
  state: st,
  child: MaterialApp(theme: gpTheme(Brightness.light), home: home),
);

void _tall(WidgetTester t) {
  t.view.physicalSize = const Size(390, 1600);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

/// GpButton ignores a second tap, or a tap right after a sheet closed, for 1 s of real time.
Future<void> _wait(WidgetTester t) => t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1100)));

void main() {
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

  testWidgets('a fresh install opens on Train with the plan choices', (t) async {
    final st = AppState(MemoryStorage());
    await t.pumpWidget(_app(st));
    await t.pump();
    expect(find.text('TRAIN'), findsOneWidget);
    expect(find.text('No routine yet'), findsOneWidget);
    expect(find.text('Build a routine'), findsOneWidget);
    expect(find.text('Make my own'), findsOneWidget);
    expect(find.text('Starter routines'), findsOneWidget);
    expect(find.text('One-time workout'), findsOneWidget);
  });

  testWidgets('build a plan: five questions, back, save, answers kept', (t) async {
    _tall(t);
    final st = AppState(MemoryStorage());
    await t.pumpWidget(_app(st));
    await t.tap(find.text('Build a routine'));
    await t.pumpAndSettle();
    expect(find.text('WHAT CAN YOU USE?'), findsOneWidget);
    await t.tap(find.text('Nothing, bodyweight only'));
    await t.pump();
    await t.tap(find.text('Dumbbells'));
    await t.pump();
    await t.tap(find.text('CONTINUE'));
    await t.pump();
    await _wait(t);
    await t.tap(find.text('3 days'));
    await t.pump();
    await _wait(t);
    await t.tap(find.byTooltip('Back'));
    await t.pump();
    await t.tap(find.text('4 days'));
    await t.pump();
    await _wait(t);
    await t.tap(find.text('60 min'));
    await t.pump();
    await _wait(t);
    await t.tap(find.text('Build muscle'));
    await t.pump();
    await _wait(t);
    await t.tap(find.text('Lifted before'));
    await t.pumpAndSettle();
    expect(find.text('UPPER / LOWER · 4 DAYS'), findsOneWidget);
    expect(st.builderAnswers.sessionMinutes, 60);
    expect(st.builderAnswers.gear, {Gear.dumbbells});
    expect(st.builderAnswers.experience, Experience.experienced);
    await t.tap(find.text('SAVE ROUTINE'));
    await t.pumpAndSettle();
    final p = st.plans.single;
    expect((p.name, p.weeklyAim, p.when, p.routineIds.length), ('Upper / Lower · 4 days', 4, When.inOrder, 4));
    expect(find.text('TRAIN'), findsOneWidget);
    expect(find.text('Upper / Lower · 4 days added'), findsOneWidget);
    await st.flush();
  });

  testWidgets('adjust a built plan: rename it in the editor and save', (t) async {
    _tall(t);
    final st = AppState(MemoryStorage());
    await t.pumpWidget(_app(st));
    await t.tap(find.text('Build a routine'));
    await t.pumpAndSettle();
    await t.tap(find.text('CONTINUE'));
    await t.pump();
    await _wait(t);
    await t.tap(find.text('2 days'));
    await t.pump();
    await _wait(t);
    await t.tap(find.text('30 min'));
    await t.pump();
    await _wait(t);
    await t.tap(find.text('Build strength'));
    await t.pump();
    await _wait(t);
    await t.tap(find.text('New to lifting'));
    await t.pumpAndSettle();
    await t.tap(find.text('Adjust it'));
    await t.pumpAndSettle();
    expect(find.text('NEW ROUTINE'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'My routine');
    await t.pump();
    // Leaving with changes asks first.
    await t.tap(find.byTooltip('Back'));
    await t.pumpAndSettle();
    expect(find.text('Discard this routine?'), findsOneWidget);
    await t.tap(find.text('Keep editing'));
    await t.pumpAndSettle();
    await _wait(t);
    await t.tap(find.text('SAVE ROUTINE'));
    await t.pumpAndSettle();
    final p = st.plans.single;
    expect((p.name, p.weeklyAim, p.routineIds.length), ('My routine', 2, 2));
    expect(find.text('My routine added'), findsOneWidget);
    await st.flush();
  });

  testWidgets('double taps on an answer do not answer the next question', (t) async {
    _tall(t);
    final sem = t.ensureSemantics();
    final st = AppState(MemoryStorage());
    await t.pumpWidget(_app(st));
    await t.tap(find.text('Build a routine'));
    await t.pumpAndSettle();
    await t.tap(find.text('CONTINUE'));
    await t.pump();
    await t.tap(find.text('3 days')); // second tap of a double tap on Continue
    await t.pump();
    expect(find.text('HOW MANY DAYS A WEEK?'), findsOneWidget);
    await _wait(t);
    await t.tap(find.text('3 days'));
    await t.pump();
    await t.tap(find.text('45 min'));
    await t.pump();
    expect(find.text('HOW LONG IS EACH WORKOUT?'), findsOneWidget);
    // The header's step bars say which question it is; the overline isn't read twice.
    expect(find.bySemanticsLabel(RegExp('question 3 of 5', caseSensitive: false)), findsOneWidget);
    sem.dispose();
  });

  testWidgets('adjust it keeps a taken name working, as Save routine does', (t) async {
    _tall(t);
    final st = AppState(MemoryStorage());
    st.addStarter(buildPlan(BuilderAnswers.defaults));
    await t.pumpWidget(_app(st, const BuildPlanScreen()));
    for (final a in ['CONTINUE', '3 days', '45 min', 'Build muscle', 'New to lifting']) {
      await t.tap(find.text(a));
      await t.pumpAndSettle();
      await _wait(t);
    }
    await t.tap(find.text('Adjust it'));
    await t.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Full body · 3 days 2'), findsOneWidget);
    await t.tap(find.text('SAVE ROUTINE'));
    await t.pumpAndSettle();
    expect(st.plans.map((p) => p.name), ['Full body · 3 days', 'Full body · 3 days 2']);
    await st.flush();
  });

  testWidgets('new plan: added routines skip names in use; discarding says nothing is saved', (t) async {
    _tall(t);
    final st = AppState(MemoryStorage());
    await t.pumpWidget(_app(st, const PlanEditor()));
    await t.tap(find.text('Add workout'));
    await t.pump();
    await _wait(t);
    await t.tap(find.text('Add workout'));
    await t.pump();
    await _wait(t);
    await t.tap(find.byTooltip('More for Workout B'));
    await t.pumpAndSettle();
    await t.tap(find.text('Delete').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Add workout'));
    await t.pump();
    expect(find.text('Workout B'), findsNothing);
    expect(find.text('Workout C'), findsOneWidget);
    expect(find.text('Workout D'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Discard this routine?'), findsOneWidget);
    expect(find.text('It won’t be saved.'), findsOneWidget);
  });

  testWidgets('make my own: name and exercises are required', (t) async {
    _tall(t);
    final st = AppState(MemoryStorage());
    await t.pumpWidget(_app(st));
    await t.tap(find.text('Make my own'));
    await t.pumpAndSettle();
    await t.tap(find.text('SAVE ROUTINE'));
    await t.pump();
    expect(find.text('Give your routine a name.'), findsNWidgets(2)); // on the field and above Save
    await t.enterText(find.byType(TextField), 'Home days');
    await _wait(t);
    await t.tap(find.text('SAVE ROUTINE'));
    await t.pump();
    expect(find.text('Workout A has no exercises. Add some or delete it.'), findsOneWidget);
    await t.tap(find.text('Add exercises'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).last, 'plank');
    await t.pump();
    await t.tap(find.text('Plank'));
    await t.pump();
    await t.tap(find.text('ADD (1)'));
    await t.pumpAndSettle();
    expect(find.text('3 × 30 s'), findsOneWidget);
    await _wait(t);
    await t.tap(find.text('SAVE ROUTINE'));
    await t.pumpAndSettle();
    final p = st.plans.single;
    expect(p.name, 'Home days');
    expect(st.routinesOf(p).single.exercises.single.exerciseId, 'plank');
    await st.flush();
  });

  testWidgets('edit plan from the plan sheet: change sets, remove, add a routine', (t) async {
    _tall(t);
    final st = AppState(MemoryStorage());
    final p = st.addStarter(starters.first);
    final first = st.routinesOf(p).first.exercises.first;
    late BuildContext ctx;
    await t.pumpWidget(
      _app(
        st,
        Scaffold(
          body: Builder(
            builder: (c) {
              ctx = c;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    openPlanSheet(ctx, p);
    await t.pumpAndSettle();
    await t.tap(find.text('Edit routine'));
    await t.pumpAndSettle();
    expect(find.text('EDIT ROUTINE'), findsOneWidget);
    // Sets and reps of the first exercise.
    await t.tap(find.text('3 × 8–12').first);
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('More sets'));
    await t.tap(find.byTooltip('More fewest reps'));
    await t.pump();
    await t.tap(find.text('DONE'));
    await t.pumpAndSettle();
    expect(find.text('4 × 9–12'), findsOneWidget);
    await t.tap(find.byTooltip('Remove Plank'));
    await t.pump();
    await _wait(t);
    await t.tap(find.text('SAVE ROUTINE'));
    await t.pumpAndSettle();
    final a = st.routinesOf(p).first.exercises;
    expect((a.first.exerciseId, a.first.sets, a.first.repsMin), (first.exerciseId, 4, 9));
    expect(a.map((e) => e.exerciseId), isNot(contains('plank')));
    expect(p.routineIds.length, 2);
    await st.flush();
  });
}
