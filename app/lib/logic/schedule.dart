import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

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

Iterable<Workout> _counting(Plan p, List<Workout> ws) =>
    ws.where((w) => w.planId == p.id && w.counts && w.finishedAt != null);

DateTime? lastDone(Plan p, List<Workout> ws) {
  DateTime? last;
  for (final w in _counting(p, ws)) {
    final d = parseDay(w.localDate);
    if (last == null || d.isAfter(last)) last = d;
  }
  return last;
}

/// First mask day on or after [from].
DateTime nextMaskDay(int mask, DateTime from) {
  for (var i = 0; i < 7; i++) {
    final d = addDays(from, i);
    if (mask & (1 << weekdayIndex(d)) != 0) return d;
  }
  return from; // mask 0 never saved; defensive
}

/// The single pure function behind Train. [today] is a day (UTC midnight).
/// [weekFirstDay] is the locale's first weekday as a mask index (Mon = 0).
PlanStatus planStatus(Plan p, List<Workout> ws, DateTime today, {int weekFirstDay = 0}) {
  final last = lastDone(p, ws);
  // A future lastDone (clock moved back) counts as today.
  final doneToday = last != null && !last.isBefore(today);
  switch (p.when) {
    case When.setDays:
      if (doneToday) {
        return PlanStatus(PlanState.doneToday, nextDay: nextMaskDay(p.days, addDays(today, 1)), lastDone: last);
      }
      final next = nextMaskDay(p.days, today);
      return PlanStatus(next == today ? PlanState.today : PlanState.comingUp, nextDay: next, lastDone: last);
    case When.everyN:
      final dueOn = last == null ? parseDay(p.whenChangedOn) : addDays(last, p.everyN);
      if (doneToday) return PlanStatus(PlanState.doneToday, nextDay: dueOn, lastDone: last);
      if (!today.isBefore(dueOn)) return PlanStatus(PlanState.today, nextDay: today, lastDone: last);
      return PlanStatus(PlanState.comingUp, nextDay: dueOn, lastDone: last);
    case When.inOrder:
      if (doneToday) return PlanStatus(PlanState.doneToday, lastDone: last);
      // Aim met this week still shows Ready ("Ready any time").
      return PlanStatus(PlanState.today, lastDone: last);
  }
}

/// "Today", "Tomorrow", "Sun" or "In 2 days"; null for in-order plans, which have no day.
String? whenLabel(Plan p, PlanStatus s, DateTime today) {
  final next = s.nextDay;
  if (p.when == When.inOrder || next == null) return null;
  final gap = daysBetween(today, next);
  if (gap <= 0) return 'Today';
  if (gap == 1) return 'Tomorrow';
  if (p.when == When.everyN) return 'In $gap days';
  return weekdayShort[weekdayIndex(next)];
}

/// "Next: Sun · Pull day", or "Next: Pull day" when the plan has no day.
String nextLine(Plan p, PlanStatus s, DateTime today, String routineName) =>
    'Next: ${[?whenLabel(p, s, today), routineName].join(' · ')}';

/// The plan's rule as a short line: "Tue Fri Sun", "Every other day", "3 a week".
String ruleLabel(Plan p, {int weekFirstDay = 0}) {
  switch (p.when) {
    case When.setDays:
      return [
        for (var i = 0; i < 7; i++)
          if (p.days & (1 << ((weekFirstDay + i) % 7)) != 0) weekdayShort[(weekFirstDay + i) % 7],
      ].join(' ');
    case When.everyN:
      return everyNLabel(p.everyN);
    case When.inOrder:
      return p.weeklyAim == null ? 'In order' : '${p.weeklyAim} a week';
  }
}

String everyNLabel(int n) => n == 1
    ? 'Every day'
    : n == 2
    ? 'Every other day'
    : 'Every $n days';

/// Weekly count line for Finish: "2 of 3 this week" or "3 this week".
String weekCountLabel(Plan p, List<Workout> ws, DateTime day, {int weekFirstDay = 0}) {
  final start = weekStart(day, weekFirstDay);
  final end = addDays(start, 7);
  final n = _counting(p, ws).where((w) {
    final d = parseDay(w.localDate);
    return !d.isBefore(start) && d.isBefore(end);
  }).length;
  int? of;
  if (p.when == When.setDays) {
    final changed = parseDay(p.whenChangedOn);
    var d = 0;
    for (var i = 0; i < 7; i++) {
      final x = addDays(start, i);
      if (!x.isBefore(changed) && p.days & (1 << weekdayIndex(x)) != 0) d++;
    }
    of = d;
  } else if (p.when == When.inOrder) {
    of = p.weeklyAim;
  }
  if (of == null || of == 0 || n > of) return '$n this week';
  return '$n of $of this week';
}

/// Moves nextRoutineId after a saved workout. Only a workout of the next
/// routine moves it; off-order picks and Repeat from History never do.
void advanceRotation(Plan p, Workout w) {
  if (!w.counts || w.repeat || w.routineId == null || w.routineId != p.nextRoutineId) return;
  final i = p.routineIds.indexOf(w.routineId!);
  if (i < 0) return;
  p.nextRoutineId = p.routineIds[(i + 1) % p.routineIds.length];
}

/// First weekday of [locale] (e.g. 'en_GB') as a mask index (Mon = 0); Sunday when unknown.
int localeWeekFirstDay(String locale) {
  final symbols = dateTimeSymbolMap();
  final key = Intl.verifiedLocale(locale, symbols.containsKey, onFailure: (_) => null);
  return symbols[key]?.FIRSTDAYOFWEEK ?? 6;
}
