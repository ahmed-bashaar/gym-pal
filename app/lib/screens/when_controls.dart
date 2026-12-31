import 'package:material_ui/material_ui.dart';

import '../data/day.dart';
import '../data/models.dart';
import '../ui/large_text.dart';
import '../ui/theme.dart';

const _whenLabels = {When.inOrder: 'In order', When.setDays: 'On set days', When.everyN: 'Every few days'};

/// [In order | On set days | Every few days]; selected = ink fill.
class WhenSegments extends StatelessWidget {
  final When selected;
  final ValueChanged<When> onChanged;
  const WhenSegments({super.key, required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final segments = [
      for (final when in When.values)
        _Segment(label: _whenLabels[when]!, isSelected: when == selected, onTap: () => onChanged(when)),
    ];
    return Container(
      padding: const EdgeInsets.all(space1),
      decoration: BoxDecoration(color: context.gp.surface2, borderRadius: BorderRadius.circular(radiusMd)),
      // At large text the three options stack, as in the 200% artboard.
      child: usesLargeText(context)
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: segments)
          : Row(children: [for (final segment in segments) Expanded(child: segment)]),
    );
  }
}

class _Segment extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  const _Segment({required this.label, required this.isSelected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    return Semantics(
      button: true,
      selected: isSelected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radiusSm),
        child: Container(
          constraints: const BoxConstraints(minHeight: tapMin),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: space1, vertical: space1),
          decoration: BoxDecoration(
            color: isSelected ? colors.ink : null,
            borderRadius: BorderRadius.circular(radiusSm),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: GpText.label.copyWith(color: isSelected ? colors.bg : colors.ink),
          ),
        ),
      ),
    );
  }
}

/// Seven weekday chips in locale order, check mark when selected.
/// Weekdays are day-mask indexes (Mon = 0): [firstDay] leads, [onToggle] gets the tapped one.
class DayChips extends StatelessWidget {
  final int dayMask;
  final int firstDay;
  final ValueChanged<int> onToggle;
  const DayChips({super.key, required this.dayMask, required this.firstDay, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final columns = usesLargeText(context) ? 3 : 4;
    final weekdays = [for (var i = 0; i < 7; i++) (firstDay + i) % 7];
    return LayoutBuilder(
      builder: (context, constraints) {
        final chipWidth = (constraints.maxWidth - space2 * (columns - 1)) / columns;
        return Wrap(
          spacing: space2,
          runSpacing: space2,
          children: [
            for (final weekday in weekdays)
              _DayChip(
                label: weekdayShort[weekday],
                isSelected: dayMask & (1 << weekday) != 0,
                width: chipWidth,
                onTap: () => onToggle(weekday),
              ),
          ],
        );
      },
    );
  }
}

class _DayChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final double width;
  final VoidCallback onTap;
  const _DayChip({required this.label, required this.isSelected, required this.width, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    return Semantics(
      button: true,
      toggled: isSelected,
      child: SizedBox(
        width: width,
        child: Material(
          color: isSelected ? colors.ink : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusSm),
            side: BorderSide(color: isSelected ? colors.ink : colors.lineStrong, width: 2),
          ),
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: tapGym),
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isSelected) ...[Icon(Icons.check, size: 18, color: colors.bg), const SizedBox(width: space1)],
                    Flexible(
                      child: Text(label, style: GpText.label.copyWith(color: isSelected ? colors.bg : colors.ink)),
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
