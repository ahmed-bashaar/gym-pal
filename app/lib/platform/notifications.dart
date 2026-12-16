import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:path_provider/path_provider.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/store.dart';
import '../logic/reminders.dart';

/// Text of the ongoing workout notification. [next] (what comes after the
/// rest, e.g. "82.5 kg × 8") is set only while resting.
({String title, String body, String sub}) ongoingText(String routine, int exercise, int total, {String? next}) => (
  title: '$routine · in progress',
  body: next != null ? 'Resting · next $next' : 'Exercise $exercise of $total',
  sub: next != null ? 'Rest' : 'Elapsed',
);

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

  /// True when a reminder is on but the phone blocks Gym Pal's notifications
  /// (e.g. after a restore on a new phone). Settings › Reminders shows a hint.
  final blocked = ValueNotifier(false);

  /// Re-reads the phone's time zone (on every sync, so resume and midnight pick up a change).
  Future<void> _refreshZone() async {
    try {
      tz.setLocalLocation(tz.getLocation((await FlutterTimezone.getLocalTimezone()).identifier));
    } catch (_) {
      // Zone id missing from the bundled database: a fixed zone at today's offset keeps wall-clock times right.
      final off = DateTime.now().timeZoneOffset;
      tz.setLocalLocation(tz.Location('local', [tz.minTime], [0], [tz.TimeZone(off, isDst: false, abbreviation: '')]));
    }
  }

  Future<void> init() async {
    if (kIsWeb) return;
    try {
      tzdata.initializeTimeZones();
      await _refreshZone();
      await _plugin.initialize(
        settings: const InitializationSettings(
          // A white-on-transparent drawable: the status bar draws small icons from alpha only.
          android: AndroidInitializationSettings('ic_stat_gympal'),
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
    var hadActive = state.active != null;
    // No workout at start: clear what a killed process may have left showing.
    if (!hadActive) {
      cancelOngoing();
      cancelRest();
    }
    state.addListener(() {
      // Finished, discarded, restored over or reset from anywhere: the workout
      // notification and the rest alert go too.
      if (state.active == null && hadActive) {
        cancelOngoing();
        cancelRest();
      }
      hadActive = state.active != null;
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
      await _refreshZone();
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      blocked.value = state.plans.any((p) => p.reminderOn) && !(await android?.areNotificationsEnabled() ?? true);
      // Everything but the rest alert, which has its own life cycle.
      for (final p in await _plugin.pendingNotificationRequests()) {
        if (p.id != restId && p.id != ongoingId) await _plugin.cancel(id: p.id);
      }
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

  /// Fixed id of the one-off "rest over" alert.
  static const restId = 9999;

  /// Schedules the rest-over alert at [at] (replacing any earlier one), so it
  /// fires while the workout is minimized, the app is in the background or the
  /// phone is locked. [alert] is 'vibrate', 'sound' or 'both'.
  Future<void> scheduleRest(DateTime at, String alert) => _last = _last.then((_) async {
        if (!_ready) return;
        // Android fixes sound and vibration per channel, so one channel per choice.
        final details = NotificationDetails(
          android: AndroidNotificationDetails(
            'rest_$alert',
            alert == 'both' ? 'Rest timer' : 'Rest timer ($alert)',
            channelDescription: 'When your rest is over',
            importance: Importance.high,
            priority: Priority.high,
            playSound: alert != 'vibrate',
            enableVibration: alert != 'sound',
          ),
          iOS: DarwinNotificationDetails(presentSound: alert != 'vibrate'),
        );
        // Exact needs the exact-alarm permission; without it fall back to inexact (can be late).
        for (final mode in const [AndroidScheduleMode.exactAllowWhileIdle, AndroidScheduleMode.inexactAllowWhileIdle]) {
          try {
            await _plugin.cancel(id: restId);
            await _plugin.zonedSchedule(
              id: restId,
              title: 'Rest over',
              body: 'Time for your next set.',
              scheduledDate: tz.TZDateTime.from(at, tz.local),
              notificationDetails: details,
              androidScheduleMode: mode,
            );
            return;
          } catch (e) {
            debugPrint('Rest alert ($mode) failed: $e');
          }
        }
      });

  Future<void> cancelRest() => _last = _last.then((_) async {
        if (!_ready) return;
        try {
          await _plugin.cancel(id: restId);
        } catch (_) {}
      });

  /// Fixed id of the ongoing workout notification.
  static const ongoingId = 9998;
  String? _ongoingKey;
  bool _ongoingPending = false;

  static NotificationDetails _ongoingDetails(DateTime when, {required bool countDown, required String sub}) => NotificationDetails(
    android: AndroidNotificationDetails(
      'workout',
      'Workout in progress',
      channelDescription: 'Your rest timer while you work out',
      importance: Importance.low,
      priority: Priority.low,
      ongoing: true,
      autoCancel: false,
      onlyAlertOnce: true,
      playSound: false,
      enableVibration: false,
      visibility: NotificationVisibility.public,
      category: AndroidNotificationCategory.workout,
      subText: sub,
      when: when.millisecondsSinceEpoch,
      usesChronometer: true,
      chronometerCountDown: countDown,
    ),
    iOS: const DarwinNotificationDetails(presentSound: false, presentBanner: false, presentList: true),
  );

  /// Shows or updates the ongoing workout notification: counting down to
  /// [restEnd] while resting, else counting up from [startedAt]. Repeated calls
  /// with the same content are free, so it can be called on every rebuild.
  /// While resting, the "after rest" version is scheduled for [restEnd] so it
  /// turns over even when the app is in the background.
  Future<void> showOngoing({
    required String routine,
    required int exercise,
    required int total,
    required DateTime startedAt,
    DateTime? restEnd,
    String? next,
  }) {
    final resting = restEnd != null && restEnd.isAfter(DateTime.now());
    final t = ongoingText(routine, exercise, total, next: resting ? next : null);
    final key = '${t.title}|${t.body}|${resting ? restEnd : startedAt}';
    if (key == _ongoingKey) return _last;
    _ongoingKey = key;
    return _last = _last.then((_) async {
      if (!_ready) return;
      try {
        // cancel() also drops the shown one, so only when an "after rest" version is pending.
        if (_ongoingPending) await _plugin.cancel(id: ongoingId);
        _ongoingPending = false;
        await _plugin.show(
          id: ongoingId,
          title: t.title,
          body: t.body,
          notificationDetails: _ongoingDetails(resting ? restEnd : startedAt, countDown: resting, sub: t.sub),
        );
        if (!resting) return;
        final after = ongoingText(routine, exercise, total);
        for (final mode in const [AndroidScheduleMode.exactAllowWhileIdle, AndroidScheduleMode.inexactAllowWhileIdle]) {
          try {
            await _plugin.zonedSchedule(
              id: ongoingId,
              title: after.title,
              body: after.body,
              scheduledDate: tz.TZDateTime.from(restEnd, tz.local),
              notificationDetails: _ongoingDetails(startedAt, countDown: false, sub: after.sub),
              androidScheduleMode: mode,
            );
            _ongoingPending = true;
            return;
          } catch (_) {}
        }
      } catch (e) {
        debugPrint('Workout notification failed: $e');
      }
    });
  }

  Future<void> cancelOngoing() {
    _ongoingKey = null;
    return _last = _last.then((_) async {
      if (!_ready) return;
      try {
        await _plugin.cancel(id: ongoingId);
        _ongoingPending = false;
      } catch (_) {}
    });
  }

  /// True once, on the first workout ever, when notifications are not yet on.
  /// Never on web or in tests (init never ran). Marks itself done when asked.
  Future<bool> shouldAskOnce() async {
    if (!_ready) return false;
    try {
      final f = File('${(await getApplicationDocumentsDirectory()).path}/notify_asked');
      if (await f.exists()) return false;
      await f.writeAsString('asked');
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      return !(await android?.areNotificationsEnabled() ?? false);
    } catch (_) {
      return false;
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
