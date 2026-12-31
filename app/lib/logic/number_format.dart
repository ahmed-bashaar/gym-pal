/// "82.5", "20", "1.25": at most two decimals, no trailing zeros.
String formatKg(double kg) => kg.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');

/// "1:05"
String formatSeconds(int seconds) => '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
