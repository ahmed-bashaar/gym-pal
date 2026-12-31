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
import 'notification_content.dart';
import 'time_zone.dart';

/// iOS keeps only the 64 most recently scheduled notifications; leave room for
/// the rest alert and the ongoing workout one.
const iosMaxReminders = 60;

/// The soonest [max] reminders, for iOS.
List<Reminder> soonestReminders(List<Reminder> reminders, int max) {
  final soonestFirst = reminders.toList()..sort((a, b) => a.at.compareTo(b.at));
  return soonestFirst.take(max).toList();
}

/// The app's one reminder scheduler (local notifications, no backend).
final reminderSync = ReminderSync();

/// Everything Gym Pal shows as a notification: plan reminders kept in step with
/// the plans, the rest-over alert and the ongoing workout.
/// Every call is a safe no-op until [init] succeeds (web, tests, missing plugin).
class ReminderSync {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  bool _initFailed = false;

  AndroidFlutterLocalNotificationsPlugin? get _androidPlugin =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
  IOSFlutterLocalNotificationsPlugin? get _iosPlugin =>
      _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();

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

  /// Re-reads the phone's time zone (on every sync, so resume and midnight pick up a change).
  Future<void> _refreshZone() async {
    var id = '';
    try {
      id = (await FlutterTimezone.getLocalTimezone()).identifier;
    } catch (_) {
      // Unknown name: resolveZone goes by the offset.
    }
    tz.setLocalLocation(resolveZone(id, DateTime.now().timeZoneOffset));
  }

  Future<void> _lastJob = Future.value();

  /// Runs [job] after every earlier one, so one sync's cancels never land between another's schedules.
  Future<void> _enqueue(Future<void> Function() job) {
    final queued = _lastJob.then((_) => job());
    _lastJob = queued;
    return queued;
  }

  /// Exact needs the exact-alarm permission; without it fall back to inexact (can be late).
  static const _exactThenInexact = [AndroidScheduleMode.exactAllowWhileIdle, AndroidScheduleMode.inexactAllowWhileIdle];

  // ---------- plan reminders ----------

  static const _syncDelay = Duration(milliseconds: 500);
  Timer? _syncTimer;

  /// True when a reminder is on but the phone blocks Gym Pal's notifications
  /// (e.g. after a restore on a new phone). Settings › Reminders shows a hint.
  final blocked = ValueNotifier(false);

  /// Reschedules on every state change (debounced), including resume and midnight ticks.
  void attach(AppState appState) {
    var hadActiveWorkout = appState.active != null;
    // No workout at start: clear what a killed process may have left showing.
    if (!hadActiveWorkout) _cancelWorkoutNotifications();

    appState.addListener(() {
      final hasActiveWorkout = appState.active != null;
      // Finished, discarded, restored over or reset from anywhere: the workout
      // notification and the rest alert go too.
      if (hadActiveWorkout && !hasActiveWorkout) _cancelWorkoutNotifications();
      hadActiveWorkout = hasActiveWorkout;

      _syncTimer?.cancel();
      _syncTimer = Timer(_syncDelay, () => sync(appState));
    });
    sync(appState);
  }

  void _cancelWorkoutNotifications() {
    cancelOngoing();
    cancelRest();
  }

  Future<void> sync(AppState appState) => _enqueue(() async {
    if (!_ready) return;
    try {
      await _refreshZone();
      final wantsReminders = appState.plans.any((plan) => plan.reminderOn);
      blocked.value = wantsReminders && !(await _areNotificationsOn() ?? true);
      await _cancelPendingReminders();
      for (final reminder in _remindersFor(appState)) {
        await _scheduleReminder(reminder);
      }
    } catch (e) {
      debugPrint('Reminder sync failed: $e');
    }
  });

  /// Everything but the rest alert and the ongoing workout, which have their own life cycles.
  Future<void> _cancelPendingReminders() async {
    for (final request in await _plugin.pendingNotificationRequests()) {
      final isReminder = request.id != restId && request.id != ongoingId;
      if (isReminder) await _plugin.cancel(id: request.id);
    }
  }

