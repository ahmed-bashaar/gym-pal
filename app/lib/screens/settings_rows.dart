import 'package:material_ui/material_ui.dart';

import '../ui/theme.dart';

/// Label left, optional control right; wraps at large text.
class SettingsRow extends StatelessWidget {
  final String label;
  final String? sub;
  final Widget? trailing;
  final bool muted;

  /// Label colour, instead of ink or (when [muted]) muted ink.
  final Color? color;
  final VoidCallback? onTap;

  const SettingsRow({
    super.key,
    required this.label,
    this.sub,
    this.trailing,
    this.muted = false,
    this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    final labelColor = color ?? (muted ? colors.inkMuted : colors.ink);
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: tapGym),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: space4, vertical: space2),
        // Align centres short rows; Wrap drops the control below its label at large text.
        // SizedBox keeps the Wrap full width so spaceBetween still pushes the control right.
        child: Align(
          child: SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: space3,
              runSpacing: space2,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(label, style: GpText.bodyStrong.copyWith(color: labelColor)),
                    if (sub != null) Text(sub!, style: GpText.caption.copyWith(color: colors.inkMuted)),
                  ],
                ),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
    return onTap == null ? row : InkWell(onTap: onTap, child: row);
  }
}

/// The whole row is the switch.
class SettingsSwitch extends StatelessWidget {
  final String label;
  final String? sub;
  final bool value;
  final ValueChanged<bool> onChanged;

  const SettingsSwitch({super.key, required this.label, this.sub, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    return SwitchListTile(
      value: value,
      onChanged: onChanged,
      contentPadding: const EdgeInsets.symmetric(horizontal: space4),
      title: Text(label, style: GpText.bodyStrong.copyWith(color: colors.ink)),
      subtitle: sub == null ? null : Text(sub!, style: GpText.caption.copyWith(color: colors.inkMuted)),
      activeTrackColor: colors.ink,
      activeThumbColor: colors.bg,
      inactiveTrackColor: Colors.transparent,
      inactiveThumbColor: colors.lineStrong,
      trackOutlineColor: WidgetStatePropertyAll(colors.lineStrong),
    );
  }
}

/// Segmented choice (System | Light | Dark, Vibrate | Sound | Both), ink fill when selected.
class SettingsChoice extends StatelessWidget {
  /// Stored value to the label shown for it, in display order.
  final Map<String, String> options;
  final String value;
  final ValueChanged<String> onChanged;

  const SettingsChoice({super.key, required this.options, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(space1),
    decoration: BoxDecoration(color: context.gp.surface2, borderRadius: BorderRadius.circular(radiusMd)),
    child: Wrap(
      children: [
        for (final MapEntry(key: option, value: label) in options.entries)
          _Segment(label: label, selected: option == value, onTap: () => onChanged(option)),
      ],
    ),
  );
}

class _Segment extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _Segment({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radiusSm),
        child: Container(
          constraints: const BoxConstraints(minHeight: tapMin, minWidth: tapMin),
          padding: const EdgeInsets.symmetric(horizontal: space3),
          decoration: BoxDecoration(color: selected ? colors.ink : null, borderRadius: BorderRadius.circular(radiusSm)),
          // widthFactor keeps each segment its own width (a plain alignment would fill the row).
          child: Align(
            widthFactor: 1,
            child: Text(label, style: GpText.label.copyWith(color: selected ? colors.bg : colors.ink)),
          ),
        ),
      ),
    );
  }
}
