import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Short progress bars for a question flow: done and current filled with ink.
class GpSteps extends StatelessWidget {
  final int step, count;

  const GpSteps(this.step, this.count, {super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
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
                  color: i <= step ? colors.ink : colors.lineStrong,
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
    final colors = context.gp;
    final foreground = selected ? colors.bg : colors.ink;
    return Padding(
      padding: const EdgeInsets.only(bottom: space3),
      child: Semantics(
        button: !check,
        selected: check ? null : selected,
        checked: check ? selected : null,
        child: Material(
          color: selected ? colors.ink : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMd),
            side: BorderSide(color: selected ? colors.ink : colors.lineStrong, width: 2),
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
                      Icon(selected ? Icons.check_box : Icons.check_box_outline_blank, color: foreground),
                      const SizedBox(width: space3),
                    ],
                    Expanded(
                      child: _OptionText(title: title, sub: sub, color: foreground),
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

class _OptionText extends StatelessWidget {
  final String title;
  final String? sub;
  final Color color;

  const _OptionText({required this.title, required this.sub, required this.color});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: GpText.label.copyWith(color: color)),
      if (sub != null) ...[const SizedBox(height: 2), Text(sub!, style: GpText.caption.copyWith(color: color))],
    ],
  );
}
