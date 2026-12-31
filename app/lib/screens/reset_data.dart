import 'package:material_ui/material_ui.dart';

import '../ui/app_scope.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'backup_and_restore.dart' show replacesUnreadableText;

const _confirmWord = 'RESET';

/// Deletes plans, workouts and custom exercises, once the user has typed [_confirmWord].
Future<void> resetAllData(BuildContext context) async {
  final hasTypedWord = ValueNotifier(false);
  final confirmed = await showGpDialog<bool>(
    context,
    title: 'Reset all data?',
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(_warning(context), style: GpText.body.copyWith(color: context.gp.ink)),
        const SizedBox(height: space4),
        TextField(
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Type $_confirmWord to confirm'),
          onChanged: (text) => hasTypedWord.value = text.trim() == _confirmWord,
        ),
      ],
    ),
    actions: (dialogContext) => [
      GpButton('Cancel', kind: BtnKind.secondary, block: true, onPressed: () => Navigator.pop(dialogContext, false)),
      ValueListenableBuilder(
        valueListenable: hasTypedWord,
        // Disabled shows as the muted primary: GpButton's danger fill has no disabled look.
        builder: (_, canReset, _) => GpButton(
          'Reset',
          kind: canReset ? BtnKind.danger : BtnKind.primary,
          block: true,
          onPressed: canReset ? () => Navigator.pop(dialogContext, true) : null,
        ),
      ),
    ],
  );
  hasTypedWord.dispose();
  if (confirmed != true || !context.mounted) return;
  // No snackbar: the shell goes to Train, whose empty state shows it worked.
  AppScope.read(context).resetData();
}

String _warning(BuildContext context) {
  final appState = AppScope.read(context);
  return [
    'This deletes your routines, workout history and custom exercises on this phone. Theme and settings stay.',
    if (appState.active != null) ' Your workout in progress is discarded too.',
    if (appState.savesBlocked) replacesUnreadableText,
  ].join();
}
