import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Card: surface fill, radius-lg, 16 padding. [outline] = Coming up (no fill).
class GpCard extends StatelessWidget {
  final Widget child;
  final bool outline;
  final EdgeInsets padding;

  const GpCard({super.key, required this.child, this.outline = false, this.padding = const EdgeInsets.all(space4)});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: outline ? Colors.transparent : colors.surface,
        borderRadius: BorderRadius.circular(radiusLg),
        border: outline ? Border.all(color: colors.lineStrong, width: 1.5) : null,
      ),
      child: child,
    );
  }
}

/// Tappable [rows] on one card, with a line between them.
/// A Material (not [GpCard]'s Container) so row ink and switch tiles paint on it.
class RowGroup extends StatelessWidget {
  final List<Widget> rows;

  const RowGroup({super.key, required this.rows});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(radiusLg),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, row) in rows.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: colors.line),
            row,
          ],
        ],
      ),
    );
  }
}
