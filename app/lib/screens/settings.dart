import 'package:material_ui/material_ui.dart';

import '../data/day.dart';
import '../data/store.dart';
import '../logic/day_labels.dart';
import '../logic/number_format.dart';
import '../platform/notifications.dart';
import '../ui/app_scope.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'backup_and_restore.dart';
import 'reminder_settings.dart';
import 'reset_data.dart';
import 'settings_rows.dart';
import 'workout_alerts.dart';

/// Pushes Settings (gear in the top bar of all three tabs).
Future<void> openSettings(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(space2, space2, space4, 0),
            child: Row(
              children: [
                GpIconButton(Icons.arrow_back, label: 'Back', onPressed: () => Navigator.pop(context)),
                const SizedBox(width: space2),
                Expanded(child: ScreenTitle('SETTINGS')),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(space4, space2, space4, space6),
              children: [
                const _DisplaySettings(),
                const _SectionHeading('Reminders'),
                const NotificationsOffHint(),
                const ReminderSettings(),
                const _SectionHeading('Default rest'),
                const _DefaultRestSettings(),
                const _SectionHeading('During a workout'),
                const _WorkoutSettings(),
                const _SectionHeading('Your data'),
                // The flows below get this screen's context: a row can be scrolled away and unmounted
                // while a dialog's keyboard is open, which would stop the flow half way.
                RowGroup(
                  rows: [
                    SettingsRow(
                      label: 'Back up to file',
                      sub: _lastBackupText(AppScope.of(context)),
                      trailing: Icon(Icons.download, color: context.gp.ink),
                      onTap: () => backUpToFile(context),
                    ),
                    SettingsRow(
                      label: 'Restore from file',
                      trailing: Icon(Icons.upload, color: context.gp.ink),
                      onTap: () => restoreFromFile(context),
                    ),
                    SettingsRow(label: 'Reset all data', color: context.gp.danger, onTap: () => resetAllData(context)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

String _lastBackupText(AppState appState) {
  final lastBackupOn = appState.lastBackupOn;
  if (lastBackupOn == null) return 'Last backup: never';

  final day = parseDay(lastBackupOn);
  return 'Last backup: ${day == appState.today ? 'today' : shortDay(day, appState.today)}';
}

class _SectionHeading extends StatelessWidget {
  final String text;

  const _SectionHeading(this.text);

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.fromLTRB(0, space6, 0, space2), child: Overline(text));
}

class _DisplaySettings extends StatelessWidget {
  const _DisplaySettings();

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    return RowGroup(
      rows: [
        SettingsRow(
          label: 'Units',
          trailing: SettingsChoice(
            options: const {'kg': 'kg', 'lb': 'lb'},
            value: appState.units,
            onChanged: appState.setUnits,
          ),
        ),
        SettingsRow(
          label: 'Theme',
          trailing: SettingsChoice(
            options: const {'system': 'System', 'light': 'Light', 'dark': 'Dark'},
            value: appState.theme,
            onChanged: appState.setTheme,
          ),
        ),
      ],
    );
  }
}

class _DefaultRestSettings extends StatelessWidget {
  const _DefaultRestSettings();

  @override
  Widget build(BuildContext context) => const RowGroup(
    rows: [
      _DefaultRestRow(category: 'big', label: 'Big lifts'),
      _DefaultRestRow(category: 'small', label: 'Small lifts'),
      _DefaultRestRow(category: 'bodyweight', label: 'Bodyweight and holds'),
    ],
  );
}

/// One Default rest line; tapping it opens a stepper in place.
/// [category] is a key of restBaseline.
class _DefaultRestRow extends StatefulWidget {
  final String category, label;

  const _DefaultRestRow({required this.category, required this.label});

  @override
  State<_DefaultRestRow> createState() => _DefaultRestRowState();
}

class _DefaultRestRowState extends State<_DefaultRestRow> {
  bool _isOpen = false;

  void _toggle() => setState(() => _isOpen = !_isOpen);

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final colors = context.gp;
    final restSec = appState.restDefault(widget.category);
    final restText = formatSeconds(restSec);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          label: '${widget.label}, rest $restText. ${_isOpen ? 'Close' : 'Change'}',
          excludeSemantics: true,
          onTap: _toggle,
          child: SettingsRow(
            label: widget.label,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(restText, style: GpText.numMd.copyWith(color: colors.ink)),
                Icon(_isOpen ? Icons.expand_less : Icons.expand_more, color: colors.inkMuted),
              ],
            ),
            onTap: _toggle,
          ),
        ),
        if (_isOpen)
          Padding(
            padding: const EdgeInsets.fromLTRB(space4, 0, space4, space3),
            child: RestStepper(
              restSec: restSec,
              semantic: '${widget.label} rest',
              onChanged: (newRestSec) => appState.setDefaultRest(widget.category, newRestSec),
            ),
          ),
      ],
    );
  }
}

class _WorkoutSettings extends StatelessWidget {
  const _WorkoutSettings();

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    // An iPhone notification vibrates only along with a sound.
    final canOnlyVibrate = Theme.of(context).platform != TargetPlatform.iOS;
    final restAlert = appState.restAlert == 'vibrate' && !canOnlyVibrate ? 'both' : appState.restAlert;

    Future<void> setRestAlert(String restAlert) async {
      appState.setWorkoutPrefs(alert: restAlert);
      final isAllowed = await reminderSync.requestPermission();
      if (!context.mounted) return;
      if (!isAllowed) return showGpSnack(context, notificationsOff);

      final isOnTime = await reminderSync.canAlertOnTime();
      if (!isOnTime && context.mounted) await askForOnTimeAlerts(context);
    }

    return RowGroup(
      rows: [
        SettingsRow(
          label: 'Rest alert',
          trailing: SettingsChoice(
            options: {if (canOnlyVibrate) 'vibrate': 'Vibrate', 'sound': 'Sound', 'both': 'Both'},
            value: restAlert,
            onChanged: setRestAlert,
          ),
        ),
        SettingsSwitch(
          label: 'Keep screen on',
          value: appState.keepScreenOn,
          onChanged: (keepOn) => appState.setWorkoutPrefs(screenOn: keepOn),
        ),
      ],
    );
  }
}
