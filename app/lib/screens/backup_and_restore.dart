import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../data/state_json.dart';
import '../data/store.dart';
import '../logic/day_labels.dart';
import '../platform/backup.dart';
import '../ui/app_scope.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

const _noWeb = 'Not available in the browser preview';

/// Said before anything overwrites a saved file that could not be read (AppState.savesBlocked).
const replacesUnreadableText = ' Your saved data that can’t be read right now is replaced for good.';

Future<void> backUpToFile(BuildContext context) async {
  if (kIsWeb) return showGpSnack(context, _noWeb);
  final appState = AppScope.read(context);
  await appState.retryRead();
  if (!context.mounted) return;
  if (appState.savesBlocked) return showGpSnack(context, 'Can’t read your saved data, so no backup was made.');

  try {
    final fileName = await shareBackup(appState);
    if (fileName != null && context.mounted) showGpSnack(context, 'Backup saved · $fileName');
  } catch (error) {
    debugPrint('Backup failed: $error');
    if (context.mounted) showGpSnack(context, 'Couldn’t make the backup. Nothing on this phone has changed.');
  }
}

/// Lets the user pick a backup file, then runs [restoreFlow] on it.
Future<void> restoreFromFile(BuildContext context) async {
  if (kIsWeb) return showGpSnack(context, _noWeb);
  final (String, String)? picked;
  try {
    picked = await pickBackupFile();
  } catch (error) {
    debugPrint('Pick failed: $error');
    if (context.mounted) showGpSnack(context, 'Couldn’t open that file. Nothing on this phone has changed.');
    return;
  }
  if (picked == null || !context.mounted) return;
  final (fileName, contents) = picked;
  await restoreFlow(context, fileName, contents);
}

/// Validates [contents] first; the state is only touched after the confirm.
@visibleForTesting
Future<void> restoreFlow(BuildContext context, String fileName, String contents) async {
  final Backup backup;
  try {
    backup = AppState.parseBackup(contents);
  } on NewerVersionException {
    return _showNotice(
      context,
      title: 'Can’t restore this file yet',
      text:
          '$fileName was made by a newer Gym Pal. Update the app, then restore it. '
          'Nothing on this phone has changed.',
    );
  } catch (error) {
    debugPrint('Not a backup: $error');
    return _showNotice(
      context,
      title: 'That file isn’t a Gym Pal backup',
      text: 'Choose a file named like gympal-2026-12-18.json. Nothing on this phone has changed.',
    );
  }

  final confirmed = await _confirmRestore(context, fileName, backup);
  if (!confirmed || !context.mounted) return;
  AppScope.read(context).restore(backup);
  showGpSnack(context, 'Backup restored');
}

Future<void> _showNotice(BuildContext context, {required String title, required String text}) => showGpDialog<void>(
  context,
  title: title,
  body: Text(text, style: GpText.body.copyWith(color: context.gp.ink)),
  actions: (dialogContext) => [GpButton('OK', block: true, onPressed: () => Navigator.pop(dialogContext))],
);

Future<bool> _confirmRestore(BuildContext context, String fileName, Backup backup) async {
  final appState = AppScope.read(context);
  final ink = context.gp.ink;
  final summary = restoreSummary(
    fileName,
    backup,
    GpText.bodyStrong.copyWith(color: ink),
    today: appState.today,
    dropsActive: appState.active != null,
  );
  final confirmed = await showGpDialog<bool>(
    context,
    title: 'Restore this backup?',
    body: Text.rich(
      TextSpan(
        children: [
          ...summary,
          if (appState.savesBlocked) const TextSpan(text: replacesUnreadableText),
        ],
      ),
      style: GpText.body.copyWith(color: ink),
    ),
    actions: (dialogContext) => [
      GpButton('Cancel', kind: BtnKind.secondary, block: true, onPressed: () => Navigator.pop(dialogContext, false)),
      GpButton('Restore', kind: BtnKind.danger, block: true, onPressed: () => Navigator.pop(dialogContext, true)),
    ],
  );
  return confirmed ?? false;
}

/// "gympal.json has 214 finished workouts and 2 routines (Gym, Core at home), from 2 Dec. It replaces …"
/// [dropsActive]: a workout is in progress, which the restore discards.
@visibleForTesting
List<InlineSpan> restoreSummary(
  String fileName,
  Backup backup,
  TextStyle boldStyle, {
  required DateTime today,
  bool dropsActive = false,
}) {
  final plans = backup.data.plans;
  final planNames = plans.map((plan) => plan.name).join(', ');
  final plansText = plans.isEmpty ? 'no routines' : '${_count(plans.length, 'routine')} ($planNames)';
  final exportedAt = backup.exportedAt;
  final dateText = exportedAt == null ? '' : ', from ${shortDay(exportedAt, today)}';
  return [
    TextSpan(text: '$fileName has '),
    TextSpan(text: _count(backup.data.workouts.length, 'finished workout'), style: boldStyle),
    TextSpan(text: ' and $plansText$dateText. It replaces everything on this phone now.'),
    if (dropsActive) const TextSpan(text: ' Your workout in progress is discarded too.'),
  ];
}

/// "1 plan", "2 plans"
String _count(int count, String noun) => count == 1 ? '$count $noun' : '$count ${noun}s';
