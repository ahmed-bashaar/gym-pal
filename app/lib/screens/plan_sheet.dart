import 'package:material_ui/material_ui.dart';

import '../data/day.dart';
import '../data/models.dart';
import '../logic/schedule.dart';
import '../main.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'plan_editor.dart';

/// Opens the full-height Plan sheet for [plan]. [focusWhen] scrolls to When ("Set days" snack action).
// When sits at the top of the sheet, so it is always in view on open; [focusWhen] needs no scrolling.
Future<void> openPlanSheet(BuildContext context, Plan plan, {bool focusWhen = false}) =>
    showGpSheet<void>(context, full: true, builder: (_) => _PlanSheet(plan: plan));

/// "Remove X and its N routines?" confirm; true when the user chose Remove.
Future<bool> confirmRemovePlan(BuildContext context, Plan p) {
  final n = p.routineIds.length;
  return showGpConfirm(
    context,
    title: 'Remove ${p.name} and its $n routine${n == 1 ? '' : 's'}?',
    text: 'Your workouts stay in History.',
    action: 'Remove',
    danger: true,
  );
}

/// Text-field dialog. [save] returns an error line, or null when the name was applied.
Future<void> showNameDialog(
  BuildContext context, {
  required String title,
  required String initial,
  required String? Function(String) save,
}) {
  final ctl = TextEditingController(text: initial);
  String? error;
  return showDialog<void>(
    context: context,
    barrierColor: context.gp.scrim,
    builder: (c) => StatefulBuilder(
      builder: (c, set) {
        final g = c.gp;
        void submit() {
          if (ctl.text.trim().isEmpty) return; // keyboard Enter bypasses the disabled Save
          final e = save(ctl.text);
          if (e == null) {
            Navigator.pop(c);
          } else {
            set(() => error = e);
          }
        }

        return Dialog(
          backgroundColor: g.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusLg)),
          child: Padding(
            padding: const EdgeInsets.all(space6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: GpText.title.copyWith(color: g.ink)),
                const SizedBox(height: space4),
                TextField(
                  controller: ctl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.sentences,
                  style: GpText.body.copyWith(color: g.ink),
                  onChanged: (_) => set(() => error = null),
                  onSubmitted: (_) => submit(),
                  decoration: InputDecoration(errorText: error, errorMaxLines: 3),
                ),
                const SizedBox(height: space6),
                Row(
                  children: [
                    Expanded(
                      child: GpButton(
                        'Cancel',
                        kind: BtnKind.secondary,
                        block: true,
                        onPressed: () => Navigator.pop(c),
                      ),
                    ),
                    const SizedBox(width: space2),
                    Expanded(child: GpButton('Save', block: true, onPressed: ctl.text.trim().isEmpty ? null : submit)),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _PlanSheet extends StatefulWidget {
  final Plan plan;
  const _PlanSheet({required this.plan});
  @override
  State<_PlanSheet> createState() => _PlanSheetState();
}

class _PlanSheetState extends State<_PlanSheet> {
  Plan get p => widget.plan;
  late When _when = p.when;
  late int _days = p.days;
  late int _everyN = p.everyN;
  // Null until − or + is tapped, so a plan without an aim is not changed by opening the sheet.
  late int? _aim = p.weeklyAim;

  bool get _dirty =>
      _when != p.when ||
      (_when == When.setDays && _days != p.days) ||
      (_when == When.everyN && _everyN != p.everyN) ||
      (_when == When.inOrder && _aim != p.weeklyAim);

  bool get _canSave => _when != When.setDays || _days != 0;

  void _apply() {
    AppScope.read(context).setWhen(
      p,
      _when,
      days: _when == When.setDays ? _days : null,
      everyN: _when == When.everyN ? _everyN : null,
      aim: _aim,
    );
  }

  void _done() {
    _apply();
    Navigator.pop(context);
  }

  Future<void> _close() async {
    if (!_dirty) {
      Navigator.pop(context);
      return;
    }
    final keep = await _confirmKeep();
    // Dismissed (scrim or Back): stay. Keep with no day picked: stay so a day can be picked.
    if (!mounted || keep == null || (keep && !_canSave)) return;
    if (keep) _apply();
    Navigator.pop(context);
  }

  /// Keep / Discard, or null when the dialog is dismissed without a choice.
  // shortcut: mirrors showGpConfirm, which maps a dismissal to false; drop when it can return null.
  Future<bool?> _confirmKeep() {
    final g = context.gp;
    return showDialog<bool>(
      context: context,
      barrierColor: g.scrim,
      builder: (c) => Dialog(
        backgroundColor: g.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusLg)),
        child: Padding(
          padding: const EdgeInsets.all(space6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Keep this change?', style: GpText.title.copyWith(color: g.ink)),
              const SizedBox(height: space6),
              Row(
                children: [
                  Expanded(
                    child: GpButton(
                      'Discard',
                      kind: BtnKind.secondary,
                      block: true,
                      onPressed: () => Navigator.pop(c, false),
                    ),
                  ),
                  const SizedBox(width: space2),
                  Expanded(child: GpButton('Keep', block: true, onPressed: () => Navigator.pop(c, true))),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The live "Next:" hint, computed on a copy with the unsaved When.
  String _hint() {
    final st = AppScope.read(context);
    if (!_canSave) return 'Pick your days';
    final changed = _dirty;
    final tmp = Plan(
      id: p.id,
      name: p.name,
      kit: p.kit,
      when: _when,
      days: _days,
      everyN: _everyN,
      weeklyAim: _aim,
      routineIds: p.routineIds,
      nextRoutineId: p.nextRoutineId,
      createdOn: p.createdOn,
      whenChangedOn: changed ? dayKey(st.today) : p.whenChangedOn,
    );
    return nextLine(
      tmp,
      planStatus(tmp, st.workouts, st.today, weekFirstDay: st.weekFirstDay),
      st.today,
      st.nextRoutine(p).name,
    );
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final g = context.gp;
    if (!st.plans.contains(p)) return const SizedBox(); // removed; sheet is closing
    final routines = st.routinesOf(p);
    final running = st.active?.planId == p.id;

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _close();
      },
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(space4, 0, space2, 0),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(p.name, style: GpText.title.copyWith(color: g.ink)),
                      ),
                      GpIconButton(Icons.edit_outlined, label: 'Rename plan', onPressed: () => _renamePlan(context)),
                    ],
                  ),
                ),
                GpIconButton(Icons.close, label: 'Close', onPressed: _close),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(space4, space2, space4, space4),
              children: [
                const Overline('When'),
                const SizedBox(height: space2),
                _Segmented(
                  value: _when,
                  onChanged: (w) => setState(() {
                    _when = w;
                    // Switching to In order saves the aim the stepper shows.
                    if (w == When.inOrder && w != p.when) _aim ??= 3;
                  }),
                ),
                const SizedBox(height: space3),
                ...switch (_when) {
                  When.inOrder => [
                    GpStepper(
                      value: '${_aim ?? 3}',
                      unit: 'a week',
                      semantic: 'aim',
                      onMinus: (_aim ?? 3) > 1 ? () => setState(() => _aim = (_aim ?? 3) - 1) : null,
                      onPlus: (_aim ?? 3) < 7 ? () => setState(() => _aim = (_aim ?? 3) + 1) : null,
                    ),
                  ],
                  When.setDays => [
                    _DayChips(mask: _days, first: st.weekFirstDay, onToggle: (i) => setState(() => _days ^= 1 << i)),
                  ],
                  When.everyN => [
                    GpStepper(
                      value: '$_everyN',
                      unit: _everyN == 1 ? 'day' : 'days',
                      semantic: 'days between workouts',
                      onMinus: _everyN > 1 ? () => setState(() => _everyN--) : null,
                      onPlus: _everyN < 7 ? () => setState(() => _everyN++) : null,
                    ),
                  ],
                },
                const SizedBox(height: space3),
                HintLine(icon: Icons.track_changes, target: true, text: Text(_hint())),
                const SizedBox(height: space4),
                const Overline('Routines'),
                const SizedBox(height: space2),
                Container(
                  decoration: BoxDecoration(color: g.surface2, borderRadius: BorderRadius.circular(radiusMd)),
                  child: Column(
                    children: [
                      for (final (i, r) in routines.indexed) ...[
                        if (i > 0) Divider(height: 1, color: g.line),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(space4, space2, 0, space2),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Wrap(
                                      spacing: space2,
                                      crossAxisAlignment: WrapCrossAlignment.center,
                                      children: [
                                        Text(r.name, style: GpText.bodyStrong.copyWith(color: g.ink)),
                                        if (r.id == p.nextRoutineId) const GpBadge('Next', inset: true),
                                      ],
                                    ),
                                    Text(
                                      '${r.exercises.length} exercises · ~${st.estimateMinutes(r)} min',
                                      style: GpText.caption.copyWith(color: g.ink),
                                    ),
                                  ],
                                ),
                              ),
                              PopupMenuButton<String>(
                                tooltip: 'More for ${r.name}',
                                icon: Icon(Icons.more_vert, color: g.ink),
                                color: g.surface,
                                onSelected: (v) =>
                                    v == 'rename' ? _renameRoutine(context, r) : _deleteRoutine(context, r),
                                itemBuilder: (_) => [
                                  PopupMenuItem(
                                    value: 'rename',
                                    child: Text('Rename', style: GpText.body.copyWith(color: g.ink)),
                                  ),
                                  if (routines.length > 1)
                                    PopupMenuItem(
                                      value: 'delete',
                                      enabled: !(running && st.active?.routineId == r.id),
                                      child: Text('Delete', style: GpText.body.copyWith(color: g.danger)),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: space3),
                Wrap(
                  spacing: space2,
                  runSpacing: space2,
                  children: [
                    GpButton(
                      'Edit plan',
                      kind: BtnKind.secondary,
                      onPressed: () => openPlanEditor(context, plan: p),
                    ),
                    GpButton(
                      'Remove plan',
                      kind: BtnKind.dangerGhost,
                      onPressed: running ? null : () => _removePlan(context),
                    ),
                  ],
                ),
                if (running) Text('Finish or discard your workout first', style: GpText.caption.copyWith(color: g.ink)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(space4, space2, space4, space4),
            child: GpButton('Done', xl: true, onPressed: _canSave ? _done : null),
          ),
        ],
      ),
    );
  }

  void _renamePlan(BuildContext context) {
    final st = AppScope.read(context);
    showNameDialog(
      context,
      title: 'Rename plan',
      initial: p.name,
      save: (n) => st.renamePlan(p, n) ? null : 'You already have a plan called ${n.trim()}.',
    );
  }

  void _renameRoutine(BuildContext context, Routine r) {
    final st = AppScope.read(context);
    showNameDialog(
      context,
      title: 'Rename routine',
      initial: r.name,
      save: (n) {
        st.renameRoutine(r, n);
        return null;
      },
    );
  }

  Future<void> _deleteRoutine(BuildContext context, Routine r) async {
    final st = AppScope.read(context);
    final ok = await showGpConfirm(
      context,
      title: 'Delete ${r.name}?',
      text: 'Your workouts stay in History.',
      action: 'Delete',
      danger: true,
    );
    if (ok) st.deleteRoutine(r);
  }

  Future<void> _removePlan(BuildContext context) async {
    final st = AppScope.read(context);
    if (!await confirmRemovePlan(context, p) || !context.mounted) return;
    Navigator.pop(context);
    st.removePlan(p);
  }
}

/// [In order | On set days | Every few days]; selected = ink fill.
class _Segmented extends StatelessWidget {
  final When value;
  final ValueChanged<When> onChanged;
  const _Segmented({required this.value, required this.onChanged});

  static const _labels = {When.inOrder: 'In order', When.setDays: 'On set days', When.everyN: 'Every few days'};

  @override
  Widget build(BuildContext context) {
    final g = context.gp;
    final big = MediaQuery.textScalerOf(context).scale(1) > 1.5;
    final items = [
      for (final w in When.values)
        Semantics(
          button: true,
          selected: w == value,
          child: InkWell(
            onTap: () => onChanged(w),
            borderRadius: BorderRadius.circular(radiusSm),
            child: Container(
              constraints: const BoxConstraints(minHeight: tapMin),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: space1, vertical: space1),
              decoration: BoxDecoration(
                color: w == value ? g.ink : null,
                borderRadius: BorderRadius.circular(radiusSm),
              ),
              child: Text(
                _labels[w]!,
                textAlign: TextAlign.center,
                style: GpText.label.copyWith(color: w == value ? g.bg : g.ink),
              ),
            ),
          ),
        ),
    ];
    return Container(
      padding: const EdgeInsets.all(space1),
      decoration: BoxDecoration(color: g.surface2, borderRadius: BorderRadius.circular(radiusMd)),
      // At large text the three options stack, as in the 200% artboard.
      child: big
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: items)
          : Row(children: [for (final i in items) Expanded(child: i)]),
    );
  }
}

/// Seven weekday chips in locale order, check mark when selected.
class _DayChips extends StatelessWidget {
  final int mask;
  final int first;
  final ValueChanged<int> onToggle;
  const _DayChips({required this.mask, required this.first, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final g = context.gp;
    final cols = MediaQuery.textScalerOf(context).scale(1) > 1.5 ? 3 : 4;
    return LayoutBuilder(
      builder: (context, c) {
        final w = (c.maxWidth - space2 * (cols - 1)) / cols;
        return Wrap(
          spacing: space2,
          runSpacing: space2,
          children: [
            for (var k = 0; k < 7; k++)
              Builder(
                builder: (_) {
                  final i = (first + k) % 7;
                  final on = mask & (1 << i) != 0;
                  return Semantics(
                    button: true,
                    toggled: on,
                    child: SizedBox(
                      width: w,
                      child: Material(
                        color: on ? g.ink : Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(radiusSm),
                          side: BorderSide(color: on ? g.ink : g.lineStrong, width: 2),
                        ),
                        child: InkWell(
                          onTap: () => onToggle(i),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: tapGym),
                            child: Center(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (on) ...[Icon(Icons.check, size: 18, color: g.bg), const SizedBox(width: space1)],
                                  Flexible(
                                    child: Text(
                                      weekdayShort[i],
                                      style: GpText.label.copyWith(color: on ? g.bg : g.ink),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }
}
