import 'package:material_ui/material_ui.dart';

import 'buttons.dart';
import 'theme.dart';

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
  final colors = context.gp;
  return showDialog<T>(
    context: context,
    barrierColor: colors.scrim,
    builder: (dialogContext) => Dialog(
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusLg)),
      // Scrolls when large text or an open keyboard leaves too little room.
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(space6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: GpText.title.copyWith(color: colors.ink)),
            if (body != null) ...[const SizedBox(height: space3), body],
            const SizedBox(height: space6),
            Row(
              children: [
                for (final (i, button) in actions(dialogContext).indexed) ...[
                  if (i > 0) const SizedBox(width: space2),
                  Expanded(child: button),
                ],
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
