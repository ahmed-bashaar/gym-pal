import 'package:intl/date_symbol_data_local.dart';

import '../data/day.dart';
import '../data/models.dart';

/// What Train shows for one plan today.
enum PlanState {
  /// Due (set day / every-N reached) or Ready (in order): a Today card.
  today,

  /// Already trained in this plan today: a Today card in its done state.
  doneToday,

  /// Not due today: a Coming up card.
  comingUp,
}

class PlanStatus {
  final PlanState state;

  /// Next day the plan is due (null for in-order plans, which have no day).
  final DateTime? nextDay;

  /// Latest localDate of a counting workout in this plan.
  final DateTime? lastDone;

  const PlanStatus(this.state, {this.nextDay, this.lastDone});
}

/// The single pure function behind Train. [today] is a day (UTC midnight).
/// [weekFirstDay] is the locale's first weekday as a mask index (Mon = 0).
PlanStatus planStatus(Plan plan, List<Workout> workouts, DateTime today, {int weekFirstDay = 0}) {
  final last = lastDone(plan, workouts);
  // A future lastDone (clock moved back) counts as today.
  final isDoneToday = last != null && !last.isBefore(today);

  switch (plan.when) {
    case When.setDays:
      if (isDoneToday) {
        final nextDay = nextMaskDay(plan.days, addDays(today, 1));
        return PlanStatus(PlanState.doneToday, nextDay: nextDay, lastDone: last);
      }
      final nextDay = nextMaskDay(plan.days, today);
      final state = nextDay == today ? PlanState.today : PlanState.comingUp;
      return PlanStatus(state, nextDay: nextDay, lastDone: last);

    case When.everyN:
      final dueOn = last == null ? parseDay(plan.whenChangedOn) : addDays(last, plan.everyN);
      if (isDoneToday) return PlanStatus(PlanState.doneToday, nextDay: dueOn, lastDone: last);
      if (!today.isBefore(dueOn)) return PlanStatus(PlanState.today, nextDay: today, lastDone: last);
      return PlanStatus(PlanState.comingUp, nextDay: dueOn, lastDone: last);

    case When.inOrder:
      // Aim met this week still shows Ready ("Ready any time").
      return PlanStatus(isDoneToday ? PlanState.doneToday : PlanState.today, lastDone: last);
  }
}

/// The latest day with a counting workout of [plan].
DateTime? lastDone(Plan plan, List<Workout> workouts) {
  DateTime? last;
  for (final workout in _countingWorkouts(plan, workouts)) {
    final day = parseDay(workout.localDate);
    if (last == null || day.isAfter(last)) last = day;
  }
  return last;
}

/// First mask day on or after [from].
DateTime nextMaskDay(int dayMask, DateTime from) {
  for (var i = 0; i < 7; i++) {
    final day = addDays(from, i);
    if (maskHasWeekday(dayMask, weekdayIndex(day))) return day;
  }
  return from; // mask 0 never saved; defensive
}

/// Whether [dayMask] (see [Plan.days]) includes [weekday], Mon = 0.
bool maskHasWeekday(int dayMask, int weekday) => dayMask & (1 << weekday) != 0;

/// Moves nextRoutineId after a saved workout. Only a workout of the next
/// routine moves it; off-order picks and Repeat from History never do.
void advanceRotation(Plan plan, Workout workout) {
  final wasNext = workout.routineId != null && workout.routineId == plan.nextRoutineId;
  if (!wasNext || !workout.counts || workout.repeat) return;

  final index = plan.routineIds.indexOf(plan.nextRoutineId);
  if (index < 0) return;
  plan.nextRoutineId = plan.routineIds[(index + 1) % plan.routineIds.length];
}

/// First weekday of [locale] (e.g. 'en_GB') as a mask index (Mon = 0). The region decides, whatever
/// the language (an English phone in Germany); without a region the language does, else Sunday.
int localeWeekFirstDay(String locale) {
  final parts = locale.split('_');
  final region = parts.length > 1 ? parts.last : null;
  if (region == null) return dateTimeSymbolMap()[locale]?.FIRSTDAYOFWEEK ?? _sunday;

  if (_sundayRegions.contains(region)) return _sunday;
  if (_saturdayRegions.contains(region)) return _saturday;
  return region == 'MV' ? _friday : _monday;
}

const _monday = 0;
const _friday = 4;
const _saturday = 5;
const _sunday = 6;

