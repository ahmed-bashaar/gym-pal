import 'package:material_ui/material_ui.dart';

/// How long a second tap is taken for the tail of a double tap (sweaty fingers).
const doubleTapWindow = Duration(seconds: 1);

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
/// For [doubleTapWindow] after a sheet closes, primary buttons that were under it, or that appear on that route as it
/// closes, ignore taps, so a double tap on the sheet's Done never lands on LOG SET or on a Start that just replaced a
/// card. [shownAt] is when the button at [context] was first built.
bool isLeftoverSheetTap(BuildContext context, {required DateTime now, required DateTime shownAt}) {
  final closedAt = _sheetClosedAt;
  if (closedAt == null || now.difference(closedAt) >= doubleTapWindow) return false;

  final wasUnderSheet = shownAt.isBefore(closedAt);
  return wasUnderSheet || ModalRoute.of(context) == _sheetParent;
}
