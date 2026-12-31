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

/// Old names phones still report that the bundled tz database leaves out.
const _zoneAliases = {
  'Asia/Calcutta': 'Asia/Kolkata',
  'Asia/Saigon': 'Asia/Ho_Chi_Minh',
  'Asia/Katmandu': 'Asia/Kathmandu',
  'Asia/Rangoon': 'Asia/Yangon',
  'Asia/Dacca': 'Asia/Dhaka',
  'Asia/Thimbu': 'Asia/Thimphu',
  'Asia/Ujung_Pandang': 'Asia/Makassar',
  'Asia/Chongqing': 'Asia/Shanghai',
  'Asia/Chungking': 'Asia/Shanghai',
  'Asia/Harbin': 'Asia/Shanghai',
  'Asia/Istanbul': 'Europe/Istanbul',
  'Europe/Kiev': 'Europe/Kyiv',
  'Europe/Uzhgorod': 'Europe/Kyiv',
  'Europe/Zaporozhye': 'Europe/Kyiv',
  'America/Buenos_Aires': 'America/Argentina/Buenos_Aires',
  'America/Godthab': 'America/Nuuk',
  'America/Indianapolis': 'America/Indiana/Indianapolis',
  'Atlantic/Faeroe': 'Atlantic/Faroe',
  'Pacific/Enderbury': 'Pacific/Kanton',
  'US/Eastern': 'America/New_York',
  'US/Central': 'America/Chicago',
  'US/Mountain': 'America/Denver',
  'US/Arizona': 'America/Phoenix',
  'US/Pacific': 'America/Los_Angeles',
  'US/Alaska': 'America/Anchorage',
  'US/Hawaii': 'Pacific/Honolulu',
  'Australia/ACT': 'Australia/Sydney',
  'Australia/NSW': 'Australia/Sydney',
  'GMT': 'Etc/UTC',
  'UTC': 'Etc/UTC',
  'UCT': 'Etc/UTC',
  'Universal': 'Etc/UTC',
  'Zulu': 'Etc/UTC',
  'Etc/Universal': 'Etc/UTC',
};

/// A real IANA zone for the phone's [id]: as is, else its current name, else a
/// fixed Etc/GMT±N zone at [offset], else any zone at [offset] today. The native
/// side looks the name up again, so it must never be made up.
tz.Location resolveZone(String id, Duration offset) {
  final h = offset.inMinutes ~/ 60;
  final names = [
    id,
    ?_zoneAliases[id],
    // Etc/GMT signs are reversed: UTC+5 is Etc/GMT-5.
    if (offset.inMinutes % 60 == 0) h == 0 ? 'Etc/UTC' : 'Etc/GMT${h > 0 ? '-' : '+'}${h.abs()}',
  ];
  for (final n in names) {
    try {
      return tz.getLocation(n);
    } catch (_) {}
  }
  final now = DateTime.now().millisecondsSinceEpoch;
  return tz.timeZoneDatabase.locations.values.firstWhere(
    (l) => l.timeZone(now).offset == offset,
    orElse: () => tz.getLocation('Etc/UTC'),
  );
}

/// iOS keeps only the 64 most recently scheduled notifications; leave room for
/// the rest alert and the ongoing workout one.
const iosMaxReminders = 60;

