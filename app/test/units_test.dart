import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/seed.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/logic/targets.dart';
import 'package:gym_pal/logic/units.dart';
import 'package:gym_pal/main.dart';
import 'package:gym_pal/screens/exercises.dart';
import 'package:gym_pal/screens/history.dart';
import 'package:gym_pal/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

/// A finished free workout: [sets] of (kg, reps) on [id].
Workout _done(AppState st, String id, List<(double, int)> sets) {
  final w = st.startWorkout();
  st.addExercises([id]);
  for (final (kg, r) in sets) {
    st.logSet(w.exercises.first, LoggedSet(weight: kg, reps: r));
  }
  return st.finishActive()!;
}

void main() {
  test('conversion and formatting', () {
    expect(fmtKg(82.5), '82.5');
    expect(fmtKg(20), '20');
    expect(fmtKg(61.2349), '61.23');
    expect(wt(82.5, 'kg'), '82.5 kg');
    expect(wt(fromDisplay(135, 'lb'), 'lb'), '135 lb');
    expect(wt(82.5, 'lb'), '181.9 lb');
    expect(toDisplay(fromDisplay(135, 'lb'), 'lb'), 135);
  });

  test('steppers step in the display unit and stop at the bar', () {
    final bar = 45 * kgPerLb;
    expect(toDisplay(stepW(fromDisplay(135, 'lb'), 1, 5 * kgPerLb, 'lb'), 'lb'), 140);
    expect(toDisplay(stepW(bar, -1, 5 * kgPerLb, 'lb', minKg: bar), 'lb'), 45);
    expect(stepW(20, 1, 2.5, 'kg'), 22.5);
  });

  test('plates, warm-up and loadable rounding in lb', () {
    expect(platesPerSide(fromDisplay(135, 'lb'), 45 * kgPerLb, 'lb'), [45]);
    expect(platesPerSide(fromDisplay(185, 'lb'), 45 * kgPerLb, 'lb'), [45, 25]);
    expect(platesPerSide(82.5, 20, 'kg'), [25, 5, 1.25]);
    expect(toDisplay(warmUpKg(fromDisplay(225, 'lb'), 'lb'), 'lb'), 140);
    expect(warmUpKg(100, 'kg'), 60);
    expect(toDisplay(loadable(20, 'lb', 5 * kgPerLb), 'lb'), 45); // a 20 kg start loads as 45 lb
    expect(loadable(21.25, 'kg', 1.25), 21.25);
  });

  test('lb targets go up 5 lb and use a 45 lb bar; stored values stay kg', () {
    final st = AppState(MemoryStorage())..setUnits('lb');
    final w = _done(st, 'goblet-squat', [for (var i = 0; i < 3; i++) (fromDisplay(50, 'lb'), 12)]);
    final t = st.targetFor('goblet-squat');
    expect(toDisplay(t.weight!, 'lb'), 55);
    expect(t.lastText, 'Last time 3 × 12 @ 50 lb');
    expect(w.exercises.first.logged.first.weight, closeTo(22.68, .01));
    expect(toDisplay(st.exercise('bench-press').barKg!, 'lb'), 45);
    st.setUnits('kg');
    expect(st.exercise('bench-press').barKg, 20);
    expect(st.targetFor('goblet-squat').weight, 24.75); // 22.68 + 2 kg, rounded to 0.25 kg
  });

  test('exercise settings override rest, step (per unit) and bar, persist and reset', () async {
    final mem = MemoryStorage();
    final st = AppState(mem)
      ..setOverride('bench-press', restSec: 150, increment: 1.25, barKg: 15);
    expect([st.exercise('bench-press').restSec, st.exercise('bench-press').increment, st.exercise('bench-press').barKg], [150, 1.25, 15]);
    st.setUnits('lb');
    expect(toDisplay(st.exercise('bench-press').increment, 'lb'), 5); // the kg step does not carry over
    await st.flush();
    final again = AppState(mem);
    await again.load();
    expect(again.exercise('bench-press').restSec, 150);
    again.resetData();
    expect(again.exercise('bench-press').restSec, 150); // exercise settings stay, like theme
  });

  test('target why', () {
    final bench = library.firstWhere((e) => e.id == 'bench-press');
    final sets = [for (var i = 0; i < 3; i++) LoggedSet(weight: 20, reps: 12)];
    expect(targetWhy(bench, sets, const Target(weight: 22.5, reps: 8, firstTime: false, up: true)), 'You hit 3 × 12 last time');
    expect(targetWhy(bench, sets, const Target(weight: 20, reps: 12, firstTime: false, lastText: 'Last time 3 × 12 @ 20 kg')),
        'Last time 3 × 12 @ 20 kg');
  });

  testWidgets('Exercise detail: target, settings row edits, lb display', (t) async {
    final st = AppState(MemoryStorage());
    _done(st, 'bench-press', [for (var i = 0; i < 3; i++) (40, 12)]);
    await t.pumpWidget(AppScope(
      state: st,
      child: MaterialApp(
        theme: gpTheme(Brightness.light),
        home: Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => showExerciseDetail(c, 'bench-press'), child: const Text('open')))),
      ),
    ));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(find.text('42.5 kg × 8'), findsOneWidget);
    expect(find.text('You hit 3 × 12 last time'), findsOneWidget);
    expect(find.text('Rest 2:00 · +2.5 kg · Bar 20 kg'), findsOneWidget);
    await t.tap(find.text('Rest 2:00 · +2.5 kg · Bar 20 kg'));
    await t.pump();
    await t.ensureVisible(find.byTooltip('More rest')); // The form preview pushes it down.
    await t.pump();
    await t.tap(find.byTooltip('More rest'));
    await t.tap(find.byTooltip('Less weight step'));
    await t.pump();
    expect(st.exercise('bench-press').restSec, 135);
    expect(st.exercise('bench-press').increment, 2);
    await t.tap(find.text('Done'));
    await t.pump();
    expect(find.text('Rest 2:15 · +2 kg · Bar 20 kg'), findsOneWidget);
    st.setUnits('lb');
    await t.pump();
    expect(find.text('Rest 2:15 · +5 lb · Bar 45 lb'), findsOneWidget);
    expect(find.text('88.2 lb × 12'), findsOneWidget); // best set, converted
  });

  testWidgets('Session detail: name opens Exercise detail; Save as routine keeps the plan', (t) async {
    final st = AppState(MemoryStorage());
    final p = st.addStarter(starters.first);
    final w = _done(st, 'bench-press', [(40, 10)]);
    await t.pumpWidget(AppScope(
      state: st,
      child: MaterialApp(theme: gpTheme(Brightness.light), home: SessionScreen(workout: w)),
    ));
    await t.tap(find.text('Bench press'));
    await t.pumpAndSettle();
    expect(find.text('best set'), findsOneWidget);
    await t.tap(find.byTooltip('Close'));
    await t.pumpAndSettle();

    await t.tap(find.byTooltip('More'));
    await t.pumpAndSettle();
    await t.tap(find.text('Save as routine'));
    await t.pumpAndSettle();
    await t.tap(find.text(p.name));
    await t.pump();
    await t.tap(find.text('SAVE ROUTINE'));
    await t.pumpAndSettle();
    final r = st.routines[p.routineIds.last]!;
    expect(r.exercises.single.exerciseId, 'bench-press');
    expect(w.planId, p.id); // a free workout joins the plan
    expect(find.text('Saved as a routine'), findsOneWidget);
  });
}
