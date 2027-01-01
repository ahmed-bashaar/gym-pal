import 'package:flutter_local_notifications/flutter_local_notifications.dart';

const reminderDetails = NotificationDetails(
  android: AndroidNotificationDetails(
    'reminders',
    'Workout reminders',
    channelDescription: 'Opt-in reminders on a routine’s due days',
  ),
  iOS: DarwinNotificationDetails(),
);

const restOverTitle = 'Rest over';
const restOverBody = 'Time for your next set.';

/// [alert] is 'vibrate', 'sound' or 'both'. Android fixes sound and vibration per
/// channel, so one channel per choice. iOS vibrates only along with a sound, so there
/// every choice has one.
NotificationDetails restOverDetails(String alert) {
  final playsSound = alert != 'vibrate';
  final vibrates = alert != 'sound';
  return NotificationDetails(
    android: AndroidNotificationDetails(
      'rest_$alert',
      alert == 'both' ? 'Rest timer' : 'Rest timer ($alert)',
      channelDescription: 'When your rest is over',
      importance: Importance.high,
      priority: Priority.high,
      playSound: playsSound,
      enableVibration: vibrates,
      // The in-app "rest over now" and the scheduled one never alert twice.
      onlyAlertOnce: true,
    ),
    iOS: const DarwinNotificationDetails(presentSound: true),
  );
}

class OngoingText {
  final String title;
  final String body;
  final String sub;

  const OngoingText({required this.title, required this.body, required this.sub});
}

/// Text of the ongoing workout notification. [next] (what comes after the
/// rest, e.g. "82.5 kg × 8") is set only while resting.
OngoingText ongoingText(String routine, int exercise, int total, {String? next}) {
  final isResting = next != null;
  return OngoingText(
    title: '$routine · in progress',
    body: isResting ? 'Resting · next $next' : 'Exercise $exercise of $total',
    sub: isResting ? 'Rest' : 'Elapsed',
  );
}

/// The ongoing workout notification: silent, with a clock counting down to or up from [clockTime].
NotificationDetails ongoingDetails(DateTime clockTime, {required bool countDown, required String sub}) =>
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
        when: clockTime.millisecondsSinceEpoch,
        usesChronometer: true,
        chronometerCountDown: countDown,
      ),
      iOS: const DarwinNotificationDetails(presentSound: false, presentBanner: false, presentList: true),
    );
