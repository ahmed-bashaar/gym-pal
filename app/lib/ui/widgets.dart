import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import 'theme.dart';

enum BtnKind { primary, secondary, ghost, danger, dangerGhost }

/// The one button. [xl] is the pinned 64dp primary (uppercase label).
/// [semantic] is what a screen reader says when the label alone is too short ("Start").
class GpButton extends StatefulWidget {
  final String label;
  final String? semantic;
  final VoidCallback? onPressed;
  final BtnKind kind;
  final bool xl;
  final bool block;
  final IconData? icon;
  final Widget? trailing;

  const GpButton(
    this.label, {
    super.key,
    this.onPressed,
    this.kind = BtnKind.primary,
    this.xl = false,
    this.block = false,
    this.icon,
    this.trailing,
    this.semantic,
  });

  @override
  State<GpButton> createState() => _GpButtonState();
}

/// When the last sheet closed and the route it was over (set by [showGpSheet]).
/// For 1 s after, primary buttons that were under the sheet, or that appear on
/// that route as it closes, ignore taps, so a double tap on the sheet's Done never
/// lands on LOG SET or on a Start that just replaced a card.
DateTime? _sheetClosedAt;
Route<Object?>? _sheetParent;

class _GpButtonState extends State<GpButton> {
  DateTime? _last;
  final _shownAt = DateTime.now();

