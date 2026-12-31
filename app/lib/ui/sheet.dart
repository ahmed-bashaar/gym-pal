import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'buttons.dart';
import 'labels.dart';
import 'tap_guard.dart';
import 'theme.dart';

/// Bottom sheet; [full] makes it as tall as the screen. Its content stays clear of the system bars and the keyboard.
Future<T?> showGpSheet<T>(BuildContext context, {required WidgetBuilder builder, bool full = false}) {
  final parent = ModalRoute.of(context);

  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    barrierColor: context.gp.scrim,
    builder: (_) => _SafeSheetContent(full: full, builder: builder),
  ).whenComplete(() => noteSheetClosed(parent: parent));
}

class _SafeSheetContent extends StatelessWidget {
  final bool full;
  final WidgetBuilder builder;

  const _SafeSheetContent({required this.full, required this.builder});

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      top: false,
      // Builds below SafeArea, so the content sees that the insets are taken care of.
      child: full ? _FullHeight(child: Builder(builder: builder)) : Builder(builder: builder),
    ),
  );
}

/// As tall as the sheet can be. Where that is too little for a title, a list and a button (a phone held sideways with
/// the keyboard open), the whole content scrolls.
class _FullHeight extends StatelessWidget {
  static const _leastHeight = 280.0;

  final Widget child;

  const _FullHeight({required this.child});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, constraints) => SingleChildScrollView(
      physics: const ClampingScrollPhysics(),
      child: SizedBox(height: math.max(constraints.maxHeight, _leastHeight), child: child),
    ),
  );
}

/// First row of a sheet: its [title], [overline] above it, and the close button, which returns nothing.
class SheetTitleRow extends StatelessWidget {
  final String title;
  final String? overline;

  const SheetTitleRow(this.title, {super.key, this.overline});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (overline != null) Overline(overline!),
            Text(title, style: GpText.title.copyWith(color: context.gp.ink)),
          ],
        ),
      ),
      GpIconButton(Icons.close, label: 'Close', onPressed: () => Navigator.pop(context)),
    ],
  );
}
