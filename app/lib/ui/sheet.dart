import 'package:material_ui/material_ui.dart';

import 'buttons.dart';
import 'labels.dart';
import 'tap_guard.dart';
import 'theme.dart';

/// Bottom sheet; [full] makes it as tall as the screen.
Future<T?> showGpSheet<T>(BuildContext context, {required WidgetBuilder builder, bool full = false}) {
  final parent = ModalRoute.of(context);

  Widget buildFullHeight(BuildContext sheetContext) =>
      SizedBox(height: MediaQuery.sizeOf(sheetContext).height, child: builder(sheetContext));

  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    barrierColor: context.gp.scrim,
    builder: full ? buildFullHeight : builder,
  ).whenComplete(() => noteSheetClosed(parent: parent));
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
