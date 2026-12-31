import 'package:material_ui/material_ui.dart';

const _defaultDuration = Duration(seconds: 5);

/// Snackbar with an optional action ("Undo", "Set days").
void showGpSnack(BuildContext context, String text, {String? action, VoidCallback? onAction, Duration? duration}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(text),
      duration: duration ?? _defaultDuration,
      // Action snackbars persist by default; ours (Undo, Set days) time out like the rest.
      persist: false,
      action: action == null ? null : SnackBarAction(label: action, onPressed: onAction ?? () {}),
    ),
  );
}
