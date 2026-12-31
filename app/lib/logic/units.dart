import 'targets.dart' show formatKg;

/// Weights are always stored in kg; these convert for display and input only.
const kgPerLb = 0.45359237;
const kgPlates = [25.0, 20.0, 15.0, 10.0, 5.0, 2.5, 1.25];
const lbPlates = [45.0, 35.0, 25.0, 10.0, 5.0, 2.5];

/// Stored kg in the display unit, rounded to 0.01 so conversions round-trip
/// (135 lb → 61.235 kg → 135 lb).
double toDisplay(double kg, String units) => units == 'lb' ? (kg / kgPerLb * 100).roundToDouble() / 100 : kg;

double fromDisplay(double v, String units) => units == 'lb' ? v * kgPerLb : v;

/// The number only: "82.5", "135", "181.9" (lb shows at most one decimal).
String formatWeight(double kg, String units) =>
    formatKg(units == 'lb' ? (toDisplay(kg, units) * 10).roundToDouble() / 10 : kg);

/// "82.5 kg", "135 lb".
String formatWeightWithUnit(double kg, String units) => '${formatWeight(kg, units)} $units';

/// One stepper press to the next weight on the increment grid in the display unit
/// (44.09 lb + a 5 lb step → 45 lb, not 49.09), never below [minKg].
double stepWeight(double kg, int dir, double incKg, String units, {double minKg = 0}) {
  final inc = toDisplay(incKg, units), cur = toDisplay(kg, units);
  final v = inc <= 0 ? cur : (dir > 0 ? (cur / inc + 1e-6).floor() + 1 : (cur / inc - 1e-6).ceil() - 1) * inc;
  final min = toDisplay(minKg, units);
  return fromDisplay(v < min ? min : v, units);
}

/// A target rounded to a weight you can load: lb to the increment (5 lb by
/// default), kg to 0.25 so kg increments like 1.25 stay exact. [down] never rounds up.
double roundToLoadable(double kg, String units, double incKg, {bool down = false}) {
  final step = units == 'lb' ? toDisplay(incKg, units) : 0.25;
  if (step <= 0) return kg;
  final n = toDisplay(kg, units) / step;
  final v = fromDisplay((down ? (n + 1e-6).floorToDouble() : n.roundToDouble()) * step, units);
  return down && v <= 0 ? kg : v;
}

/// Middle warm-up weight (~60% of the working weight), loadable in 5 kg / 10 lb steps.
double warmUpKg(double workKg, String units) {
  final step = units == 'lb' ? 10.0 : 5.0;
  return fromDisplay((toDisplay(workKg * .6, units) / step).roundToDouble() * step, units);
}

/// Plates per side in the display unit, e.g. [25, 5, 1.25] or [45, 10]. Null if below the bar.
List<double>? platesPerSide(double totalKg, double barKg, String units) {
  final total = toDisplay(totalKg, units), bar = toDisplay(barKg, units);
  if (total + 1e-6 < bar) return null;
  var side = (total - bar) / 2;
  final out = <double>[];
  for (final p in units == 'lb' ? lbPlates : kgPlates) {
    while (side + 1e-6 >= p) {
      out.add(p);
      side -= p;
    }
  }
  return out;
}
