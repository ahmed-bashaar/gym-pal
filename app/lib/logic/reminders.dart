import '../data/day.dart';
import '../data/models.dart';
import 'schedule.dart';

/// One local notification to schedule.
class Reminder {
  final int id;
  final String planId;

  /// Local wall-clock time to fire.
  final DateTime at;
  final String title;
  final String body;
  const Reminder({required this.id, required this.planId, required this.at, required this.title, required this.body});
}

/// Only plans with a due day can remind; in-order plans have none.
bool canRemind(Plan p) => p.when != When.inOrder;

/// Pure: the reminders to schedule from [now] over the next [horizon] days.
/// At most one per plan per due day, never on a day the plan is already done,
/// never in the past. Rescheduled on every change and on app resume.
List<Reminder> plannedReminders(
  List<Plan> plans,
  List<Workout> ws,
  DateTime now, {
  required String Function(Plan) routineName,
  int horizon = 60,
}) {
  // Far enough ahead that a user away for weeks still gets reminded; ids pi*100+i need horizon < 100.
  assert(horizon < 100);
  final today = dayOf(now);
  final out = <Reminder>[];
  for (var pi = 0; pi < plans.length; pi++) {
    final p = plans[pi];
    if (!p.reminderOn || !canRemind(p)) continue;
    final s = planStatus(p, ws, today);
    // Every N: from the next due day (today if due now), then every N after.
    final base = s.state == PlanState.today ? today : (s.nextDay ?? today);
    for (var i = 0; i < horizon; i++) {
      final d = addDays(today, i);
      final at = DateTime(d.year, d.month, d.day, p.reminderMinutes ~/ 60, p.reminderMinutes % 60);
      if (!at.isAfter(now)) continue;
      if (i == 0 && s.state == PlanState.doneToday) continue;
      final due = switch (p.when) {
        When.setDays => p.days & (1 << weekdayIndex(d)) != 0,
        // Every N: the next due day only (it moves with each workout), then every N after.
        When.everyN => !d.isBefore(base) && daysBetween(base, d) % p.everyN == 0,
        When.inOrder => false,
      };
      if (!due) continue;
      out.add(
        Reminder(
          // Stable id per plan and day offset, so rescheduling replaces.
          id: pi * 100 + i,
          planId: p.id,
          at: at,
          title: '${p.name}: ${routineName(p)} today',
          body: 'Tap to start when you’re ready.',
        ),
      );
    }
  }
  return out;
}
