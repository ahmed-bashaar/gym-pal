import 'package:material_ui/material_ui.dart';

/// How long a second tap is taken for the tail of a double tap (sweaty fingers).
const doubleTapWindow = Duration(seconds: 1);

/// The same once the first tap has opened or closed a screen: shorter, as the next tap there is likely meant.
const screenChangeTapWindow = Duration(milliseconds: 400);

/// Whether [now] is too soon after [firstTapAt] to be a tap of its own.
bool isDoubleTap({required DateTime? firstTapAt, required DateTime now, Duration window = doubleTapWindow}) {
  // A clock set back in between must not leave the button dead until it has caught up.
  if (firstTapAt == null || now.isBefore(firstTapAt)) return false;
  return now.difference(firstTapAt) < window;
}

/// When the last sheet closed and the route it was over (set by [noteSheetClosed]).
DateTime? _sheetClosedAt;
Route<Object?>? _sheetParent;

/// Starts the guard of [isLeftoverSheetTap] as a sheet over [parent] closes.
void noteSheetClosed({required Route<Object?>? parent}) {
  _sheetClosedAt = DateTime.now();
  _sheetParent = parent;
}

/// Whether a tap at [now] on a primary button is the second half of a double tap on a sheet that just closed.
///
/// For [screenChangeTapWindow] after a sheet closes, primary buttons that were under it, or that appear on that route as it
/// closes, ignore taps, so a double tap on the sheet's Done never lands on LOG SET or on a Start that just replaced a
/// card. [shownAt] is when the button at [context] was first built.
bool isLeftoverSheetTap(BuildContext context, {required DateTime now, required DateTime shownAt}) {
  final closedAt = _sheetClosedAt;
  if (closedAt == null || !isDoubleTap(firstTapAt: closedAt, now: now, window: screenChangeTapWindow)) return false;

  final wasUnderSheet = shownAt.isBefore(closedAt);
  return wasUnderSheet || ModalRoute.of(context) == _sheetParent;
}
