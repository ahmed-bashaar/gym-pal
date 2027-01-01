import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/starter_plans.dart';
import 'package:gym_pal/data/storage.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/platform/notification_content.dart';
import 'package:gym_pal/platform/notifications.dart';
import 'package:gym_pal/screens/settings.dart';
import 'package:gym_pal/screens/workout_alerts.dart';
import 'package:gym_pal/ui/app_scope.dart';
import 'package:gym_pal/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

/// The phone's side of the notification plugin: what is showing, what is scheduled and what is allowed.
class _FakePhone {
  bool isAllowed = true;
  bool allowsExactAlarms = false;

  /// The user says no when asked for notifications.
  bool refusesNotifications = false;

  /// Time zones the phone's own list does not have.
  Set<String> unknownZones = {};

  final showing = <int, Map>{};
  final scheduled = <int, Map>{};
  final _calledMethods = <String>[];

  int callCount(String method) => _calledMethods.where((called) => called == method).length;

  Future<Object?> handle(MethodCall call) async {
    _calledMethods.add(call.method);
    final arguments = call.arguments;
    switch (call.method) {
      case 'initialize':
        return true;
      case 'areNotificationsEnabled':
        return isAllowed;
      case 'checkPermissions':
        return {'isEnabled': isAllowed};
      case 'requestNotificationsPermission' || 'requestPermissions':
        return isAllowed = !refusesNotifications;
      case 'canScheduleExactNotifications':
        return allowsExactAlarms;
      case 'requestExactAlarmsPermission':
        return allowsExactAlarms = true;
      case 'pendingNotificationRequests':
        return [for (final id in scheduled.keys) _notification(id)];
      case 'getActiveNotifications':
        return [for (final id in showing.keys) _notification(id)];
      case 'show':
        if (isAllowed) showing[arguments['id'] as int] = arguments as Map;
      case 'zonedSchedule':
        if (unknownZones.contains(arguments['timeZoneName'])) throw PlatformException(code: 'unknown time zone');
        scheduled[arguments['id'] as int] = arguments as Map;
      case 'cancel':
        final id = arguments is Map ? arguments['id'] : arguments;
        scheduled.remove(id);
        showing.remove(id);
    }
    return null;
  }

  static Map<String, Object?> _notification(int id) => {'id': id, 'title': '', 'body': '', 'payload': ''};
}

void main() {
  final messenger = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  final inAMinute = DateTime.now().add(const Duration(minutes: 1));

  late _FakePhone phone;
  setUp(() {
    phone = _FakePhone();
    final documents = Directory.systemTemp.createTempSync('gym_pal_test');
    addTearDown(() => documents.deleteSync(recursive: true));
    messenger
      ..setMockMethodCallHandler(const MethodChannel('dexterous.com/flutter/local_notifications'), phone.handle)
      ..setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => documents.path);
  });
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  Future<void> startAppOn(TargetPlatform platform) async {
    debugDefaultTargetPlatformOverride = platform;
    if (platform == TargetPlatform.iOS) {
      IOSFlutterLocalNotificationsPlugin.registerWith();
    } else {
      AndroidFlutterLocalNotificationsPlugin.registerWith();
    }
    await reminderSync.init();
    await reminderSync.cancelOngoing();
    await reminderSync.cancelRest();
  }

  (AppState, Workout) startWorkout() {
    final appState = AppState(MemoryStorage());
    final plan = appState.addStarter(starters.first);
    return (appState, appState.startWorkout(plan: plan, routine: appState.nextRoutine(plan)));
  }

  test('alerts are scheduled on a phone that knows its time zone by an older name', () async {
    phone.unknownZones = {'Europe/Kyiv', 'Asia/Kolkata', 'America/Nuuk'};
    await startAppOn(TargetPlatform.android);

    await reminderSync.scheduleRest(inAMinute, 'both');

    expect(phone.scheduled[ReminderSync.restId]?['timeZoneName'], 'Etc/UTC');
  });

  test('iPhone: the rest alert always sounds, as a silent notification does not vibrate either', () {
    for (final alert in ['vibrate', 'sound', 'both']) {
      expect(restOverDetails(alert).iOS!.presentSound, isTrue, reason: alert);
    }
  });

  test('the workout notification shows as soon as notifications are allowed', () async {
    phone.isAllowed = false;
    await startAppOn(TargetPlatform.android);
    final (appState, workout) = startWorkout();
    syncOngoingNotification(appState, workout);
    await reminderSync.cancelRest(); // runs after everything asked for so far
    expect(phone.showing, isEmpty);

    await reminderSync.requestPermission();
    syncOngoingNotification(appState, workout);
    await reminderSync.cancelRest();

    expect(phone.showing.keys, contains(ReminderSync.ongoingId));
  });

  test('restoring a backup with another workout in progress drops the rest alert', () async {
    await startAppOn(TargetPlatform.android);
    final (appState, _) = startWorkout();
    reminderSync.attach(appState);
    final (otherPhone, otherWorkout) = startWorkout();
    otherPhone.logSet(otherWorkout.exercises.first, LoggedSet(weight: 20, reps: 5));
    await reminderSync.scheduleRest(inAMinute, 'both');
    expect(phone.scheduled.keys, contains(ReminderSync.restId));

    appState.restore(AppState.parseBackup(otherPhone.backupJson()));
    await reminderSync.cancelOngoing(); // runs after what the restore asked for

    expect(phone.scheduled.keys, isNot(contains(ReminderSync.restId)));
  });

  Future<void> chooseSound(WidgetTester tester) async {
    final settings = AppScope(
      state: AppState(MemoryStorage()),
      child: MaterialApp(theme: gpTheme(Brightness.light), home: const SettingsScreen()),
    );
    await tester.pumpWidget(settings);
    await tester.scrollUntilVisible(find.text('Sound'), 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('Sound'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sound'));
    await tester.pumpAndSettle();
  }

  const permissionRequests = {
    TargetPlatform.android: 'requestNotificationsPermission',
    TargetPlatform.iOS: 'requestPermissions',
  };
  for (final MapEntry(key: platform, value: request) in permissionRequests.entries) {
    testWidgets('${platform.name}: choosing a rest alert asks for notifications', (tester) async {
      phone
        ..isAllowed = false
        ..allowsExactAlarms = true;
      await tester.runAsync(() => startAppOn(platform));
      await chooseSound(tester);
      debugDefaultTargetPlatformOverride = null;

      expect(phone.callCount(request), 1);
      expect(find.byType(Dialog), findsNothing);
    });
  }

  testWidgets('choosing a rest alert offers on-time alerts again while they are off', (tester) async {
    await tester.runAsync(() => startAppOn(TargetPlatform.android));
    await chooseSound(tester);
    expect(find.text('Buzz right when rest ends?'), findsOneWidget);
    expect(phone.allowsExactAlarms, isFalse);

    await tester.tap(find.text('Open setting'));
    await tester.pumpAndSettle();
    expect(phone.allowsExactAlarms, isTrue);

    await tester.tap(find.text('Both'));
    await tester.pumpAndSettle();
    debugDefaultTargetPlatformOverride = null;
    expect(find.text('Buzz right when rest ends?'), findsNothing);
  });

  testWidgets('with notifications refused, on-time alerts are not offered', (tester) async {
    phone
      ..isAllowed = false
      ..refusesNotifications = true;
    await tester.runAsync(() => startAppOn(TargetPlatform.android));
    await chooseSound(tester);
    debugDefaultTargetPlatformOverride = null;
    expect(find.text('Buzz right when rest ends?'), findsNothing);
  });
}
