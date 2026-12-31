// Calendar-day helpers. A "day" is a DateTime at UTC midnight, so adding
// days never trips over DST. Stored as "yyyy-mm-dd".

const weekdayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const monthShort = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

DateTime dayOf(DateTime local) => DateTime.utc(local.year, local.month, local.day);

/// Reads a [dayKey] back.
DateTime parseDay(String key) {
  final parts = key.split('-');
  return DateTime.utc(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
}

/// Whether [value] is a [dayKey] of a real day.
bool isDayKey(Object? value) {
  if (value is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) return false;
  return dayKey(parseDay(value)) == value; // 2026-02-31 would come back as 2026-03-03
}

/// "2026-12-18"
String dayKey(DateTime day) {
  final year = day.year.toString().padLeft(4, '0');
  final month = day.month.toString().padLeft(2, '0');
  final dayOfMonth = day.day.toString().padLeft(2, '0');
  return '$year-$month-$dayOfMonth';
}

DateTime addDays(DateTime day, int count) => DateTime.utc(day.year, day.month, day.day + count);

int daysBetween(DateTime from, DateTime to) => to.difference(from).inDays;

/// Monday = 0 … Sunday = 6 (matches the plan day mask).
int weekdayIndex(DateTime day) => day.weekday - 1;

/// Start of the week containing [day]. [firstDay] uses the mask index (Mon = 0, Sun = 6).
DateTime weekStart(DateTime day, int firstDay) {
  final daysSinceStart = (weekdayIndex(day) - firstDay) % 7;
  return addDays(day, -daysSinceStart);
}

/// "Fri 18 Dec"
String longDay(DateTime day) => '${weekdayShort[weekdayIndex(day)]} ${day.day} ${monthShort[day.month - 1]}';
