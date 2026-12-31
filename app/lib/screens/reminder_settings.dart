import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../logic/reminders.dart';
import '../logic/schedule.dart';
import '../platform/notifications.dart';
import '../ui/app_scope.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'settings_rows.dart';

const notificationsOff = 'Notifications are off. Turn them on in system settings.';

/// Shows while a reminder is on but the phone blocks notifications.
class NotificationsOffHint extends StatelessWidget {
  const NotificationsOffHint({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: reminderSync.blocked,
    builder: (_, isBlocked, _) {
      if (!isBlocked) return const SizedBox.shrink();
      return const Padding(
        padding: EdgeInsets.only(bottom: space2),
        child: HintLine(icon: Icons.notifications_off_outlined, text: Text(notificationsOff)),
      );
    },
  );
}

/// One reminder per plan.
class ReminderSettings extends StatelessWidget {
  const ReminderSettings({super.key});

  @override
  Widget build(BuildContext context) {
    final plans = AppScope.of(context).plans;
    return RowGroup(
      rows: [
        if (plans.isEmpty) const SettingsRow(label: 'No routines yet', muted: true),
        for (final plan in plans) _PlanReminder(plan),
      ],
    );
  }
}

/// One plan: the whole row is the switch; the time row shows while it is on.
class _PlanReminder extends StatelessWidget {
  final Plan plan;

  const _PlanReminder(this.plan);

  Future<void> _toggle(BuildContext context, bool turnOn) async {
    final appState = AppScope.read(context);
    if (turnOn && !await reminderSync.requestPermission()) {
      if (context.mounted) showGpSnack(context, notificationsOff);
      return;
    }
    appState.setReminder(plan, on: turnOn);
  }

  Future<void> _pickTime(BuildContext context) async {
    final minutes = plan.reminderMinutes;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
    );
    if (picked == null || !context.mounted) return;
    AppScope.read(context).setReminder(plan, minutes: picked.hour * 60 + picked.minute);
  }

  @override
  Widget build(BuildContext context) {
    if (!canRemind(plan)) return SettingsRow(label: plan.name, sub: 'No set days', muted: true);

    final days = ruleLabel(plan, weekFirstDay: AppScope.of(context).weekFirstDay);
    final time = formatTimeOfDay(plan.reminderMinutes);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsSwitch(
          label: plan.name,
          // While on, the Remind at row below is the one place the time shows.
          sub: plan.reminderOn ? days : '$days · $time',
          value: plan.reminderOn,
          onChanged: (turnOn) => _toggle(context, turnOn),
        ),
        if (plan.reminderOn)
          Semantics(
            button: true,
            label: 'Reminder time for ${plan.name}, $time. Change',
            excludeSemantics: true,
            onTap: () => _pickTime(context),
            child: SettingsRow(
              label: 'Remind at',
              trailing: Text(time, style: GpText.numMd.copyWith(color: context.gp.ink)),
              onTap: () => _pickTime(context),
            ),
          ),
      ],
    );
  }
}

/// "18:05" from [minutes] after midnight.
String formatTimeOfDay(int minutes) {
  final hour = (minutes ~/ 60).toString().padLeft(2, '0');
  final minute = (minutes % 60).toString().padLeft(2, '0');
  return '$hour:$minute';
}
