import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Capital title at the top of a tab. Scales down instead of breaking in the middle of a word at large text.
class ScreenTitle extends StatelessWidget {
  final String text;

  const ScreenTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: Text(text, style: GpText.titleLg.copyWith(color: context.gp.ink)),
  );
}

/// Section label: uppercase condensed, muted.
class Overline extends StatelessWidget {
  final String text;
  final Color? color;

  const Overline(this.text, {super.key, this.color});

  @override
  Widget build(BuildContext context) =>
      Text(text.toUpperCase(), style: GpText.overline.copyWith(color: color ?? context.gp.inkMuted));
}

/// Small squared label: "NEXT", "LIVE", "PR".
class GpBadge extends StatelessWidget {
  final String text;
  final bool pr;
  final IconData? icon;

  /// On a surface2 list, where the normal fill would not show.
  final bool inset;

  const GpBadge(this.text, {super.key, this.pr = false, this.icon, this.inset = false});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    final foreground = pr ? colors.onPr : colors.ink;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: _fill(colors), borderRadius: BorderRadius.circular(radiusSm)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 14, color: foreground), const SizedBox(width: 2)],
          Flexible(
            child: Text(text.toUpperCase(), style: GpText.overline.copyWith(color: foreground, fontSize: 13)),
          ),
        ],
      ),
    );
  }

  Color _fill(Gp colors) {
    if (pr) return colors.pr;
    return inset ? colors.surface : colors.surface2;
  }
}

/// Passive hint line ("3 × 12 @ 80 kg → 82.5 kg"), accent-soft for the target.
/// [iconLabel] says what the icon means when no word on the line does.
class HintLine extends StatelessWidget {
  final IconData icon;
  final Widget text;
  final bool target;
  final String? iconLabel;

  const HintLine({super.key, required this.icon, required this.text, this.target = false, this.iconLabel});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    return Container(
      width: double.infinity,
      padding: target
          ? const EdgeInsets.symmetric(horizontal: space3, vertical: space2)
          : const EdgeInsets.symmetric(vertical: space1),
      decoration: target
          ? BoxDecoration(color: colors.accentSoft, borderRadius: BorderRadius.circular(radiusSm))
          : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Icon(icon, size: 18, color: colors.ink, semanticLabel: iconLabel),
          ),
          const SizedBox(width: space2),
          Expanded(
            child: DefaultTextStyle.merge(
              style: GpText.body.copyWith(color: colors.ink),
              child: text,
            ),
          ),
        ],
      ),
    );
  }
}
