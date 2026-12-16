import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/store.dart';
import '../logic/reminders.dart';

/// The app's one reminder scheduler (local notifications, no backend).
final reminderSync = ReminderSync();

/// Keeps the phone's scheduled reminders in step with the plans.
/// Every call is a safe no-op until [init] succeeds (web, tests, missing plugin).
class ReminderSync {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  bool _initFailed = false;
  Future<void> _last = Future.value();
  Timer? _debounce;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'reminders',
      'Workout reminders',
      channelDescription: 'Opt-in reminders on a plan’s due days',
    ),
    iOS: DarwinNotificationDetails(),
  );

  Future<void> init() async {
    if (kIsWeb) return;
    try {
      tzdata.initializeTimeZones();
      final zone = await FlutterTimezone.getLocalTimezone();
      try {
        tz.setLocalLocation(tz.getLocation(zone.identifier));
      } catch (_) {
        // Zone id missing from the bundled database: UTC is off by the offset but still fires.
        tz.setLocalLocation(tz.UTC);
      }
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          // Permission is asked only when the user turns a reminder on.
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestSoundPermission: false,
            requestBadgePermission: false,
          ),
        ),
      );
      _ready = true;
    } catch (e) {
      _initFailed = true;
      debugPrint('Reminders unavailable: $e');
    }
  }

  /// Reschedules on every state change (debounced), including resume and midnight ticks.
  void attach(AppState state) {
    state.addListener(() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 500), () => sync(state));
    });
    sync(state);
  }

  /// Serialized, so one sync's cancelAll never lands between another's schedules.
  Future<void> sync(AppState state) => _last = _last.then((_) => _sync(state));

  Future<void> _sync(AppState state) async {
    if (!_ready) return;
    try {
      await _plugin.cancelAll();
      final list = plannedReminders(
        state.plans,
        state.workouts,
        state.now,
        routineName: (p) => state.nextRoutine(p).name,
      );
      for (final r in list) {
        await _plugin.zonedSchedule(
          id: r.id,
          title: r.title,
          body: r.body,
          scheduledDate: tz.TZDateTime(tz.local, r.at.year, r.at.month, r.at.day, r.at.hour, r.at.minute),
          notificationDetails: _details,
          // Inexact: no exact-alarm permission needed; a few minutes late is fine.
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    } catch (e) {
      debugPrint('Reminder sync failed: $e');
    }
  }

  /// Asks for notification permission (Android 13+, iOS). True when allowed,
  /// or when there is nothing to ask (web, tests: init never ran). False when
  /// init failed on a phone, so the switch does not show reminders that never fire.
  Future<bool> requestPermission() async {
    if (!_ready) return !_initFailed;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) return await android.requestNotificationsPermission() ?? false;
      final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) return await ios.requestPermissions(alert: true, sound: true) ?? false;
      return true;
    } catch (_) {
      return false;
    }
  }
}
