import '../data/day.dart';

/// "Today", "Wed" (within the last 6 days) or "Fri 4 Dec".
String historyDay(DateTime day, DateTime today) {
  final daysAgo = daysBetween(day, today);
  if (daysAgo <= 0) return 'Today';
  if (daysAgo < 7) return weekdayShort[weekdayIndex(day)];
  return longDay(day);
}

/// "This week", "Last week" or "Week of 7 Dec". Both arguments are the first day of a week.
String historyWeek(DateTime week, DateTime thisWeek) {
  if (week == thisWeek) return 'This week';
  if (week == addDays(thisWeek, -7)) return 'Last week';
  return 'Week of ${shortDay(week)}';
}

/// "4 Dec"
String shortDay(DateTime day) => '${day.day} ${monthShort[day.month - 1]}';