  void _tap() {
    // A second tap within 1 s is ignored (sweaty double taps).
    final now = DateTime.now();
    if (_last != null && now.difference(_last!) < const Duration(seconds: 1)) return;
    final closed = _sheetClosedAt;
    if ((widget.xl || widget.kind == BtnKind.primary) &&
        closed != null &&
        (_shownAt.isBefore(closed) || ModalRoute.of(context) == _sheetParent) &&
        now.difference(closed) < const Duration(seconds: 1)) {
      return;
    }
    _last = now;
    HapticFeedback.selectionClick();
    widget.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final g = context.gp;
    final enabled = widget.onPressed != null;
    final (Color bg, Color fg, Color? border) = switch (widget.kind) {
      _ when !enabled && widget.kind == BtnKind.primary => (g.surface2, g.inkMuted, null),
      BtnKind.primary => (g.accent, g.onAccent, null),
      BtnKind.secondary => (Colors.transparent, enabled ? g.ink : g.inkMuted, enabled ? g.ink : g.line),
      BtnKind.ghost => (Colors.transparent, enabled ? g.accentInk : g.inkMuted, null),
      BtnKind.danger => (g.dangerFill, g.onDanger, null),
      BtnKind.dangerGhost => (Colors.transparent, enabled ? g.danger : g.inkMuted, null),
    };
    final h = widget.xl ? tapXl : tapGym;
    final text = widget.xl ? widget.label.toUpperCase() : widget.label;
    final style = widget.xl ? GpText.title.copyWith(color: fg, letterSpacing: 1) : GpText.label.copyWith(color: fg);
    final ghost = widget.kind == BtnKind.ghost || widget.kind == BtnKind.dangerGhost;
    final child = Row(
      mainAxisSize: widget.block || widget.xl ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: ghost && !widget.block ? MainAxisAlignment.start : MainAxisAlignment.center,
      children: [
        if (widget.icon != null) ...[Icon(widget.icon, color: fg, size: 22), const SizedBox(width: space2)],
        Flexible(
          child: Text(text, semanticsLabel: widget.semantic, style: style, textAlign: TextAlign.center),
        ),
        if (widget.trailing != null) ...[const SizedBox(width: space2), widget.trailing!],
      ],
    );
    return Semantics(
      button: true,
      enabled: enabled,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: h, minWidth: tapMin),
        child: Material(
          color: bg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMd),
            side: border == null ? BorderSide.none : BorderSide(color: border, width: 2),
          ),
          child: InkWell(
            onTap: enabled ? _tap : null,
            borderRadius: BorderRadius.circular(radiusMd),
            highlightColor: g.ink.withValues(alpha: .08),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: ghost ? space2 : space4, vertical: space2),
              child: Center(widthFactor: widget.block || widget.xl ? null : 1, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// Round 48dp icon button with a required semantic label.
/// [flush] puts the icon at the start edge, in line with the text above it.
class GpIconButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool flush;
  const GpIconButton(this.icon, {super.key, required this.label, this.onPressed, this.flush = false});

  @override
  Widget build(BuildContext context) => IconButton(
    icon: Icon(icon),
    tooltip: label,
    onPressed: onPressed,
    padding: flush ? EdgeInsets.zero : null,
    alignment: flush ? Alignment.centerLeft : null,
    constraints: const BoxConstraints(minWidth: tapMin, minHeight: tapMin),
    color: context.gp.ink,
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

/// Card: surface fill, radius-lg, 16 padding. [outline] = Coming up (no fill).
class GpCard extends StatelessWidget {
  final Widget child;
  final bool outline;
  final EdgeInsets padding;
  const GpCard({super.key, required this.child, this.outline = false, this.padding = const EdgeInsets.all(space4)});

  @override
  Widget build(BuildContext context) {
    final g = context.gp;
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: outline ? Colors.transparent : g.surface,
        borderRadius: BorderRadius.circular(radiusLg),
        border: outline ? Border.all(color: g.lineStrong, width: 1.5) : null,
      ),
      child: child,
    );
  }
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
    final g = context.gp;
    final fg = pr ? g.onPr : g.ink;
    final fill = pr
        ? g.pr
        : inset
        ? g.surface
        : g.surface2;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(radiusSm)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 14, color: fg), const SizedBox(width: 2)],
          Flexible(
            child: Text(text.toUpperCase(), style: GpText.overline.copyWith(color: fg, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}

/// − value + stepper, 64dp. Tapping the value calls [onTapValue] (keypad).
class GpStepper extends StatelessWidget {
  final String value;
  final String unit;
  final VoidCallback? onMinus, onPlus, onTapValue;
  final String semantic;
  const GpStepper({
    super.key,
    required this.value,
    required this.unit,
    this.onMinus,
    this.onPlus,
    this.onTapValue,
    required this.semantic,
  });

  @override
  Widget build(BuildContext context) {
    final g = context.gp;
    Widget side(IconData i, String l, VoidCallback? f) => SizedBox(
      width: tapXl,
      height: tapXl,
      child: IconButton(icon: Icon(i, size: 28), tooltip: l, onPressed: f, color: g.ink),
    );
    return Container(
      constraints: const BoxConstraints(minHeight: tapXl),
      decoration: BoxDecoration(color: g.surface2, borderRadius: BorderRadius.circular(radiusMd)),
      child: Row(
        children: [
          side(Icons.remove, 'Less $semantic', onMinus),
          Expanded(
            child: Semantics(
              label: '$semantic $value $unit',
              button: onTapValue != null,
              child: InkWell(
                onTap: onTapValue,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: space2),
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.end,
                    children: [
                      // Scales down instead of breaking "102.5" across lines at 200% text.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(value, maxLines: 1, softWrap: false, style: GpText.numLg.copyWith(color: g.ink)),
                      ),
                      const SizedBox(width: space1),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(unit, style: GpText.body.copyWith(color: g.inkMuted)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          side(Icons.add, 'More $semantic', onPlus),
        ],
      ),
    );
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
    final g = context.gp;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: target ? space3 : 0, vertical: target ? space2 : space1),
      decoration: target ? BoxDecoration(color: g.accentSoft, borderRadius: BorderRadius.circular(radiusSm)) : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Icon(icon, size: 18, color: g.ink, semanticLabel: iconLabel),
          ),
          const SizedBox(width: space2),
          Expanded(
            child: DefaultTextStyle.merge(
              style: GpText.body.copyWith(color: g.ink),
              child: text,
            ),
          ),
        ],
      ),
    );
  }
}

/// Kit icon for a plan line.
IconData kitIcon(Kit k) => switch (k) {
  Kit.gym => Icons.fitness_center,
  Kit.dumbbells => Icons.sports_gymnastics,
  Kit.none => Icons.self_improvement,
};

