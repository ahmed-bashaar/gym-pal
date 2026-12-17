import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../data/day.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../logic/reminders.dart';
import '../logic/targets.dart' show fmtSec;
import '../logic/schedule.dart';
import '../main.dart';
import '../platform/backup.dart';
import '../platform/notifications.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

/// Pushes Settings (gear in the top bar of all three tabs).
Future<void> openSettings(BuildContext context) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));

String hhmm(int minutes) => '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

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
                        trailing: _Choice(
                          options: const [('kg', 'kg'), ('lb', 'lb')],
                          value: st.units,
                          onChanged: AppScope.read(context).setUnits,
                        ),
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
                  ValueListenableBuilder(
                    valueListenable: reminderSync.blocked,
                    builder: (_, blocked, _) => !blocked
                        ? const SizedBox.shrink()
                        : const Padding(
                            padding: EdgeInsets.only(bottom: s2),
                            child: HintLine(
                              icon: Icons.notifications_off_outlined,
                              text: Text('Notifications are off for Gym Pal. Turn them on in system settings to get reminders.'),
                            ),
                          ),
                  ),
                  _Group(
                    children: [
                      if (st.plans.isEmpty) _Row(label: 'Add a plan on Train to set a reminder.', muted: true),
                      for (final (i, p) in st.plans.indexed) ...[if (i > 0) divider(), _ReminderRow(plan: p)],
                    ],
                  ),
                  section('Default rest'),
                  _Group(
                    children: [
                      for (final (i, (k, l)) in const [
                        ('big', 'Big lifts'),
                        ('small', 'Small lifts'),
                        ('bodyweight', 'Bodyweight and holds'),
                      ].indexed) ...[
                        if (i > 0) divider(),
                        _RestRow(category: k, label: l),
                      ],
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: s2),
                    child: Text('Rest you set on an exercise wins.', style: GpText.caption.copyWith(color: g.inkMuted)),
                  ),
                  section('During a workout'),
                  _Group(
                    children: [
                      _Row(
                        label: 'Rest alert',
                        trailing: _Choice(
                          options: const [('vibrate', 'Vibrate'), ('sound', 'Sound'), ('both', 'Both')],
                          value: st.restAlert,
                          onChanged: (v) async {
                            st.setWorkoutPrefs(alert: v);
                            if (!await reminderSync.canAlertOnTime()) reminderSync.requestOnTimeAlerts();
                          },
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
                  section('Your data'),
                  _Group(
                    children: [
                      _Row(
                        label: 'Back up to file',
                        sub: _lastBackup(st),
                        trailing: Icon(Icons.download, color: g.ink),
                        onTap: () => _backup(context),
                      ),
                      divider(),
                      _Row(
                        label: 'Restore from file',
                        trailing: Icon(Icons.upload, color: g.ink),
                        onTap: () => _restore(context),
                      ),
                      divider(),
                      _Row(label: 'Reset all data', color: g.danger, onTap: () => _reset(context)),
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
  final Color? color;
  final VoidCallback? onTap;
  const _Row({required this.label, this.sub, this.trailing, this.muted = false, this.color, this.onTap});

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
                    Text(label, style: GpText.bodyStrong.copyWith(color: color ?? (muted ? g.inkMuted : g.ink))),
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

/// One Default rest line; tapping it opens a ±15 s stepper in place.
class _RestRow extends StatefulWidget {
  final String category, label;
  const _RestRow({required this.category, required this.label});
  @override
  State<_RestRow> createState() => _RestRowState();
}

class _RestRowState extends State<_RestRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final g = context.gp;
    final v = st.restDefault(widget.category);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          label: '${widget.label}, rest ${fmtSec(v)}. ${_open ? 'Close' : 'Change'}',
          excludeSemantics: true,
          child: _Row(
            label: widget.label,
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(fmtSec(v), style: GpText.numMd.copyWith(color: g.ink)),
              Icon(_open ? Icons.expand_less : Icons.expand_more, color: g.inkMuted),
            ]),
            onTap: () => setState(() => _open = !_open),
          ),
        ),
        if (_open)
          Padding(
            padding: const EdgeInsets.fromLTRB(s4, 0, s4, s3),
            child: GpStepper(
              value: fmtSec(v),
              unit: 'rest',
              semantic: '${widget.label} rest',
              onMinus: v > 15 ? () => st.setDefaultRest(widget.category, v - 15) : null,
              onPlus: v < 600 ? () => st.setDefaultRest(widget.category, v + 15) : null,
            ),
          ),
      ],
    );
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

// ---------- your data ----------

const _noWeb = 'Not available in the browser preview';

String _shortDay(DateTime d) => '${d.day} ${monthShort[d.month - 1]}';

String _lastBackup(AppState st) {
  final d = st.lastBackupOn;
  if (d == null) return 'Last backup: never';
  final day = parseDay(d);
  return 'Last backup: ${day == st.today ? 'today' : _shortDay(day)}';
}

Future<void> _backup(BuildContext context) async {
  if (kIsWeb) return showGpSnack(context, _noWeb);
  try {
    final name = await shareBackup(AppScope.read(context));
    if (name != null && context.mounted) showGpSnack(context, 'Backup saved · $name');
  } catch (e) {
    debugPrint('Backup failed: $e');
    if (context.mounted) showGpSnack(context, 'Couldn’t make the backup. Nothing on this phone has changed.');
  }
}

/// "the restore summary": "has 214 workouts and 2 plans (Gym, Core at home), from 2 Dec."
@visibleForTesting
List<InlineSpan> restoreSummary(String name, Backup b, TextStyle bold, {bool dropsActive = false}) {
  final d = b.data;
  String n(int k, String one) => '$k $one${k == 1 ? '' : 's'}';
  final plans = d.plans.isEmpty ? 'no plans' : '${n(d.plans.length, 'plan')} (${d.plans.map((p) => p.name).join(', ')})';
  final from = b.exportedAt == null ? '' : ', from ${_shortDay(b.exportedAt!)}';
  return [
    TextSpan(text: '$name has '),
    TextSpan(text: n(d.workouts.length, 'workout'), style: bold),
    TextSpan(text: ' and $plans$from. It replaces everything on this phone now.'),
    if (dropsActive) const TextSpan(text: ' Your workout in progress is discarded too.'),
  ];
}

Future<void> _restore(BuildContext context) async {
  if (kIsWeb) return showGpSnack(context, _noWeb);
  final (String, String)? picked;
  try {
    picked = await pickBackupFile();
  } catch (e) {
    debugPrint('Pick failed: $e');
    if (context.mounted) showGpSnack(context, 'Couldn’t open that file. Nothing on this phone has changed.');
    return;
  }
  if (picked == null || !context.mounted) return;
  await restoreFlow(context, picked.$1, picked.$2);
}

/// Validates [raw] first; the state is only touched after the confirm.
@visibleForTesting
Future<void> restoreFlow(BuildContext context, String name, String raw) async {
  final Backup b;
  try {
    b = AppState.parseBackup(raw);
  } on NewerVersionException {
    return _ok(context, 'Can’t restore this file yet',
        '$name was made by a newer Gym Pal. Update the app, then restore it. Nothing on this phone has changed.');
  } catch (e) {
    debugPrint('Not a backup: $e');
    return _ok(context, 'That file isn’t a Gym Pal backup',
        'Choose a file named like gympal-2026-12-18.json. Nothing on this phone has changed.');
  }
  final g = context.gp;
  final body = Text.rich(
    TextSpan(
      children: [
        ...restoreSummary(name, b, GpText.bodyStrong.copyWith(color: g.ink), dropsActive: AppScope.read(context).active != null),
        if (AppScope.read(context).savesBlocked) const TextSpan(text: _replacesUnreadable),
      ],
    ),
    style: GpText.body.copyWith(color: g.ink),
  );
  final yes = await _dialog<bool>(
    context,
    title: 'Restore this backup?',
    body: body,
    actions: (c) => [
      GpButton('Cancel', kind: BtnKind.secondary, block: true, onPressed: () => Navigator.pop(c, false)),
      GpButton('Restore', kind: BtnKind.danger, block: true, onPressed: () => Navigator.pop(c, true)),
    ],
  );
  if (yes != true || !context.mounted) return;
  AppScope.read(context).restore(b);
  showGpSnack(context, 'Backup restored');
}

Future<void> _ok(BuildContext context, String title, String text) => _dialog<void>(
  context,
  title: title,
  body: Text(text, style: GpText.body.copyWith(color: context.gp.ink)),
  actions: (c) => [GpButton('OK', block: true, onPressed: () => Navigator.pop(c))],
);

const _replacesUnreadable = ' Your saved data that can’t be read right now is replaced for good.';

Future<void> _reset(BuildContext context) async {
  final typed = ValueNotifier(false);
  final yes = await _dialog<bool>(
    context,
    title: 'Reset all data?',
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'This deletes your plans, workouts and custom exercises on this phone. Theme and settings stay.'
          '${AppScope.read(context).active != null ? ' Your workout in progress is discarded too.' : ''}'
          '${AppScope.read(context).savesBlocked ? _replacesUnreadable : ''}',
          style: GpText.body.copyWith(color: context.gp.ink),
        ),
        const SizedBox(height: s4),
        TextField(
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Type RESET to confirm'),
          onChanged: (v) => typed.value = v.trim() == 'RESET',
        ),
      ],
    ),
    actions: (c) => [
      GpButton('Cancel', kind: BtnKind.secondary, block: true, onPressed: () => Navigator.pop(c, false)),
      ValueListenableBuilder(
        valueListenable: typed,
        // Disabled shows as the muted primary: GpButton's danger fill has no disabled look.
        builder: (_, ok, _) => GpButton('Reset',
            kind: ok ? BtnKind.danger : BtnKind.primary, block: true, onPressed: ok ? () => Navigator.pop(c, true) : null),
      ),
    ],
  );
  typed.dispose();
  if (yes != true || !context.mounted) return;
  // No snackbar: setup comes back (shell's onReset), and a snackbar would cover its Skip button.
  AppScope.read(context).resetData();
}

/// Same frame as showGpConfirm, with a widget body and any buttons (one or two, side by side).
Future<T?> _dialog<T>(BuildContext context,
    {required String title, required Widget body, required List<Widget> Function(BuildContext) actions}) {
  final g = context.gp;
  return showDialog<T>(
    context: context,
    barrierColor: g.scrim,
    builder: (c) => Dialog(
      backgroundColor: g.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(rLg)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(s6),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: GpText.title.copyWith(color: g.ink)),
          const SizedBox(height: s3),
          body,
          const SizedBox(height: s6),
          Row(children: [
            for (final (i, a) in actions(c).indexed) ...[if (i > 0) const SizedBox(width: s2), Expanded(child: a)],
          ]),
        ]),
      ),
    ),
  );
}
