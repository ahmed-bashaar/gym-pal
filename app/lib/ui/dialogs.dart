import 'package:material_ui/material_ui.dart';

import 'buttons.dart';
import 'theme.dart';

/// A screen narrower than this, at normal text size, breaks a word like "Discard" in one of two buttons side by side.
const _minWidthForTwoButtons = 310.0;

typedef DialogActionsBuilder = List<Widget> Function(BuildContext dialogContext);

/// Centred confirm dialog: Cancel left, action right. Returns true on action.
Future<bool> showGpConfirm(
  BuildContext context, {
  required String title,
  String? text,
  required String action,
  bool danger = false,
  String cancel = 'Cancel',
}) async {
  final confirmed = await showGpDialog<bool>(
    context,
    title: title,
    body: text == null ? null : Text(text, style: GpText.body.copyWith(color: context.gp.ink)),
    actions: (dialogContext) => [
      GpButton(cancel, kind: BtnKind.secondary, block: true, onPressed: () => Navigator.pop(dialogContext, false)),
      GpButton(
        action,
        kind: danger ? BtnKind.danger : BtnKind.primary,
        block: true,
        onPressed: () => Navigator.pop(dialogContext, true),
      ),
    ],
  );
  return confirmed ?? false;
}

/// Centred dialog: title, [body] and one or two buttons side by side.
Future<T?> showGpDialog<T>(
  BuildContext context, {
  required String title,
  Widget? body,
  required DialogActionsBuilder actions,
}) {
  return showDialog<T>(
    context: context,
    barrierColor: context.gp.scrim,
    builder: (dialogContext) => GpDialogFrame(title: title, body: body, actions: actions(dialogContext)),
  );
}

/// The dialog itself: scrolls when large text or an open keyboard leaves too little room.
class GpDialogFrame extends StatelessWidget {
  final String title;
  final Widget? body;
  final List<Widget> actions;

  const GpDialogFrame({super.key, required this.title, this.body, required this.actions});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    return Dialog(
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusLg)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(space6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: GpText.title.copyWith(color: colors.ink)),
            if (body != null) ...[const SizedBox(height: space3), body!],
            const SizedBox(height: space6),
            _DialogActions(actions),
          ],
        ),
      ),
    );
  }
}

/// Buttons side by side, or one above the other when that would split their words.
class _DialogActions extends StatelessWidget {
  final List<Widget> buttons;

  const _DialogActions(this.buttons);

  @override
  Widget build(BuildContext context) {
    final widthAtNormalText = MediaQuery.sizeOf(context).width / MediaQuery.textScalerOf(context).scale(1);
    if (widthAtNormalText < _minWidthForTwoButtons) return Column(spacing: space2, children: buttons);

    return Row(
      spacing: space2,
      children: [for (final button in buttons) Expanded(child: button)],
    );
  }
}
