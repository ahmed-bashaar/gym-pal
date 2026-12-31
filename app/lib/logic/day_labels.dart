import '../data/day.dart';

/// "Today", "Wed" (within the last 6 days), "Fri 4 Dec" or, in another year, "Thu 4 Dec 2025".
String historyDay(DateTime day, DateTime today) {
  final daysAgo = daysBetween(day, today);
  if (daysAgo <= 0) return 'Today';
  if (daysAgo < 7) return weekdayShort[weekdayIndex(day)];
  return '${longDay(day)}${_otherYear(day, today)}';
}

/// "This week", "Last week" or "Week of 7 Dec". Both arguments are the first day of a week.
String historyWeek(DateTime week, DateTime thisWeek) {
  if (week == thisWeek) return 'This week';
  if (week == addDays(thisWeek, -7)) return 'Last week';
  return 'Week of ${shortDay(week, thisWeek)}';
}

/// "4 Dec", or "4 Dec 2025" in another year than [today].
String shortDay(DateTime day, DateTime today) => '${day.day} ${monthShort[day.month - 1]}${_otherYear(day, today)}';

String _otherYear(DateTime day, DateTime today) => day.year == today.year ? '' : ' ${day.year}';