  List<Reminder> _remindersFor(AppState appState) {
    final reminders = plannedReminders(
      appState.plans,
      appState.workouts,
      appState.now,
      routineName: (plan) => appState.nextRoutine(plan).name,
      activePlanId: appState.active?.planId,
    );
    return Platform.isIOS ? soonestReminders(reminders, iosMaxReminders) : reminders;
  }

  /// One reminder whose minute passed mid-sync (the plugin throws for past dates) skips only itself.
  Future<void> _scheduleReminder(Reminder reminder) async {
    final at = reminder.at;
    if (!at.isAfter(DateTime.now())) return;
    try {
      await _plugin.zonedSchedule(
        id: reminder.id,
        title: reminder.title,
        body: reminder.body,
        scheduledDate: tz.TZDateTime(tz.local, at.year, at.month, at.day, at.hour, at.minute),
        notificationDetails: reminderDetails,
        // Inexact: no exact-alarm permission needed; a few minutes late is fine.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (e) {
      debugPrint('Reminder ${reminder.id} skipped: $e');
    }
  }

  // ---------- rest-over alert ----------

  /// Fixed id of the one-off "rest over" alert.
  static const restId = 9999;

  /// Schedules the rest-over alert at [at] (replacing any earlier one), so it
  /// fires while the workout is minimized, the app is in the background or the
  /// phone is locked. [alert] is 'vibrate', 'sound' or 'both'.
  Future<void> scheduleRest(DateTime at, String alert) => _enqueue(() async {
    if (!_ready) return;
    for (final mode in _exactThenInexact) {
      try {
        await _plugin.cancel(id: restId);
        await _plugin.zonedSchedule(
          id: restId,
          title: restOverTitle,
          body: restOverBody,
          scheduledDate: tz.TZDateTime.from(at, tz.local),
          notificationDetails: restOverDetails(alert),
          androidScheduleMode: mode,
        );
        return;
      } catch (e) {
        debugPrint('Rest alert ($mode) failed: $e');
      }
    }
  });

  /// The rest-over alert right now, with the channel's sound and vibration: the
  /// only audible alert a phone allows (SystemSound alert is desktop-only). Same
  /// id as the scheduled one. onlyAlertOnce is Android-only, so: skipped when
  /// that one already showed, else it is cancelled first so it can't alert again
  /// later. True when the notification carried the alert (the caller then adds
  /// no vibration of its own).
  Future<bool> restOverNow(String alert) async {
    var alerted = false;
    await _enqueue(() async {
      if (!_ready) return;
      try {
        if (!(await _areNotificationsOn() ?? false)) return;
        alerted = true;
        final showing = await _plugin.getActiveNotifications();
        if (showing.any((notification) => notification.id == restId)) return;
        await _plugin.cancel(id: restId);
        await _plugin.show(
          id: restId,
          title: restOverTitle,
          body: restOverBody,
          notificationDetails: restOverDetails(alert),
        );
      } catch (e) {
        alerted = false;
        debugPrint('Rest alert failed: $e');
      }
    });
    return alerted;
  }

  Future<void> cancelRest() => _enqueue(() async {
    if (!_ready) return;
    try {
      await _plugin.cancel(id: restId);
    } catch (_) {
      // Nothing to cancel.
    }
  });

  // ---------- ongoing workout ----------

  /// Fixed id of the ongoing workout notification.
  static const ongoingId = 9998;

  /// What the notification shows now, to skip repeated calls.
  String? _ongoingContent;

  /// The "after rest" version is scheduled.
  bool _isAfterRestPending = false;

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
    final isResting = restEnd != null && next != null && restEnd.isAfter(DateTime.now());
    final text = ongoingText(routine, exercise, total, next: isResting ? next : null);
    final clockTime = isResting ? restEnd : startedAt;

    final content = '${text.title}|${text.body}|$clockTime';
    if (content == _ongoingContent) return _lastJob;
    _ongoingContent = content;

    return _enqueue(() async {
      if (!_ready) return;
      try {
        // cancel() also drops the shown one, so only when an "after rest" version is pending.
        if (_isAfterRestPending) await _plugin.cancel(id: ongoingId);
        _isAfterRestPending = false;
        await _plugin.show(
          id: ongoingId,
          title: text.title,
          body: text.body,
          notificationDetails: ongoingDetails(clockTime, countDown: isResting, sub: text.sub),
        );
        if (isResting) {
          await _scheduleAfterRest(ongoingText(routine, exercise, total), restEnd: restEnd, startedAt: startedAt);
        }
      } catch (e) {
        debugPrint('Workout notification failed: $e');
      }
    });
  }