/// The soonest [max] reminders, for iOS.
List<Reminder> soonestReminders(List<Reminder> list, int max) =>
    (list.toList()..sort((a, b) => a.at.compareTo(b.at))).take(max).toList();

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
    var id = '';
    try {
      id = (await FlutterTimezone.getLocalTimezone()).identifier;
    } catch (_) {}
    tz.setLocalLocation(resolveZone(id, DateTime.now().timeZoneOffset));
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
      blocked.value = state.plans.any((p) => p.reminderOn) && !(await _enabled() ?? true);
      // Everything but the rest alert, which has its own life cycle.
      for (final p in await _plugin.pendingNotificationRequests()) {
        if (p.id != restId && p.id != ongoingId) await _plugin.cancel(id: p.id);
      }
      var list = plannedReminders(
        state.plans,
        state.workouts,
        state.now,
        routineName: (p) => state.nextRoutine(p).name,
      );
      if (Platform.isIOS) list = soonestReminders(list, iosMaxReminders);
      for (final r in list) {
        // One reminder whose minute passed mid-sync (the plugin throws for past dates) skips only itself.
        if (!r.at.isAfter(DateTime.now())) continue;
        try {
          await _plugin.zonedSchedule(
            id: r.id,
            title: r.title,
            body: r.body,
            scheduledDate: tz.TZDateTime(tz.local, r.at.year, r.at.month, r.at.day, r.at.hour, r.at.minute),
            notificationDetails: _details,
            // Inexact: no exact-alarm permission needed; a few minutes late is fine.
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          );
        } catch (e) {
          debugPrint('Reminder ${r.id} skipped: $e');
        }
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
    final details = _restDetails(alert);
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

  // Android fixes sound and vibration per channel, so one channel per choice.
  // onlyAlertOnce: the in-app "rest over now" and the scheduled one never alert twice.
  static NotificationDetails _restDetails(String alert) => NotificationDetails(
    android: AndroidNotificationDetails(
      'rest_$alert',
      alert == 'both' ? 'Rest timer' : 'Rest timer ($alert)',
      channelDescription: 'When your rest is over',
      importance: Importance.high,
      priority: Priority.high,
      playSound: alert != 'vibrate',
      enableVibration: alert != 'sound',
      onlyAlertOnce: true,
    ),
    iOS: DarwinNotificationDetails(presentSound: alert != 'vibrate'),
  );

  /// The rest-over alert right now, with the channel's sound and vibration: the
  /// only audible alert a phone allows (SystemSound alert is desktop-only). Same
  /// id as the scheduled one. onlyAlertOnce is Android-only, so: skipped when
  /// that one already showed, else it is cancelled first so it can't alert again
  /// later. True when the notification carried the alert (the caller then adds
  /// no vibration of its own).
  Future<bool> restOverNow(String alert) {
    var alerted = false;
    final done = _last = _last.then((_) async {
      if (!_ready) return;
      try {
        if (!(await _enabled() ?? false)) return;
        alerted = true;
        if ((await _plugin.getActiveNotifications()).any((n) => n.id == restId)) return;
        await _plugin.cancel(id: restId);
        await _plugin.show(
          id: restId,
          title: 'Rest over',
          body: 'Time for your next set.',
          notificationDetails: _restDetails(alert),
        );
      } catch (e) {
        alerted = false;
        debugPrint('Rest alert failed: $e');
      }
    });
    return done.then((_) => alerted);
  }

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

  static NotificationDetails _ongoingDetails(DateTime when, {required bool countDown, required String sub}) =>
      NotificationDetails(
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
    // Rest text, countdown and the "after rest" swap all hang on the same condition.
    final resting = restEnd != null && next != null && restEnd.isAfter(DateTime.now());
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

  /// Whether the phone lets Gym Pal notify (Android or iOS); null when unknown.
  Future<bool?> _enabled() async {
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) return android.areNotificationsEnabled();
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    return (await ios?.checkPermissions())?.isEnabled;
  }

  Future<File> _askedFile([String name = 'notify_asked']) async =>
      File('${(await getApplicationDocumentsDirectory()).path}/$name');

  /// True once, on the first workout ever, when notifications are not yet on.
  /// Never on web or in tests (init never ran). The caller calls [markAsked]
  /// once the question is answered, so a kill mid-question asks again.
  Future<bool> shouldAskOnce() async {
    if (!_ready) return false;
    try {
      if (await (await _askedFile()).exists()) return false;
      if (await _enabled() ?? false) {
        await markAsked();
        return false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> markAsked() async {
    try {
      await (await _askedFile()).writeAsString('asked');
    } catch (_) {}
  }

  /// True once ever, when notifications are on (granted now or earlier) but
  /// exact alarms are not, so rest alerts could be late. Asked apart from
  /// [shouldAskOnce], which a phone with notifications already on skips.
  Future<bool> shouldAskOnTimeOnce() async {
    if (!_ready) return false;
    try {
      final f = await _askedFile('ontime_asked');
      if (await f.exists() || !(await _enabled() ?? false) || await canAlertOnTime()) return false;
      await f.writeAsString('asked');
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Android 14+ denies exact alarms by default, so rest alerts can be late.
  /// True when there is nothing to ask (granted, older Android, iOS, tests).
  Future<bool> canAlertOnTime() async {
    if (!_ready) return true;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      return await android?.canScheduleExactNotifications() ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Opens Android's "Alarms & reminders" switch for Gym Pal; inexact stays the fallback.
  Future<void> requestOnTimeAlerts() async {
    if (!_ready) return;
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestExactAlarmsPermission();
    } catch (_) {}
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
