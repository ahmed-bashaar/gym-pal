import 'package:timezone/timezone.dart' as tz;

/// A real IANA zone for the phone's [id]: as is, else its current name, else a
/// fixed Etc/GMT±N zone at [offset], else any zone at [offset] today. The native
/// side looks the name up again, so it must never be made up.
tz.Location resolveZone(String id, Duration offset) {
  final candidateNames = [id, ?_currentNames[id], ?_fixedOffsetZone(offset)];
  for (final name in candidateNames) {
    try {
      return tz.getLocation(name);
    } catch (_) {
      // Unknown to the bundled database: try the next name.
    }
  }

  final now = DateTime.now().millisecondsSinceEpoch;
  return tz.timeZoneDatabase.locations.values.firstWhere(
    (location) => location.timeZone(now).offset == offset,
    orElse: () => tz.getLocation('Etc/UTC'),
  );
}

/// "Etc/GMT-5" for UTC+5: the signs in these names are reversed. Null when [offset] is not in whole hours.
String? _fixedOffsetZone(Duration offset) {
  if (offset.inMinutes % 60 != 0) return null;
  final hours = offset.inMinutes ~/ 60;
  if (hours == 0) return 'Etc/UTC';
  return hours > 0 ? 'Etc/GMT-$hours' : 'Etc/GMT+${-hours}';
}

/// Old names phones still report that the bundled tz database leaves out.
const _currentNames = {
  'Asia/Calcutta': 'Asia/Kolkata',
  'Asia/Saigon': 'Asia/Ho_Chi_Minh',
  'Asia/Katmandu': 'Asia/Kathmandu',
  'Asia/Rangoon': 'Asia/Yangon',
  'Asia/Dacca': 'Asia/Dhaka',
  'Asia/Thimbu': 'Asia/Thimphu',
  'Asia/Ujung_Pandang': 'Asia/Makassar',
  'Asia/Chongqing': 'Asia/Shanghai',
  'Asia/Chungking': 'Asia/Shanghai',
  'Asia/Harbin': 'Asia/Shanghai',
  'Asia/Istanbul': 'Europe/Istanbul',
  'Europe/Kiev': 'Europe/Kyiv',
  'Europe/Uzhgorod': 'Europe/Kyiv',
  'Europe/Zaporozhye': 'Europe/Kyiv',
  'America/Buenos_Aires': 'America/Argentina/Buenos_Aires',
  'America/Godthab': 'America/Nuuk',
  'America/Indianapolis': 'America/Indiana/Indianapolis',
  'Atlantic/Faeroe': 'Atlantic/Faroe',
  'Pacific/Enderbury': 'Pacific/Kanton',
  'US/Eastern': 'America/New_York',
  'US/Central': 'America/Chicago',
  'US/Mountain': 'America/Denver',
  'US/Arizona': 'America/Phoenix',
  'US/Pacific': 'America/Los_Angeles',
  'US/Alaska': 'America/Anchorage',
  'US/Hawaii': 'Pacific/Honolulu',
  'Australia/ACT': 'Australia/Sydney',
  'Australia/NSW': 'Australia/Sydney',
  'GMT': 'Etc/UTC',
  'UTC': 'Etc/UTC',
  'UCT': 'Etc/UTC',
  'Universal': 'Etc/UTC',
  'Zulu': 'Etc/UTC',
  'Etc/Universal': 'Etc/UTC',
};
