import 'package:material_ui/material_ui.dart';

import 'theme.dart';
import 'widgets.dart';

/// Applies a typed name. Returns an error line to show, or null when the name was applied.
typedef SaveName = String? Function(String name);

/// Text-field dialog for naming something. It stays open while [save] returns an error.
Future<void> showNameDialog(
  BuildContext context, {
  required String title,
  required String initial,
  required SaveName save,
}) => showDialog<void>(
  context: context,
  barrierColor: context.gp.scrim,
  builder: (_) => _NameDialog(title: title, initial: initial, save: save),
);

class _NameDialog extends StatefulWidget {
  final String title;
  final String initial;
  final SaveName save;
  const _NameDialog({required this.title, required this.initial, required this.save});

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _nameField = TextEditingController(text: widget.initial);
  String? _error;

  bool get _isBlank => _nameField.text.trim().isEmpty;

  @override
  void dispose() {
    _nameField.dispose();
    super.dispose();
  }

  void _submit() {
    if (_isBlank) return; // keyboard Enter bypasses the disabled Save

    final error = widget.save(_nameField.text);
    if (error == null) {
      Navigator.pop(context);
    } else {
      setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    return Dialog(
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusLg)),
      child: Padding(
        padding: const EdgeInsets.all(space6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title, style: GpText.title.copyWith(color: colors.ink)),
            const SizedBox(height: space4),
            TextField(
              controller: _nameField,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              style: GpText.body.copyWith(color: colors.ink),
              onChanged: (_) => setState(() => _error = null),
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(errorText: _error, errorMaxLines: 3),
            ),
            const SizedBox(height: space6),
            Row(
              children: [
                Expanded(
                  child: GpButton(
                    'Cancel',
                    kind: BtnKind.secondary,
                    block: true,
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
                const SizedBox(width: space2),
                Expanded(child: GpButton('Save', block: true, onPressed: _isBlank ? null : _submit)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
