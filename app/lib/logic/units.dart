import 'dart:math' as math;

import 'number_format.dart';

// Weights are always stored in kg; these convert for display and input only.
// `units` is 'kg' or 'lb' throughout.

const kgPerLb = 0.45359237;
const kgPlates = [25.0, 20.0, 15.0, 10.0, 5.0, 2.5, 1.25];
const lbPlates = [45.0, 35.0, 25.0, 10.0, 5.0, 2.5];

const _lbStep = 5.0;
const _smallestLbStep = 2.5;

/// Absorbs floating point error when a weight sits exactly on a step or plate.
const _tolerance = 1e-6;

/// Stored kg in the display unit, rounded to 0.01 so conversions round-trip
/// (135 lb → 61.235 kg → 135 lb).
double toDisplay(double kg, String units) => units == 'lb' ? (kg / kgPerLb * 100).roundToDouble() / 100 : kg;

double fromDisplay(double displayWeight, String units) => units == 'lb' ? displayWeight * kgPerLb : displayWeight;

/// [kg] as [fromDisplay] gives it when it is a pound weight but for floating point error
/// (220 lb + 5 lb in kg is not quite 225 lb), so that stored weights compare equal. Others stay as they are.
double withoutPoundError(double kg) {
  final pounds = fromDisplay(toDisplay(kg, 'lb'), 'lb');
  return _isInPounds(kg) ? pounds : kg;
}

/// Whether [kg] is a weight entered in lb, such as 12 lb, and not one that only shows as 26.46 lb.
bool _isInPounds(double kg) => (fromDisplay(toDisplay(kg, 'lb'), 'lb') - kg).abs() < 1e-9;

/// The number only: "82.5", "135", "181.9" (lb shows at most one decimal).
String formatWeight(double kg, String units) {
  if (units != 'lb') return formatKg(kg);
  final poundsToOneDecimal = (toDisplay(kg, units) * 10).roundToDouble() / 10;
  return formatKg(poundsToOneDecimal);
}

/// "82.5 kg", "135 lb".
String formatWeightWithUnit(double kg, String units) => '${formatWeight(kg, units)} $units';

/// One stepper press to the next weight on the increment grid in the display unit
/// (44.09 lb + a 5 lb step → 45 lb, not 49.09), never below [minKg].
/// [direction] is 1 for up, -1 for down.
double stepWeight(double kg, int direction, double incrementKg, String units, {double minKg = 0}) {
  final current = toDisplay(kg, units);
  final increment = toDisplay(incrementKg, units);
  final stepped = increment <= 0 ? current : _nextOnGrid(current, direction, increment);
  final minimum = toDisplay(minKg, units);
  return fromDisplay(stepped < minimum ? minimum : stepped, units);
}

double _nextOnGrid(double current, int direction, double increment) {
  final position = current / increment;
  final nextPosition = direction > 0 ? (position + _tolerance).floor() + 1 : (position - _tolerance).ceil() - 1;
  return nextPosition * increment;
}

/// A target rounded to a weight you can load: lb to the increment (5 lb at most, or a multiple of
/// 2.5 lb left as it is), kg to 0.25 so kg increments like 1.25 stay exact. [down] never rounds up,
/// and leaves a weight entered in lb as it is: that dumbbell exists.
double roundToLoadable(double kg, String units, double incrementKg, {bool down = false}) {
  final step = units == 'lb' ? math.min(toDisplay(incrementKg, units), _lbStep) : 0.25;
  final isLoadable = units == 'lb' && _isMultiple(toDisplay(kg, units), _smallestLbStep);
  final wasUsedBefore = down && units == 'lb' && _isInPounds(kg);
  if (isLoadable || wasUsedBefore) return withoutPoundError(kg);
  if (step <= 0) return kg;

  final stepCount = toDisplay(kg, units) / step;
  final wholeSteps = down ? (stepCount + _tolerance).floorToDouble() : stepCount.roundToDouble();
  final rounded = fromDisplay(wholeSteps * step, units);

  final roundedAwayToNothing = down && rounded <= 0;
  return roundedAwayToNothing ? kg : rounded;
}

bool _isMultiple(double value, double step) {
  final stepCount = value / step;
  return (stepCount - stepCount.roundToDouble()).abs() < _tolerance;
}

/// Middle warm-up weight (~60% of the working weight), loadable in 5 kg / 10 lb steps.
double warmUpKg(double workingKg, String units) {
  final step = units == 'lb' ? 10.0 : 5.0;
  final stepCount = toDisplay(workingKg * .6, units) / step;
  return fromDisplay(stepCount.roundToDouble() * step, units);
}

/// Plates per side in the display unit, e.g. [25, 5, 1.25] or [45, 10]. Null when
/// the bar and plates can't make the weight.
List<double>? platesPerSide(double totalKg, double barKg, String units) {
  final total = toDisplay(totalKg, units);
  final bar = toDisplay(barKg, units);
  if (total + _tolerance < bar) return null;

  var remaining = (total - bar) / 2;
  final plates = <double>[];
  for (final plate in units == 'lb' ? lbPlates : kgPlates) {
    while (remaining + _tolerance >= plate) {
      plates.add(plate);
      remaining -= plate;
    }
  }
  return remaining < _tolerance ? plates : null;
}