  Future<void> _scheduleAfterRest(OngoingText text, {required DateTime restEnd, required DateTime startedAt}) async {
    for (final mode in _exactThenInexact) {
      try {
        await _plugin.zonedSchedule(
          id: ongoingId,
          title: text.title,
          body: text.body,
          scheduledDate: tz.TZDateTime.from(restEnd, tz.local),
          notificationDetails: ongoingDetails(startedAt, countDown: false, sub: text.sub),
          androidScheduleMode: mode,
        );
        _isAfterRestPending = true;
        return;
      } catch (_) {
        // Try the next mode; without any, the notification keeps its rest text until the app updates it.
      }
    }
  }

  Future<void> cancelOngoing() {
    _ongoingContent = null;
    return _enqueue(() async {
      if (!_ready) return;
      try {
        await _plugin.cancel(id: ongoingId);
        _isAfterRestPending = false;
      } catch (_) {
        // Nothing to cancel.
      }
    });
  }

  // ---------- permissions ----------

  /// Whether the phone lets Gym Pal notify (Android or iOS); null when unknown.
  Future<bool?> _areNotificationsOn() async {
    final android = _androidPlugin;
    if (android != null) return android.areNotificationsEnabled();
    final permissions = await _iosPlugin?.checkPermissions();
    return permissions?.isEnabled;
  }

  /// Asks for notification permission (Android 13+, iOS). True when allowed,
  /// or when there is nothing to ask (web, tests: init never ran). False when
  /// init failed on a phone, so the switch does not show reminders that never fire.
  Future<bool> requestPermission() async {
    if (!_ready) return !_initFailed;
    try {
      final android = _androidPlugin;
      if (android != null) return await android.requestNotificationsPermission() ?? false;
      final ios = _iosPlugin;
      if (ios != null) return await ios.requestPermissions(alert: true, sound: true) ?? false;
      return true;
    } catch (_) {
      return false;
    }
  }

  /// True once, on the first workout ever, when notifications are not yet on.
  /// Never on web or in tests (init never ran). The caller calls [markAsked]
  /// once the question is answered, so a kill mid-question asks again.
  Future<bool> shouldAskOnce() async {
    if (!_ready) return false;
    try {
      final askedFile = await _documentsFile(_askedFileName);
      if (await askedFile.exists()) return false;
      if (await _areNotificationsOn() ?? false) {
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
      final askedFile = await _documentsFile(_askedFileName);
      await askedFile.writeAsString('asked');
    } catch (_) {
      // Not fatal: the question comes once more.
    }
  }

  /// True once ever, when notifications are on (granted now or earlier) but
  /// exact alarms are not, so rest alerts could be late. Asked apart from
  /// [shouldAskOnce], which a phone with notifications already on skips.
  Future<bool> shouldAskOnTimeOnce() async {
    if (!_ready) return false;
    try {
      final askedFile = await _documentsFile(_onTimeAskedFileName);
      if (await askedFile.exists()) return false;
      if (!(await _areNotificationsOn() ?? false)) return false;
      if (await canAlertOnTime()) return false;
      await askedFile.writeAsString('asked');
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
      return await _androidPlugin?.canScheduleExactNotifications() ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Opens Android's "Alarms & reminders" switch for Gym Pal; inexact stays the fallback.
  Future<void> requestOnTimeAlerts() async {
    if (!_ready) return;
    try {
      await _androidPlugin?.requestExactAlarmsPermission();
    } catch (_) {
      // Alerts stay inexact.
    }
  }

  // Marker files: a question whose file exists is not asked again.
  static const _askedFileName = 'notify_asked';
  static const _onTimeAskedFileName = 'ontime_asked';

  Future<File> _documentsFile(String name) async {
    final directory = await getApplicationDocumentsDirectory();
    return File('${directory.path}/$name');
  }
}
