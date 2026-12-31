import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/starter_plans.dart';
import 'package:gym_pal/data/storage.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/screens/exercises.dart';
import 'package:gym_pal/screens/settings.dart';
import 'package:gym_pal/ui/app_scope.dart';
import 'package:gym_pal/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('reminders: every-N plan has a switch, in-order plan explains why not', (t) async {
    final st = AppState(MemoryStorage());
    st.addStarter(starters.firstWhere((s) => s.name == 'Core at home'));
    st.addStarter(starters.first);
    await t.pumpWidget(
      AppScope(
        state: st,
        child: MaterialApp(theme: gpTheme(Brightness.light), home: const SettingsScreen()),
      ),
    );
    expect(find.text('SETTINGS'), findsOneWidget);
    expect(find.byType(Switch), findsOneWidget);
    expect(find.text('Every other day · 18:00'), findsOneWidget);
    expect(find.text('No set days'), findsOneWidget);

    // Off by default; the whole row toggles it (permission is a no-op in tests).
    final core = st.plans.firstWhere((p) => p.name == 'Core at home');
    expect(core.reminderOn, isFalse);
    await t.tap(find.text('Core at home'));
    await t.pumpAndSettle();
    expect(core.reminderOn, isTrue);
    expect(find.text('Remind at'), findsOneWidget);

    await t.tap(find.text('Dark'));
    await t.pump();
    expect(st.theme, 'dark');
    await st.flush();
  });

  testWidgets('exercises: search with no match, then detail sheet', (t) async {
    final st = AppState(MemoryStorage());
    await t.pumpWidget(
      AppScope(
        state: st,
        child: MaterialApp(
          theme: gpTheme(Brightness.light),
          home: const Scaffold(body: ExercisesScreen()),
        ),
      ),
    );
    await t.enterText(find.byType(TextField), 'zzz');
    await t.pump();
    expect(find.text('No match'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'bench');
    await t.pump();
    await t.tap(find.text('Bench press'));
    await t.pumpAndSettle();
    expect(find.text('Not done yet'), findsOneWidget);
    expect(find.textContaining('Common mistake'), findsOneWidget);
  });

  testWidgets('settings and exercises lay out at 200% text', (t) async {
    final st = AppState(MemoryStorage());
    st.addStarter(starters.firstWhere((s) => s.name == 'Core at home'));
    for (final home in [const SettingsScreen(), const Scaffold(body: ExercisesScreen())]) {
      await t.pumpWidget(
        AppScope(
          state: st,
          child: MaterialApp(
            theme: gpTheme(Brightness.dark),
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: home,
            ),
          ),
        ),
      );
      expect(t.takeException(), isNull);
    }
    await st.flush();
  });
}
