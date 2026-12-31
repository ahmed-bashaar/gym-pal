import 'targets.dart' show formatSeconds;

const _maxClockSeconds = 1 << 31;

/// "12:40"; a negative duration (the phone's clock was moved back) shows as "0:00".
String formatClock(Duration duration) => formatSeconds(duration.inSeconds.clamp(0, _maxClockSeconds));

/// A countdown rounds up to the next whole second, so it shows "0:01" until it ends.
String formatRestLeft(Duration left) => formatClock(left + const Duration(milliseconds: 999));
