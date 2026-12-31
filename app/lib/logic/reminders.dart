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

/// Most reminders scheduled at once (Android caps an app at 500 alarms; stay well under).
const maxReminders = 400;

/// Only plans with a due day can remind; in-order plans have none.
bool canRemind(Plan plan) => plan.when != When.inOrder;

/// Pure: the reminders to schedule from [now] over the next [horizon] days.
/// At most one per plan per due day, never on a day the plan is already done,
/// or in training ([activePlanId]), never in the past. Rescheduled on every change and on app resume, so three
/// weeks ahead covers a user away for a while.
List<Reminder> plannedReminders(
  List<Plan> plans,
  List<Workout> workouts,
  DateTime now, {
  required String Function(Plan) routineName,
  String? activePlanId,
  int horizon = 21,
}) {
  assert(horizon < _idsPerPlan);
  final today = dayOf(now);
  final reminders = <Reminder>[];

  for (var planIndex = 0; planIndex < plans.length; planIndex++) {
    final plan = plans[planIndex];
    if (!plan.reminderOn || !canRemind(plan)) continue;
    final status = planStatus(plan, workouts, today);
    final isTrainedToday = status.state == PlanState.doneToday || plan.id == activePlanId;

    for (var dayOffset = 0; dayOffset < horizon; dayOffset++) {
      final day = addDays(today, dayOffset);
      final at = _atMinutes(day, plan.reminderMinutes);
      if (!at.isAfter(now)) continue;
      if (dayOffset == 0 && isTrainedToday) continue;
      if (!_isDueOn(day, plan, status, today)) continue;
      if (reminders.length >= maxReminders) return reminders;

      reminders.add(
        Reminder(
          id: _reminderId(planIndex, dayOffset),
          planId: plan.id,
          at: at,
          // No "today": a phone that was off shows it when it is back on, maybe a day later.
          title: '${plan.name}: ${routineName(plan)}',
          body: 'Tap to start when you’re ready.',
        ),
      );
    }
  }
  return reminders;
}

const _idsPerPlan = 100;

/// Stable per plan and day offset, so rescheduling replaces. Stays below 9000:
/// the ongoing workout notification is 9998, the rest alert 9999.
int _reminderId(int planIndex, int dayOffset) => (planIndex % 90) * _idsPerPlan + dayOffset;

DateTime _atMinutes(DateTime day, int minutesAfterMidnight) =>
    DateTime(day.year, day.month, day.day, minutesAfterMidnight ~/ 60, minutesAfterMidnight % 60);

bool _isDueOn(DateTime day, Plan plan, PlanStatus status, DateTime today) {
  switch (plan.when) {
    case When.setDays:
      return maskHasWeekday(plan.days, weekdayIndex(day));
    case When.everyN:
      // From the next due day (today if due now; it moves with each workout), then every N after.
      final firstDue = status.state == PlanState.today ? today : (status.nextDay ?? today);
      return !day.isBefore(firstDue) && daysBetween(firstDue, day) % plan.everyN == 0;
    case When.inOrder:
      return false;
  }
}
