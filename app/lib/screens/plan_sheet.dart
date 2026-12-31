import 'package:material_ui/material_ui.dart';

import '../data/day.dart';
import '../data/models.dart';
import '../logic/schedule.dart';
import '../main.dart';
import '../ui/name_dialog.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'plan_editor.dart';
import 'when_controls.dart';

/// The aim a plan without one starts from.
const _defaultWeeklyAim = 3;
const _maxWeeklyAim = 7;
const _maxEveryN = 7;

/// Opens the full-height Plan sheet for [plan]. [focusWhen] scrolls to When ("Set days" snack action).
// When sits at the top of the sheet, so it is always in view on open; [focusWhen] needs no scrolling.
Future<void> openPlanSheet(BuildContext context, Plan plan, {bool focusWhen = false}) =>
    showGpSheet<void>(context, full: true, builder: (_) => _PlanSheet(plan: plan));

/// "Remove X and its N routines?" confirm; true when the user chose Remove.
Future<bool> confirmRemovePlan(BuildContext context, Plan plan) {
  final count = plan.routineIds.length;
  return showGpConfirm(
    context,
    title: 'Remove ${plan.name} and its $count routine${count == 1 ? '' : 's'}?',
    text: 'Your workouts stay in History.',
    action: 'Remove',
    danger: true,
  );
}

class _PlanSheet extends StatefulWidget {
  final Plan plan;
  const _PlanSheet({required this.plan});

  @override
  State<_PlanSheet> createState() => _PlanSheetState();
}

/// Holds the When being edited; it reaches the plan on Done or Keep.
class _PlanSheetState extends State<_PlanSheet> {
  Plan get plan => widget.plan;

  late When _when = plan.when;
  late int _days = plan.days;
  late int _everyN = plan.everyN;
  // Null until − or + is tapped, so a plan without an aim is not changed by opening the sheet.
  late int? _aim = plan.weeklyAim;

  int get _shownAim => _aim ?? _defaultWeeklyAim;

  bool get _dirty {
    if (_when != plan.when) return true;
    return switch (_when) {
      When.setDays => _days != plan.days,
      When.everyN => _everyN != plan.everyN,
      When.inOrder => _aim != plan.weeklyAim,
    };
  }

  bool get _canSave => _when != When.setDays || _days != 0;

  void _changeWhen(When when) => setState(() {
    _when = when;
    // Switching to In order saves the aim the stepper shows.
    if (when == When.inOrder && when != plan.when) _aim = _shownAim;
  });

