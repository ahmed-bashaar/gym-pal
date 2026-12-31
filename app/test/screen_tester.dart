import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/main.dart';
import 'package:material_ui/material_ui.dart';

/// A phone with a status bar and, with [bottomInset], a system navigation bar.
void setPhone(WidgetTester tester, {Size size = const Size(390, 844), double bottomInset = 0, double textScale = 1}) {
  final padding = FakeViewPadding(top: 24, bottom: bottomInset);
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size
    ..padding = padding
    ..viewPadding = padding;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
}

/// The app's own fonts, for tests that depend on where things land on the screen.
Future<void> loadAppFonts() async {
  const filesByFamily = {
    'Barlow': ['Barlow-Regular', 'Barlow-Medium', 'Barlow-SemiBold', 'Barlow-Bold'],
    'BarlowCondensed': ['BarlowCondensed-Bold', 'BarlowCondensed-ExtraBold'],
  };
  for (final MapEntry(key: family, value: files) in filesByFamily.entries) {
    final loader = FontLoader(family);
    for (final file in files) {
      final bytes = File('assets/fonts/$file.ttf').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }
}

Future<void> openApp(WidgetTester tester, AppState appState) async {
  await tester.pumpWidget(GymPalApp(state: appState));
  await tester.pumpAndSettle();
}

/// Ends the app's timers.
Future<void> closeApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 7));
}

/// Starts a workout with [slots], from a plan of its own.
Workout startWorkoutWith(AppState appState, List<RoutineExercise> slots) {
  final plan = appState.createPlan('Mine');
  final routine = Routine(id: 'r1', planId: plan.id, name: 'Day 1', exercises: [...slots]);
  appState.routines[routine.id] = routine;
  plan.routineIds.add(routine.id);
  plan.nextRoutineId = routine.id;
  return appState.startWorkout(plan: plan, routine: routine);
}
