import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/starter_plans.dart';
import 'package:gym_pal/data/storage.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/screens/add_plan.dart';
import 'package:gym_pal/screens/exercises.dart';
import 'package:gym_pal/screens/resume_bar.dart';
import 'package:gym_pal/screens/routine_picker.dart';
import 'package:gym_pal/screens/settings.dart';
import 'package:gym_pal/screens/shell.dart';
import 'package:gym_pal/screens/swap_alternatives.dart';
import 'package:gym_pal/screens/train.dart';
import 'package:gym_pal/screens/workout.dart';
import 'package:gym_pal/screens/workout_session.dart';
import 'package:gym_pal/ui/app_scope.dart';
import 'package:gym_pal/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

Starter _starter(String name) => starters.firstWhere((s) => s.name == name);

Widget _app(AppState st, Widget home) => AppScope(
  state: st,
  child: MaterialApp(theme: gpTheme(Brightness.light), home: home),
);

void main() {
  test('add plan: a starter of the same family finds the existing plan', () {
    final st = AppState(MemoryStorage());
    final full = st.addStarter(_starter('Full Body'));
    final core = st.addStarter(_starter('Core at home'));
    final ul = st.addStarter(_starter('Upper / Lower'));
    expect(sameKindPlan(st.plans, _starter('Upper / Lower'), except: ul), full);
    expect(sameKindPlan(st.plans, _starter('Bodyweight')), isNull);
    final core2 = st.addStarter(_starter('Core at home')); // named "Core at home 2"
    expect(sameKindPlan(st.plans, _starter('Core at home'), except: core2), core);
  });

  test('routine picker: a routine never done has no last day', () {
    final st = AppState(MemoryStorage());
    final p = st.addStarter(starters.first);
    expect(lastLabel(st, st.nextRoutine(p)), isNull);
  });

  test('swap: alternatives follow area, set family and kit; Just today vs Always', () {
    final st = AppState(MemoryStorage());
    final p = st.addStarter(starters.first); // Full gym: back squat, bench, row, plank
    final r = st.nextRoutine(p);
    final w = st.startWorkout(plan: p, routine: r);
    final bench = st.exercise('bench-press');
    final alts = swapAlternatives(st, w, bench);
    expect(alts.length, inInclusiveRange(2, 3));
    expect(alts.every((x) => x.area == Area.push && x.type != SetType.hold && x.id != 'bench-press'), isTrue);
    expect(alts.map((x) => x.id), contains('db-bench-press')); // a name match beats an unrelated lift

    p.kit = Kit.none;
    expect(swapAlternatives(st, w, bench).map((x) => x.id), contains('push-up'));

    final e = w.exercises[1];
    expect(st.swapExercise(e, 'push-up'), isTrue);
    expect(w.exercises[1].exerciseId, 'push-up');
    expect(w.exercises[1].planned, e.planned);
    expect(r.exercises[1].exerciseId, 'bench-press'); // just today

    final sq = w.exercises[0];
    expect(st.swapExercise(sq, 'leg-press', always: true), isTrue);
    expect(r.exercises[0].exerciseId, 'leg-press');
    expect(r.exercises[0].sets, 3);

    st.logSet(w.exercises[2], LoggedSet(weight: 20, reps: 10));
    expect(st.swapExercise(w.exercises[2], 'db-row'), isFalse); // sets logged: no swap
  });

  test('next-set draft is seeded from the last logged set', () {
    final st = AppState(MemoryStorage());
    final p = st.addStarter(starters.first);
    final w = st.startWorkout(plan: p, routine: st.nextRoutine(p));
    final e = w.exercises.first;
    expect(nextDraft(st, e).weight, 20);
    st.logSet(e, LoggedSet(weight: 27.5, reps: 9));
    final d = nextDraft(st, e);
    expect((d.weight, d.reps), (27.5, 9));
  });

  test('resume line: elapsed, then current exercise of total', () {
    final st = AppState(MemoryStorage());
    final p = st.addStarter(starters.first);
    final w = st.startWorkout(plan: p, routine: st.nextRoutine(p));
    expect(resumeMeta(w), '0:00 · 1 of 4');
  });

  testWidgets('workout: draft and hold survive Minimize; rest band says Next', (t) async {
    final st = AppState(MemoryStorage());
    final p = st.addStarter(starters.first);
    st.startWorkout(plan: p, routine: st.nextRoutine(p));
    await t.pumpWidget(_app(st, const WorkoutScreen()));
    await t.pump();
    await t.tap(find.byTooltip('More weight'));
    await t.pump();
    await t.tap(find.text('LOG SET 1 OF 3'));
    await t.pump();
    expect(find.text('Next: 22.5 kg × 12'), findsOneWidget);

    // Minimize (screen disposed) and resume: the next set keeps 22.5.
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(_app(st, const WorkoutScreen()));
    await t.pump(const Duration(seconds: 2));
    await t.tap(find.text('LOG SET 2 OF 3'));
    await t.pump();
    expect(st.active!.exercises.first.logged.last.weight, 22.5);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('workout: a running hold survives Minimize', (t) async {
    final st = AppState(MemoryStorage());
    final p = st.addStarter(_starter('Core at home'));
    st.startWorkout(plan: p, routine: st.nextRoutine(p)); // plank first
    await t.pumpWidget(_app(st, const WorkoutScreen()));
    await t.pump();
    await t.tap(find.text('START HOLD · 1 OF 3'));
    await t.pump();
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(_app(st, const WorkoutScreen()));
    await t.pump();
    expect(find.text('STOP HOLD'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('workout: Swap swaps just for today', (t) async {
    final st = AppState(MemoryStorage());
    final p = st.addStarter(starters.first);
    st.startWorkout(plan: p, routine: st.nextRoutine(p));
    await t.pumpWidget(_app(st, const WorkoutScreen()));
    await t.pump();
    await t.tap(find.byTooltip('Can’t do this? Swap'));
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('Always in Full Body A')), findsOneWidget);
    await t.tap(find.text('Use').first);
    await t.pumpAndSettle();
    expect(st.active!.exercises.first.exerciseId, isNot('back-squat'));
    expect(st.nextRoutine(p).exercises.first.exerciseId, 'back-squat');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('exercises: a search miss offers Create', (t) async {
    final st = AppState(MemoryStorage());
    await t.pumpWidget(_app(st, const Scaffold(body: ExercisesScreen())));
    await t.enterText(find.byType(TextField), 'hip thruster');
    await t.pump();
    await t.tap(find.text('Create “hip thruster”'));
    await t.pumpAndSettle();
    await t.tap(find.text('Reps only'));
    await t.pumpAndSettle();
    final e = st.exercises.values.singleWhere((e) => e.custom);
    expect((e.name, e.type), ('hip thruster', SetType.repsOnly));
    expect(find.text('hip thruster'), findsWidgets); // its row in the results
    await st.flush();
  });

  testWidgets('settings: Rest alert and Keep screen on', (t) async {
    final st = AppState(MemoryStorage());
    await t.pumpWidget(_app(st, const SettingsScreen()));
    await t.scrollUntilVisible(find.text('Keep screen on'), 200);
    await t.ensureVisible(find.text('Vibrate'));
    await t.pumpAndSettle();
    await t.tap(find.text('Vibrate'));
    await t.pump();
    expect(st.restAlert, 'vibrate');
    await t.ensureVisible(find.text('Keep screen on'));
    await t.pumpAndSettle();
    await t.tap(find.text('Keep screen on'));
    await t.pump();
    expect(st.keepScreenOn, isFalse);
    await st.flush();
    final back = AppState(st.storage);
    await back.load();
    expect((back.restAlert, back.keepScreenOn), ('vibrate', false));
  });

  testWidgets('settings on iPhone: no Vibrate alone, and one set on Android counts as Both', (t) async {
    final st = AppState(MemoryStorage())..setWorkoutPrefs(alert: 'vibrate');
    await t.pumpWidget(_app(st, const SettingsScreen()));
    await t.scrollUntilVisible(find.text('Keep screen on'), 200);
    expect(find.text('Vibrate'), findsNothing);
    expect(find.text('Sound'), findsOneWidget);
    final selected = find.byWidgetPredicate((widget) => widget is Semantics && widget.properties.selected == true);
    expect(find.descendant(of: selected, matching: find.text('Both')), findsOneWidget);
    await st.flush();
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('train: no footer while a workout runs; Discard says Discard', (t) async {
    final st = AppState(MemoryStorage());
    final p = st.addStarter(starters.first);
    st.startWorkout(plan: p, routine: st.nextRoutine(p));
    await t.pumpWidget(_app(st, const Scaffold(body: TrainScreen())));
    expect(find.text('Add a routine'), findsNothing);
    await t.tap(find.text('Discard workout'));
    await t.pumpAndSettle();
    expect(find.text('Discard this workout?'), findsOneWidget);
    await t.tap(find.text('Discard'));
    await t.pumpAndSettle();
    expect(st.active, isNull);
    await st.flush();
  });

  testWidgets('shell: an unreadable save says so once', (t) async {
    final st = AppState(MemoryStorage('{not json'));
    await st.load();
    await t.pumpWidget(_app(st, const Shell()));
    await t.pump();
    expect(find.textContaining('could not be read'), findsOneWidget);
  });
}
