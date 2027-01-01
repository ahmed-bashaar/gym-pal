import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/starter_plans.dart';
import 'package:gym_pal/data/state_json.dart';
import 'package:gym_pal/data/storage.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/platform/backup.dart';
import 'package:gym_pal/screens/backup_and_restore.dart';
import 'package:gym_pal/screens/settings.dart';
import 'package:gym_pal/ui/app_scope.dart';
import 'package:gym_pal/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

DateTime _clock() => DateTime(2026, 12, 18, 10);

AppState _filled() {
  final st = AppState(MemoryStorage(), clock: _clock);
  final p = st.addStarter(starters.first);
  final w = st.startWorkout(plan: p, routine: st.nextRoutine(p));
  st.logSet(w.exercises.first, LoggedSet(weight: 60, reps: 8));
  st.finishActive();
  st.addCustomExercise('Sled push', SetType.repsOnly, Area.legs);
  st.setTheme('dark');
  return st;
}

String _data(AppState st) => jsonEncode(st.toJson());

void main() {
  test('backup name', () => expect(backupName(DateTime.utc(2026, 12, 18)), 'gympal-2026-12-18.json'));

  test('export then import gives the same state, and drops the active workout', () async {
    final src = _filled();
    final raw = src.backupJson();
    expect(jsonDecode(raw)['exportedAt'], isNotNull);

    final dst = AppState(MemoryStorage(), clock: _clock);
    final p = dst.addStarter(starters.last);
    dst.startWorkout(plan: p, routine: dst.nextRoutine(p));
    final b = AppState.parseBackup(raw);
    expect(b.exportedAt, DateTime(2026, 12, 18, 10));
    dst.restore(b);
    expect(dst.active, isNull);
    expect(_data(dst), _data(src));
    await dst.flush();
    expect((dst.storage as MemoryStorage).data, _data(src));
  });

  test('invalid and newer files are rejected without changing state', () {
    final st = _filled();
    final before = _data(st);
    for (final raw in [
      'not json',
      '[]',
      '{}',
      '{"schemaVersion": 2}',
      '{"schemaVersion": 2, "workouts": [{"id": 1}]}',
    ]) {
      expect(() => AppState.parseBackup(raw), throwsA(isNot(isA<NewerVersionException>())), reason: raw);
    }
    expect(() => AppState.parseBackup('{"schemaVersion": 99, "workouts": []}'), throwsA(isA<NewerVersionException>()));
    expect(_data(st), before);
  });

  test('reset clears data, keeps theme and units, and calls onReset', () {
    final st = _filled()..setUnits('lb');
    var called = false;
    st.onReset = () => called = true;
    st.resetData();
    expect([st.plans, st.routines.values, st.workouts], everyElement(isEmpty));
    expect(st.exercises.values.where((e) => e.custom), isEmpty);
    expect(st.exercises, isNotEmpty);
    expect([st.theme, st.units, called], ['dark', 'lb', true]);
  });

  test('units and last backup persist', () async {
    final mem = MemoryStorage();
    final st = AppState(mem, clock: _clock)
      ..setUnits('lb')
      ..markBackedUp();
    await st.flush();
    final again = AppState(mem, clock: _clock);
    await again.load();
    expect([again.units, again.lastBackupOn], ['lb', '2026-12-18']);
    again.setUnits('kg');
    expect(again.units, 'kg');
  });

  testWidgets('settings: units switch, newer file dialog, restore confirm, typed reset', (t) async {
    final st = _filled();
    await t.pumpWidget(
      AppScope(
        state: st,
        child: MaterialApp(theme: gpTheme(Brightness.light), home: const SettingsScreen()),
      ),
    );
    await t.tap(find.text('lb'));
    await t.pump();
    expect(st.units, 'lb');
    await t.scrollUntilVisible(find.text('Reset all data'), 200);
    expect(find.text('Last backup: never'), findsOneWidget);

    final ctx = t.element(find.byType(SettingsScreen));
    final before = _data(st);
    unawaited(restoreFlow(ctx, 'x.json', '{"schemaVersion": 99, "workouts": []}'));
    await t.pumpAndSettle();
    expect(find.text('Can’t restore this file yet'), findsOneWidget);
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();
    expect(_data(st), before);

    final other = AppState(MemoryStorage(), clock: _clock)..addStarter(starters.last);
    unawaited(restoreFlow(ctx, 'gympal-2026-12-18.json', other.backupJson()));
    await t.pumpAndSettle();
    expect(
      find.textContaining(
        'has 0 finished workouts and 1 routine (${starters.last.name}), from 18 Dec.',
        findRichText: true,
      ),
      findsOneWidget,
    );
    await t.tap(find.text('Restore'));
    await t.pumpAndSettle();
    expect(st.workouts, isEmpty);
    expect(st.plans.single.name, starters.last.name);

    await t.pump(const Duration(seconds: 6)); // let the snackbar go
    await t.pumpAndSettle();
    await t.tap(find.text('Reset all data'));
    await t.pumpAndSettle();
    await t.tap(find.text('Reset'));
    await t.pump();
    expect(st.plans, isNotEmpty); // disabled until typed
    await t.enterText(find.byType(TextField), 'RESET');
    await t.pump();
    await t.tap(find.text('Reset'));
    await t.pumpAndSettle();
    expect(st.plans, isEmpty);
    await st.flush();
  });

  group('Back up to file', () {
    late _FakeSaveWindow saveWindow;
    setUp(() {
      final platform = FilePickerPlatform.instance;
      addTearDown(() => FilePickerPlatform.instance = platform);
      FilePickerPlatform.instance = saveWindow = _FakeSaveWindow();
    });

    Future<AppState> openSettings(WidgetTester tester) async {
      final appState = _filled();
      await tester.pumpWidget(
        AppScope(
          state: appState,
          child: MaterialApp(theme: gpTheme(Brightness.light), home: const SettingsScreen()),
        ),
      );
      await tester.scrollUntilVisible(find.text('Back up to file'), 200, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(find.text('Back up to file'));
      await tester.pumpAndSettle();
      return appState;
    }

    testWidgets('counts as backed up once the phone has written the file', (tester) async {
      final saving = Completer<Uri?>();
      saveWindow.answer = () => saving.future;
      final appState = await openSettings(tester);
      await tester.tap(find.text('Back up to file'));
      await tester.pumpAndSettle();
      expect(saveWindow.offeredName, 'gympal-2026-12-18.json');
      expect(find.text('Backup saved'), findsNothing);
      expect(appState.lastBackupOn, isNull);

      saving.complete(Uri.parse('/document/primary:Download/gympal-2026-12-18.json'));
      await tester.pumpAndSettle();
      expect(find.text('Backup saved'), findsOneWidget);
      expect(appState.lastBackupOn, '2026-12-18');
      expect(AppState.parseBackup(utf8.decode(saveWindow.bytes!)).data.workouts, hasLength(1));
    });

    testWidgets('closing the save window backs nothing up and says nothing', (tester) async {
      final appState = await openSettings(tester);
      saveWindow.answer = () async => null;
      await tester.tap(find.text('Back up to file'));
      await tester.pumpAndSettle();
      expect(find.textContaining('ackup saved'), findsNothing);
      expect(appState.lastBackupOn, isNull);
    });

    testWidgets('a file that could not be written is not a backup', (tester) async {
      final appState = await openSettings(tester);
      saveWindow.answer = () async => throw PlatformException(code: 'Error while saving file');
      await tester.tap(find.text('Back up to file'));
      await tester.pumpAndSettle();
      expect(find.text('Couldn’t make the backup. Nothing on this phone has changed.'), findsOneWidget);
      expect(appState.lastBackupOn, isNull);
    });

    testWidgets('a double tap while the window opens is not an error', (tester) async {
      await openSettings(tester);
      saveWindow.answer = () async => throw PlatformException(code: 'already_active');
      await tester.tap(find.text('Back up to file'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Couldn’t'), findsNothing);
    });
  });
}

/// The phone's "save as" window.
class _FakeSaveWindow extends FilePickerPlatform {
  late Future<Uri?> Function() answer;
  String? offeredName;
  Uint8List? bytes;

  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileSaving,
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) {
    offeredName = fileName;
    this.bytes = bytes;
    return answer();
  }
}
