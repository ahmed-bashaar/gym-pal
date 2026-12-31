import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'tap_guard.dart';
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

  bool get _fillsWidth => block || xl;
  bool get _isGhost => kind == BtnKind.ghost || kind == BtnKind.dangerGhost;

  @override
  State<GpButton> createState() => _GpButtonState();
}

class _GpButtonState extends State<GpButton> {
  final _shownAt = DateTime.now();
  DateTime? _lastTapAt;

  void _handleTap() {
    final now = DateTime.now();
    if (_isRepeatTap(now)) return;

    final isGuardedAfterSheet = widget.xl || widget.kind == BtnKind.primary;
    if (isGuardedAfterSheet && isLeftoverSheetTap(context, now: now, shownAt: _shownAt)) return;

    _lastTapAt = now;
    HapticFeedback.selectionClick();
    widget.onPressed?.call();
  }

  bool _isRepeatTap(DateTime now) {
    final lastTapAt = _lastTapAt;
    return lastTapAt != null && now.difference(lastTapAt) < doubleTapWindow;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    final enabled = widget.onPressed != null;
    final buttonColors = _ButtonColors.of(widget.kind, colors, enabled: enabled);
    final border = buttonColors.border;
    return Semantics(
      button: true,
      enabled: enabled,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: widget.xl ? tapXl : tapGym, minWidth: tapMin),
        child: Material(
          color: buttonColors.background,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMd),
            side: border == null ? BorderSide.none : BorderSide(color: border, width: 2),
          ),
          child: InkWell(
            onTap: enabled ? _handleTap : null,
            borderRadius: BorderRadius.circular(radiusMd),
            highlightColor: colors.ink.withValues(alpha: .08),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: widget._isGhost ? space2 : space4, vertical: space2),
              child: Center(
                widthFactor: widget._fillsWidth ? null : 1,
                child: _ButtonContent(widget, color: buttonColors.foreground),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ButtonColors {
  final Color background;
  final Color foreground;
  final Color? border;

  const _ButtonColors(this.background, this.foreground, {this.border});

  factory _ButtonColors.of(BtnKind kind, Gp colors, {required bool enabled}) {
    switch (kind) {
      case BtnKind.primary:
        return enabled
            ? _ButtonColors(colors.accent, colors.onAccent)
            : _ButtonColors(colors.surface2, colors.inkMuted);
      case BtnKind.secondary:
        return enabled
            ? _ButtonColors(Colors.transparent, colors.ink, border: colors.ink)
            : _ButtonColors(Colors.transparent, colors.inkMuted, border: colors.line);
      case BtnKind.ghost:
        return _ButtonColors(Colors.transparent, enabled ? colors.accentInk : colors.inkMuted);
      case BtnKind.danger:
        return _ButtonColors(colors.dangerFill, colors.onDanger);
      case BtnKind.dangerGhost:
        return _ButtonColors(Colors.transparent, enabled ? colors.danger : colors.inkMuted);
    }
  }
}

/// Icon, label and trailing widget of [button], in one row.
class _ButtonContent extends StatelessWidget {
  final GpButton button;
  final Color color;

  const _ButtonContent(this.button, {required this.color});

  @override
  Widget build(BuildContext context) {
    final startsAtEdge = button._isGhost && !button.block;
    final labelStyle = button.xl
        ? GpText.title.copyWith(color: color, letterSpacing: 1)
        : GpText.label.copyWith(color: color);
    return Row(
      mainAxisSize: button._fillsWidth ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: startsAtEdge ? MainAxisAlignment.start : MainAxisAlignment.center,
      children: [
        if (button.icon != null) ...[Icon(button.icon, color: color, size: 22), const SizedBox(width: space2)],
        Flexible(
          child: Text(
            button.xl ? button.label.toUpperCase() : button.label,
            semanticsLabel: button.semantic,
            style: labelStyle,
            textAlign: TextAlign.center,
          ),
        ),
        if (button.trailing != null) ...[const SizedBox(width: space2), button.trailing!],
      ],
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