// From Unicode CLDR 48 week data; everywhere else starts on Monday, but the Maldives on Friday.
const _saturdayRegions = {'AF', 'BH', 'DJ', 'DZ', 'EG', 'IQ', 'IR', 'JO', 'KW', 'LY', 'OM', 'QA', 'SD', 'SY'};
const _sundayRegions = {
  ...{'AG', 'AS', 'BD', 'BR', 'BS', 'BT', 'BW', 'BZ', 'CA', 'CO', 'DM', 'DO', 'ET', 'GT', 'GU', 'HK', 'HN', 'ID'},
  ...{'IL', 'IN', 'IS', 'JM', 'JP', 'KE', 'KH', 'KR', 'LA', 'MH', 'MM', 'MO', 'MT', 'MX', 'MZ', 'NI', 'NP', 'PA'},
  ...{'PE', 'PH', 'PK', 'PR', 'PT', 'PY', 'SA', 'SG', 'ST', 'SV', 'TH', 'TL', 'TT', 'TW', 'UM', 'US', 'VE', 'VI'},
  ...{'WS', 'YE', 'ZA', 'ZW'},
};

// ---------- labels ----------

/// "Today", "Tomorrow", "Sun" or "In 2 days"; null for in-order plans, which have no day.
String? whenLabel(Plan plan, PlanStatus status, DateTime today) {
  final nextDay = status.nextDay;
  if (plan.when == When.inOrder || nextDay == null) return null;

  final daysAway = daysBetween(today, nextDay);
  if (daysAway <= 0) return 'Today';
  if (daysAway == 1) return 'Tomorrow';
  if (plan.when == When.everyN) return 'In $daysAway days';
  return weekdayShort[weekdayIndex(nextDay)];
}

/// "Next: Sun · Pull day", or "Next: Pull day" when the plan has no day.
String nextLine(Plan plan, PlanStatus status, DateTime today, String routineName) {
  final label = whenLabel(plan, status, today);
  return label == null ? 'Next: $routineName' : 'Next: $label · $routineName';
}

/// The plan's rule as a short line: "Tue Fri Sun", "Every other day", "3 a week".
String ruleLabel(Plan plan, {int weekFirstDay = 0}) {
  switch (plan.when) {
    case When.setDays:
      final weekdays = [for (var i = 0; i < 7; i++) (weekFirstDay + i) % 7];
      final chosenDays = weekdays.where((weekday) => maskHasWeekday(plan.days, weekday));
      return chosenDays.map((weekday) => weekdayShort[weekday]).join(' ');
    case When.everyN:
      return everyNLabel(plan.everyN);
    case When.inOrder:
      return plan.weeklyAim == null ? 'In order' : '${plan.weeklyAim} a week';
  }
}

String everyNLabel(int days) => switch (days) {
  1 => 'Every day',
  2 => 'Every other day',
  _ => 'Every $days days',
};

/// Weekly count line for Finish: "2 of 3 this week" or "3 this week".
String weekCountLabel(Plan plan, List<Workout> workouts, DateTime day, {int weekFirstDay = 0}) {
  final start = weekStart(day, weekFirstDay);
  final end = addDays(start, 7);
  final doneCount = _countingWorkouts(plan, workouts).where((workout) {
    final workoutDay = parseDay(workout.localDate);
    return !workoutDay.isBefore(start) && workoutDay.isBefore(end);
  }).length;

  final goal = switch (plan.when) {
    When.setDays => _dueDaysInWeek(plan, start),
    When.inOrder => plan.weeklyAim,
    When.everyN => null,
  };
  if (goal == null || goal == 0 || doneCount > goal) return '$doneCount this week';
  return '$doneCount of $goal this week';
}

/// Set days in the week from [start], without those before the plan's days were chosen.
int _dueDaysInWeek(Plan plan, DateTime start) {
  final daysChosenOn = parseDay(plan.whenChangedOn);
  final week = [for (var i = 0; i < 7; i++) addDays(start, i)];
  return week.where((day) => !day.isBefore(daysChosenOn) && maskHasWeekday(plan.days, weekdayIndex(day))).length;
}

Iterable<Workout> _countingWorkouts(Plan plan, List<Workout> workouts) =>
    workouts.where((workout) => workout.planId == plan.id && workout.counts && workout.finishedAt != null);