  void _apply() {
    AppScope.read(context).setWhen(
      plan,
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
    final keep = await _confirmKeepChange(context);
    // Dismissed (scrim or Back): stay. Keep with no day picked: stay so a day can be picked.
    if (!mounted || keep == null || (keep && !_canSave)) return;

    if (keep) _apply();
    Navigator.pop(context);
  }

  Future<void> _removePlan() async {
    final appState = AppScope.read(context);
    final confirmed = await confirmRemovePlan(context, plan);
    if (!confirmed || !mounted) return;

    Navigator.pop(context);
    appState.removePlan(plan);
  }

  /// The live "Next:" hint, computed on a copy with the unsaved When.
  String _nextHint() {
    if (!_canSave) return 'Pick your days';

    final appState = AppScope.read(context);
    final today = appState.today;
    final editedPlan = Plan(
      id: plan.id,
      name: plan.name,
      kit: plan.kit,
      when: _when,
      days: _days,
      everyN: _everyN,
      weeklyAim: _aim,
      routineIds: plan.routineIds,
      nextRoutineId: plan.nextRoutineId,
      createdOn: plan.createdOn,
      whenChangedOn: _dirty ? dayKey(today) : plan.whenChangedOn,
    );
    final status = planStatus(editedPlan, appState.workouts, today, weekFirstDay: appState.weekFirstDay);
    return nextLine(editedPlan, status, today, appState.nextRoutine(plan).name);
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    if (!appState.plans.contains(plan)) return const SizedBox(); // removed; sheet is closing

    final isRunning = appState.active?.planId == plan.id;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _close();
      },
      child: Column(
        children: [
          _Header(plan: plan, onClose: _close),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(space4, space2, space4, space4),
              children: [
                const Overline('When'),
                const SizedBox(height: space2),
                WhenSegments(selected: _when, onChanged: _changeWhen),
                const SizedBox(height: space3),
                _whenDetail(appState.weekFirstDay),
                const SizedBox(height: space3),
                HintLine(icon: Icons.track_changes, target: true, text: Text(_nextHint())),
                const SizedBox(height: space4),
                const Overline('Routines'),
                const SizedBox(height: space2),
                _RoutineList(plan: plan),
                const SizedBox(height: space3),
                Wrap(
                  spacing: space2,
                  runSpacing: space2,
                  children: [
                    GpButton(
                      'Edit plan',
                      kind: BtnKind.secondary,
                      onPressed: () => openPlanEditor(context, plan: plan),
                    ),
                    GpButton('Remove plan', kind: BtnKind.dangerGhost, onPressed: isRunning ? null : _removePlan),
                  ],
                ),
                if (isRunning)
                  Text('Finish or discard your workout first', style: GpText.caption.copyWith(color: context.gp.ink)),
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

  /// The one setting that belongs to the chosen When: the aim, the days or the interval.
  Widget _whenDetail(int weekFirstDay) => switch (_when) {
    When.inOrder => GpStepper(
      value: '$_shownAim',
      unit: 'a week',
      semantic: 'aim',
      onMinus: _shownAim > 1 ? () => setState(() => _aim = _shownAim - 1) : null,
      onPlus: _shownAim < _maxWeeklyAim ? () => setState(() => _aim = _shownAim + 1) : null,
    ),
    When.setDays => DayChips(
      dayMask: _days,
      firstDay: weekFirstDay,
      onToggle: (weekday) => setState(() => _days ^= 1 << weekday),
    ),
    When.everyN => GpStepper(
      value: '$_everyN',
      unit: _everyN == 1 ? 'day' : 'days',
      semantic: 'days between workouts',
      onMinus: _everyN > 1 ? () => setState(() => _everyN--) : null,
      onPlus: _everyN < _maxEveryN ? () => setState(() => _everyN++) : null,
    ),
  };
}

/// Keep / Discard, or null when the dialog is dismissed without a choice.
// shortcut: mirrors showGpConfirm, which maps a dismissal to false; drop when it can return null.
Future<bool?> _confirmKeepChange(BuildContext context) {
  final colors = context.gp;
  return showDialog<bool>(
    context: context,
    barrierColor: colors.scrim,
    builder: (dialogContext) => Dialog(
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusLg)),
      child: Padding(
        padding: const EdgeInsets.all(space6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Keep this change?', style: GpText.title.copyWith(color: colors.ink)),
            const SizedBox(height: space6),
            Row(
              children: [
                Expanded(
                  child: GpButton(
                    'Discard',
                    kind: BtnKind.secondary,
                    block: true,
                    onPressed: () => Navigator.pop(dialogContext, false),
                  ),
                ),
                const SizedBox(width: space2),
                Expanded(child: GpButton('Keep', block: true, onPressed: () => Navigator.pop(dialogContext, true))),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// Plan name with Rename, and Close.
class _Header extends StatelessWidget {
  final Plan plan;
  final VoidCallback onClose;
  const _Header({required this.plan, required this.onClose});

  void _renamePlan(BuildContext context) {
    final appState = AppScope.read(context);
    showNameDialog(
      context,
      title: 'Rename plan',
      initial: plan.name,
      save: (name) => appState.renamePlan(plan, name) ? null : 'You already have a plan called ${name.trim()}.',
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(space4, 0, space2, 0),
    child: Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Text(plan.name, style: GpText.title.copyWith(color: context.gp.ink)),
              ),
              GpIconButton(Icons.edit_outlined, label: 'Rename plan', onPressed: () => _renamePlan(context)),
            ],
          ),
        ),
        GpIconButton(Icons.close, label: 'Close', onPressed: onClose),
      ],
    ),
  );
}

class _RoutineList extends StatelessWidget {
  final Plan plan;
  const _RoutineList({required this.plan});

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final colors = context.gp;
    final routines = appState.routinesOf(plan);
    final runningRoutineId = appState.active?.planId == plan.id ? appState.active?.routineId : null;

    return Container(
      decoration: BoxDecoration(color: colors.surface2, borderRadius: BorderRadius.circular(radiusMd)),
      child: Column(
        children: [
          for (final (i, routine) in routines.indexed) ...[
            if (i > 0) Divider(height: 1, color: colors.line),
            _RoutineRow(
              routine: routine,
              isNext: routine.id == plan.nextRoutineId,
              isOnlyRoutine: routines.length == 1,
              isRunning: routine.id == runningRoutineId,
            ),
          ],
        ],
      ),
    );
  }
}

enum _RoutineAction { rename, delete }

class _RoutineRow extends StatelessWidget {
  final Routine routine;
  final bool isNext;
  final bool isOnlyRoutine;
  final bool isRunning;
  const _RoutineRow({
    required this.routine,
    required this.isNext,
    required this.isOnlyRoutine,
    required this.isRunning,
  });

  void _rename(BuildContext context) {
    final appState = AppScope.read(context);
    showNameDialog(
      context,
      title: 'Rename routine',
      initial: routine.name,
      save: (name) {
        appState.renameRoutine(routine, name);
        return null;
      },
    );
  }

  Future<void> _delete(BuildContext context) async {
    final appState = AppScope.read(context);
    final confirmed = await showGpConfirm(
      context,
      title: 'Delete ${routine.name}?',
      text: 'Your workouts stay in History.',
      action: 'Delete',
      danger: true,
    );
    if (confirmed) appState.deleteRoutine(routine);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    final minutes = AppScope.of(context).estimateMinutes(routine);
    return Padding(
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
                    Text(routine.name, style: GpText.bodyStrong.copyWith(color: colors.ink)),
                    if (isNext) const GpBadge('Next', inset: true),
                  ],
                ),
                Text(
                  '${routine.exercises.length} exercises · ~$minutes min',
                  style: GpText.caption.copyWith(color: colors.ink),
                ),
              ],
            ),
          ),
          PopupMenuButton<_RoutineAction>(
            tooltip: 'More for ${routine.name}',
            icon: Icon(Icons.more_vert, color: colors.ink),
            color: colors.surface,
            onSelected: (action) => switch (action) {
              _RoutineAction.rename => _rename(context),
              _RoutineAction.delete => _delete(context),
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: _RoutineAction.rename,
                child: Text('Rename', style: GpText.body.copyWith(color: colors.ink)),
              ),
              if (!isOnlyRoutine)
                PopupMenuItem(
                  value: _RoutineAction.delete,
                  enabled: !isRunning,
                  child: Text('Delete', style: GpText.body.copyWith(color: colors.danger)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
