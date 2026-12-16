// Calendar-day helpers. A "day" is a DateTime at UTC midnight, so adding
// days never trips over DST. Stored as "yyyy-mm-dd".

DateTime dayOf(DateTime local) => DateTime.utc(local.year, local.month, local.day);

DateTime parseDay(String s) {
  final p = s.split('-');
  return DateTime.utc(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime addDays(DateTime d, int n) => DateTime.utc(d.year, d.month, d.day + n);

int daysBetween(DateTime a, DateTime b) => b.difference(a).inDays;

/// Monday = 0 … Sunday = 6 (matches the plan day mask).
int weekdayIndex(DateTime d) => d.weekday - 1;

/// Start of the week containing [d]. [firstDay] uses the mask index (Mon = 0, Sun = 6).
DateTime weekStart(DateTime d, int firstDay) =>
    addDays(d, -((weekdayIndex(d) - firstDay) % 7));

const weekdayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const monthShort = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "Fri 18 Dec"
String longDay(DateTime d) => '${weekdayShort[weekdayIndex(d)]} ${d.day} ${monthShort[d.month - 1]}';
