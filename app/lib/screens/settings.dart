import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../logic/reminders.dart';
import '../logic/schedule.dart';
import '../main.dart';
import '../platform/notifications.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

/// Pushes Settings (gear in the top bar of all three tabs).
Future<void> openSettings(BuildContext context) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));

String hhmm(int minutes) => '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

// shortcut: units show kg only and rest defaults are read-only (rest is set per exercise); add the lb switch and steppers with unit conversion.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final g = context.gp;
    Widget divider() => Divider(height: 1, thickness: 1, color: g.line);
    Widget section(String t) => Padding(padding: const EdgeInsets.fromLTRB(0, s6, 0, s2), child: Overline(t));
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(s2, s2, s4, 0),
              child: Row(
                children: [
                  GpIconButton(Icons.chevron_left, label: 'Back', onPressed: () => Navigator.pop(context)),
                  const SizedBox(width: s2),
                  Expanded(
                    child: Text('SETTINGS', style: GpText.titleLg.copyWith(color: g.ink)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(s4, s2, s4, s6),
                children: [
                  _Group(
                    children: [
                      _Row(
                        label: 'Units',
                        trailing: Text('kg', style: GpText.label.copyWith(color: g.ink)),
                      ),
                      divider(),
                      _Row(
                        label: 'Theme',
                        trailing: _Choice(
                          options: const [('system', 'System'), ('light', 'Light'), ('dark', 'Dark')],
                          value: st.theme,
                          onChanged: AppScope.read(context).setTheme,
                        ),
                      ),
                    ],
                  ),
                  section('Reminders'),
                  _Group(
                    children: [
                      if (st.plans.isEmpty) _Row(label: 'Add a plan on Train to set a reminder.', muted: true),
                      for (final (i, p) in st.plans.indexed) ...[if (i > 0) divider(), _ReminderRow(plan: p)],
                    ],
                  ),
                  section('Default rest · set per exercise'),
                  _Group(
                    children: [
                      for (final (i, (l, v)) in const [
                        ('Big lifts', '2:00'),
                        ('Small lifts', '1:30'),
                        ('Bodyweight and holds', '1:00'),
                      ].indexed) ...[
                        if (i > 0) divider(),
                        _Row(
                          label: l,
                          // Plain muted text: these are defaults, not controls.
                          trailing: Text(v, style: GpText.body.copyWith(color: g.inkMuted)),
                        ),
                      ],
                    ],
                  ),
                  section('During a workout'),
                  _Group(
                    children: [
                      _Row(
                        label: 'Rest alert',
                        trailing: _Choice(
                          options: const [('vibrate', 'Vibrate'), ('sound', 'Sound'), ('both', 'Both')],
                          value: st.restAlert,
                          onChanged: (v) => st.setWorkoutPrefs(alert: v),
                        ),
                      ),
                      divider(),
                      SwitchListTile(
                        value: st.keepScreenOn,
                        onChanged: (v) => st.setWorkoutPrefs(screenOn: v),
                        contentPadding: const EdgeInsets.symmetric(horizontal: s4),
                        title: Text('Keep screen on', style: GpText.bodyStrong.copyWith(color: g.ink)),
                        subtitle: Text('During workouts only', style: GpText.caption.copyWith(color: g.inkMuted)),
                        activeTrackColor: g.ink,
                        activeThumbColor: g.bg,
                        inactiveTrackColor: Colors.transparent,
                        inactiveThumbColor: g.lineStrong,
                        trackOutlineColor: WidgetStatePropertyAll(g.lineStrong),
                      ),
                    ],
                  ),
                  const SizedBox(height: s6),
                  Text(
                    'No account needed. Your phone’s backup includes Gym Pal.',
                    textAlign: TextAlign.center,
                    style: GpText.caption.copyWith(color: g.inkMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  final List<Widget> children;
  const _Group({required this.children});
  @override
  // A Material (not GpCard's Container) so row ink and the switch tiles paint on it.
  Widget build(BuildContext context) => Material(
    color: context.gp.surface,
    borderRadius: BorderRadius.circular(rLg),
    clipBehavior: Clip.antiAlias,
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
  );
}

/// Label left, optional control right; wraps at large text.
class _Row extends StatelessWidget {
  final String label;
  final String? sub;
  final Widget? trailing;
  final bool muted;
  final VoidCallback? onTap;
  const _Row({required this.label, this.sub, this.trailing, this.muted = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    final g = context.gp;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: tapGym),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: s4, vertical: s2),
        // Align centres short rows; Wrap drops the control below its label at large text.
        // SizedBox keeps the Wrap full width so spaceBetween still pushes the control right.
        child: Align(
          child: SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: s3,
              runSpacing: s2,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(label, style: GpText.bodyStrong.copyWith(color: muted ? g.inkMuted : g.ink)),
                    if (sub != null) Text(sub!, style: GpText.caption.copyWith(color: g.inkMuted)),
                  ],
                ),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
    return onTap == null ? row : InkWell(onTap: onTap, child: row);
  }
}

/// Segmented choice (System | Light | Dark, Vibrate | Sound | Both), ink fill when selected.
class _Choice extends StatelessWidget {
  final List<(String, String)> options;
  final String value;
  final ValueChanged<String> onChanged;
  const _Choice({required this.options, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final g = context.gp;
    return Container(
      padding: const EdgeInsets.all(s1),
      decoration: BoxDecoration(color: g.surface2, borderRadius: BorderRadius.circular(rMd)),
      child: Wrap(
        children: [
          for (final (v, l) in options)
            Semantics(
              button: true,
              selected: v == value,
              child: InkWell(
                onTap: () => onChanged(v),
                borderRadius: BorderRadius.circular(rSm),
                child: Container(
                  constraints: const BoxConstraints(minHeight: tapMin, minWidth: tapMin),
                  padding: const EdgeInsets.symmetric(horizontal: s3),
                  decoration: BoxDecoration(color: v == value ? g.ink : null, borderRadius: BorderRadius.circular(rSm)),
                  // widthFactor keeps each segment its own width (a plain alignment would fill the row).
                  child: Align(
                    widthFactor: 1,
                    child: Text(l, style: GpText.label.copyWith(color: v == value ? g.bg : g.ink)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One plan: the whole row is the switch; the time row shows while it is on.
class _ReminderRow extends StatelessWidget {
  final Plan plan;
  const _ReminderRow({required this.plan});

  Future<void> _toggle(BuildContext context, bool on) async {
    final st = AppScope.read(context);
    if (on && !await reminderSync.requestPermission()) {
      if (context.mounted) {
        showGpSnack(context, 'Notifications are off for Gym Pal. Turn them on in system settings to get reminders.');
      }
      return;
    }
    st.setReminder(plan, on: on);
  }

  Future<void> _pickTime(BuildContext context) async {
    final m = plan.reminderMinutes;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
    );
    if (t != null && context.mounted) AppScope.read(context).setReminder(plan, minutes: t.hour * 60 + t.minute);
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final g = context.gp;
    if (!canRemind(plan)) {
      return _Row(label: plan.name, sub: 'In-order plans have no set day, so there’s nothing to remind', muted: true);
    }
    final time = hhmm(plan.reminderMinutes);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          value: plan.reminderOn,
          onChanged: (v) => _toggle(context, v),
          contentPadding: const EdgeInsets.symmetric(horizontal: s4),
          title: Text(plan.name, style: GpText.bodyStrong.copyWith(color: g.ink)),
          // While on, the Remind at row below is the one place the time shows.
          subtitle: Text(
            plan.reminderOn ? ruleLabel(plan, weekFirstDay: st.weekFirstDay) : '${ruleLabel(plan, weekFirstDay: st.weekFirstDay)} · $time',
            style: GpText.caption.copyWith(color: g.inkMuted),
          ),
          activeTrackColor: g.ink,
          activeThumbColor: g.bg,
          inactiveTrackColor: Colors.transparent,
          inactiveThumbColor: g.lineStrong,
          trackOutlineColor: WidgetStatePropertyAll(g.lineStrong),
        ),
        if (plan.reminderOn)
          Semantics(
            button: true,
            label: 'Reminder time for ${plan.name}, $time. Change',
            excludeSemantics: true,
            child: _Row(
              label: 'Remind at',
              trailing: Text(time, style: GpText.numMd.copyWith(color: g.ink)),
              onTap: () => _pickTime(context),
            ),
          ),
      ],
    );
  }
}