/// Centred confirm dialog: Cancel left, action right. Returns true on action.
Future<bool> showGpConfirm(
  BuildContext context, {
  required String title,
  String? text,
  required String action,
  bool danger = false,
  String cancel = 'Cancel',
}) async {
  final g = context.gp;
  final r = await showDialog<bool>(
    context: context,
    barrierColor: g.scrim,
    builder: (c) => Dialog(
      backgroundColor: g.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusLg)),
      child: Padding(
        padding: const EdgeInsets.all(space6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: GpText.title.copyWith(color: g.ink)),
            if (text != null) ...[
              const SizedBox(height: space3),
              Text(text, style: GpText.body.copyWith(color: g.ink)),
            ],
            const SizedBox(height: space6),
            Row(
              children: [
                Expanded(
                  child: GpButton(
                    cancel,
                    kind: BtnKind.secondary,
                    block: true,
                    onPressed: () => Navigator.pop(c, false),
                  ),
                ),
                const SizedBox(width: space2),
                Expanded(
                  child: GpButton(
                    action,
                    kind: danger ? BtnKind.danger : BtnKind.primary,
                    block: true,
                    onPressed: () => Navigator.pop(c, true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  return r ?? false;
}

/// Snackbar with an optional action ("Undo", "Set days").
void showGpSnack(BuildContext context, String text, {String? action, VoidCallback? onAction, Duration? duration}) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(
    SnackBar(
      content: Text(text),
      duration: duration ?? const Duration(seconds: 5),
      // Action snackbars persist by default; ours (Undo, Set days) time out like the rest.
      persist: false,
      action: action == null ? null : SnackBarAction(label: action, onPressed: onAction ?? () {}),
    ),
  );
}

/// Full-height sheet with a header row (title left, close right).
Future<T?> showGpSheet<T>(BuildContext context, {required WidgetBuilder builder, bool full = false}) {
  final parent = ModalRoute.of(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    barrierColor: context.gp.scrim,
    builder: (c) => full ? SizedBox(height: MediaQuery.sizeOf(c).height, child: builder(c)) : builder(c),
  ).whenComplete(() {
    _sheetClosedAt = DateTime.now();
    _sheetParent = parent;
  });
}

/// Short progress bars for a question flow: done and current filled with ink.
class GpSteps extends StatelessWidget {
  final int step, count;
  const GpSteps(this.step, this.count, {super.key});

  @override
  Widget build(BuildContext context) {
    final g = context.gp;
    return Semantics(
      label: 'Question ${step + 1} of $count',
      child: Row(
        children: [
          for (var i = 0; i < count; i++) ...[
            Flexible(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 40),
                height: 4,
                decoration: BoxDecoration(
                  color: i <= step ? g.ink : g.lineStrong,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(width: space2),
          ],
        ],
      ),
    );
  }
}

/// Big answer option (gp-option): outlined; selected fills with ink.
/// [check] makes it a checklist item (check box icon, announced as checked).
class GpOption extends StatelessWidget {
  final String title;
  final String? sub;
  final bool selected, check;
  final VoidCallback onTap;
  const GpOption(this.title, {super.key, this.sub, required this.selected, required this.onTap, this.check = false});

  @override
  Widget build(BuildContext context) {
    final g = context.gp;
    final fg = selected ? g.bg : g.ink;
    return Padding(
      padding: const EdgeInsets.only(bottom: space3),
      child: Semantics(
        button: !check,
        selected: check ? null : selected,
        checked: check ? selected : null,
        child: Material(
          color: selected ? g.ink : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMd),
            side: BorderSide(color: selected ? g.ink : g.lineStrong, width: 2),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(radiusMd),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: tapGym, minWidth: double.infinity),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: space4, vertical: space3),
                child: Row(
                  children: [
                    if (check) ...[
                      Icon(selected ? Icons.check_box : Icons.check_box_outline_blank, color: fg),
                      const SizedBox(width: space3),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: GpText.label.copyWith(color: fg)),
                          if (sub != null) ...[
                            const SizedBox(height: 2),
                            Text(sub!, style: GpText.caption.copyWith(color: fg)),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
