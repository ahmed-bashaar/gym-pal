import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/seed.dart';
import '../main.dart';
import '../ui/form_art.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'exercise_picker.dart';
import 'plan_sheet.dart' show showNameDialog;

/// Opens the plan editor: [plan] to edit it, [draft] (a built plan not saved
/// yet) or neither for a new plan of your own.
Future<void> openPlanEditor(BuildContext context, {Plan? plan, Starter? draft}) => Navigator.of(context).push(
  MaterialPageRoute(
    builder: (_) => PlanEditor(plan: plan, draft: draft),
  ),
);

/// "3 × 8–12", "3 × 30 s", "1 × 10 min": what a slot asks for, by set type.
String slotLabel(Exercise ex, RoutineExercise e) => switch (ex.type) {
  SetType.hold => '${e.sets} × ${(e.start ?? 30).round()} s',
  SetType.timeDistance => '${e.sets} × ${((e.start ?? 600) / 60).round()} min',
  _ => '${e.sets} × ${e.repsMin == e.repsMax ? '${e.repsMin}' : '${e.repsMin}–${e.repsMax}'}',
};

/// Leading widget of an exercise row (editor and built plan): its focus areas.
/// Hidden from screen readers: the row already reads the name.
Widget exerciseThumb(BuildContext context, Exercise ex) =>
    ExcludeSemantics(child: Padding(padding: const EdgeInsets.only(right: s2), child: FocusThumb.exercise(ex.id, size: 44)));

/// A fresh slot for an exercise picked in the editor.
RoutineExercise _newSlot(Exercise ex) => switch (ex.type) {
  SetType.hold => RoutineExercise(ex.id, start: 30),
  SetType.timeDistance => RoutineExercise(ex.id, sets: 1, start: 600),
  _ => RoutineExercise(ex.id),
};

class _Ex {
  final key = UniqueKey();
  RoutineExercise e;
  _Ex(this.e);
}

class _Routine {
  final key = UniqueKey();
  final String? id;
  String name;
  final List<_Ex> exs;
  _Routine(this.id, this.name, List<RoutineExercise> exs) : exs = [for (final e in exs) _Ex(e)];
}

class PlanEditor extends StatefulWidget {
  final Plan? plan;
  final Starter? draft;
  const PlanEditor({super.key, this.plan, this.draft});

  @override
  State<PlanEditor> createState() => _PlanEditorState();
}

class _PlanEditorState extends State<PlanEditor> {
  late final TextEditingController _name;
  late final List<_Routine> _routines;
  bool _dirty = false;
  String? _nameError;

  /// Why Save did not save; shown above Save (the name field can be scrolled away).
  String? _error;

  @override
  void initState() {
    super.initState();
    final st = AppScope.read(context);
    final p = widget.plan, d = widget.draft;
    // A draft gets the name Save plan would give it, so Save doesn't refuse a taken name.
    _name = TextEditingController(text: p?.name ?? (d == null ? '' : st.uniquePlanName(d.name)));
    _routines = p != null
        ? [for (final r in st.routinesOf(p)) _Routine(r.id, r.name, r.exercises)]
        : d != null
        ? [for (final (n, exs) in d.routines) _Routine(null, n, exs)]
        : [_Routine(null, 'Routine A', [])];
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _edit(VoidCallback f) => setState(() {
    f();
    _error = null;
    _dirty = true;
  });

  /// "Routine B" for the second routine, and so on; skips names in use.
  String _nextName() {
    final taken = {for (final r in _routines) r.name};
    for (var n = _routines.length; ; n++) {
      final name = 'Routine ${n < 26 ? String.fromCharCode(65 + n) : n + 1}';
      if (!taken.contains(name)) return name;
    }
  }

  void _save() {
    final st = AppScope.read(context);
    final name = _name.text.trim();
    final p = widget.plan;
    if (name.isEmpty) {
      setState(() => _error = _nameError = 'Give your plan a name.');
      return;
    }
    if (st.plans.any((x) => x != p && x.name.toLowerCase() == name.toLowerCase())) {
      setState(() => _error = _nameError = 'You already have a plan called $name.');
      return;
    }
    final empty = _routines.where((r) => r.exs.isEmpty).firstOrNull;
    if (empty != null) {
      setState(() => _error = '${empty.name} has no exercises. Add some or delete it.');
      return;
    }
    final routines = [
      for (final r in _routines) (r.id, r.name, [for (final x in r.exs) x.e]),
    ];
    final nav = Navigator.of(context);
    if (p != null) {
      if (!st.savePlan(p, name, routines)) {
        setState(() => _error = 'Finish or discard your workout first.');
        return;
      }
      nav.pop();
      return;
    }
    final d = widget.draft;
    final added = st.addStarter(
      Starter(
        name,
        d?.who ?? '',
        d?.kit ?? Kit.gym,
        [for (final (_, n, exs) in routines) (n, exs)],
        family: d?.family ?? 'custom',
        aim: d?.aim,
      ),
    );
    nav.popUntil((r) => r.isFirst);
    showGpSnack(nav.context, '${added.name} added');
  }

  Future<void> _addExercises(_Routine r) async {
    final ids = await showExercisePicker(context);
    if (ids == null || !mounted) return;
    final st = AppScope.read(context);
    _edit(() => r.exs.addAll([for (final id in ids) _Ex(_newSlot(st.exercise(id)))]));
  }

  Future<void> _editSlot(_Ex x) async {
    final ex = AppScope.read(context).exercise(x.e.exerciseId);
    final e = await _showSlotSheet(context, ex, x.e);
    if (e != null && mounted) _edit(() => x.e = e);
  }

  void _routineAction(_Routine r, String v) {
    switch (v) {
      case 'rename':
        showNameDialog(
          context,
          title: 'Rename routine',
          initial: r.name,
          save: (n) {
            _edit(() => r.name = n.trim());
            return null;
          },
        );
      case 'duplicate':
        _edit(
          () => _routines.insert(
            _routines.indexOf(r) + 1,
            _Routine(null, '${r.name} copy', [for (final x in r.exs) x.e]),
          ),
        );
      case 'delete':
        _edit(() => _routines.remove(r));
    }
  }

  Future<void> _leave() async {
    final nav = Navigator.of(context);
    final ok = await showGpConfirm(
      context,
      title: widget.plan == null ? 'Discard this plan?' : 'Discard your changes?',
      text: widget.plan == null ? 'It won’t be saved.' : 'Your plan stays as it was.',
      action: 'Discard',
      danger: true,
      cancel: 'Keep editing',
    );
    if (ok && mounted) {
      setState(() => _dirty = false);
      nav.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = context.gp;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(s2, s2, s4, 0),
                child: Row(
                  children: [
                    GpIconButton(Icons.chevron_left, label: 'Back', onPressed: () => Navigator.maybePop(context)),
                    const SizedBox(width: s2),
                    Expanded(
                      child: Text(
                        widget.plan == null ? 'NEW PLAN' : 'EDIT PLAN',
                        style: GpText.titleLg.copyWith(color: g.ink),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ReorderableListView(
                  buildDefaultDragHandles: false,
                  padding: const EdgeInsets.fromLTRB(s4, s4, s4, s6),
                  header: Padding(
                    padding: const EdgeInsets.only(bottom: s4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextField(
                          controller: _name,
                          textCapitalization: TextCapitalization.sentences,
                          style: GpText.body.copyWith(color: g.ink),
                          onChanged: (_) => _edit(() => _nameError = null),
                          decoration: InputDecoration(labelText: 'Plan name', errorText: _nameError, errorMaxLines: 3),
                        ),
                        const SizedBox(height: s6),
                        const Overline('Routines, in order'),
                      ],
                    ),
                  ),
                  footer: Align(
                    alignment: Alignment.centerLeft,
                    child: GpButton(
                      'Add routine',
                      kind: BtnKind.secondary,
                      icon: Icons.add,
                      onPressed: () => _edit(() => _routines.add(_Routine(null, _nextName(), []))),
                    ),
                  ),
                  onReorderItem: (from, to) => _edit(() => _routines.insert(to, _routines.removeAt(from))),
                  children: [
                    for (final (i, r) in _routines.indexed)
                      Padding(
                        key: r.key,
                        padding: const EdgeInsets.only(bottom: s3),
                        child: _routineCard(i, r),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(s4, s2, s4, s4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_error != null) ...[
                      Semantics(
                        liveRegion: true,
                        child: Text(_error!, style: GpText.body.copyWith(color: g.danger)),
                      ),
                      const SizedBox(height: s2),
                    ],
                    GpButton('Save plan', xl: true, onPressed: _save),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _routineCard(int i, _Routine r) {
    final g = context.gp;
    final many = _routines.length > 1;
    // The routine of the workout in progress can't go, as in the Plan sheet.
    final busy = r.id != null && r.id == AppScope.of(context).active?.routineId;
    // Explicit nodes: the routine name and Add exercises stay apart from each other for screen readers.
    return Semantics(
      explicitChildNodes: true,
      child: GpCard(
        padding: const EdgeInsets.fromLTRB(s2, s2, s2, s3),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (many) _DragHandle(index: i, label: 'Move ${r.name}') else const SizedBox(width: s2),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(r.name, style: GpText.title.copyWith(color: g.ink)),
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'More for ${r.name}',
                  icon: Icon(Icons.more_vert, color: g.ink),
                  color: g.surface,
                  onSelected: (v) => _routineAction(r, v),
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'rename',
                      child: Text('Rename', style: GpText.body.copyWith(color: g.ink)),
                    ),
                    PopupMenuItem(
                      value: 'duplicate',
                      child: Text('Duplicate', style: GpText.body.copyWith(color: g.ink)),
                    ),
                    if (many)
                      PopupMenuItem(
                        value: 'delete',
                        enabled: !busy,
                        child: Text('Delete', style: GpText.body.copyWith(color: g.danger)),
                      ),
                  ],
                ),
              ],
            ),
            if (r.exs.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(s2, s1, s2, s2),
                child: Text('No exercises yet.', style: GpText.body.copyWith(color: g.inkMuted)),
              ),
            ReorderableListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              onReorderItem: (from, to) => _edit(() => r.exs.insert(to, r.exs.removeAt(from))),
              children: [for (final (j, x) in r.exs.indexed) _exerciseRow(j, r, x)],
            ),
            Padding(
              padding: const EdgeInsets.only(left: s2),
              child: GpButton('Add exercises', kind: BtnKind.ghost, icon: Icons.add, onPressed: () => _addExercises(r)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _exerciseRow(int j, _Routine r, _Ex x) {
    final g = context.gp;
    final ex = AppScope.of(context).exercise(x.e.exerciseId);
    final label = slotLabel(ex, x.e);
    return Material(
      key: x.key,
      color: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: tapGym),
        child: Row(
          children: [
            if (r.exs.length > 1) _DragHandle(index: j, label: 'Move ${ex.name}') else const SizedBox(width: tapMin),
            exerciseThumb(context, ex),
            Expanded(
              child: Semantics(
                button: true,
                label: '${ex.name}, $label. Change sets and reps',
                excludeSemantics: true,
                onTap: () => _editSlot(x),
                child: InkWell(
                  onTap: () => _editSlot(x),
                  borderRadius: BorderRadius.circular(rSm),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: tapMin),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: s1, vertical: s1),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(ex.name, style: GpText.bodyStrong.copyWith(color: g.ink)),
                          Row(
                            children: [
                              Flexible(
                                child: Text(label, style: GpText.label.copyWith(color: g.accentInk)),
                              ),
                              const SizedBox(width: s1),
                              Icon(Icons.edit_outlined, size: 16, color: g.accentInk),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            GpIconButton(Icons.close, label: 'Remove ${ex.name}', onPressed: () => _edit(() => r.exs.remove(x))),
          ],
        ),
      ),
    );
  }
}

/// 48dp drag handle for a ReorderableListView item; screen readers use the
/// list's own move actions, so the handle itself is hidden from them.
class _DragHandle extends StatelessWidget {
  final int index;
  final String label;
  const _DragHandle({required this.index, required this.label});

  @override
  Widget build(BuildContext context) => ReorderableDragStartListener(
    index: index,
    child: Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: SizedBox(
        width: tapMin,
        height: tapMin,
        child: ExcludeSemantics(child: Icon(Icons.drag_indicator, color: context.gp.inkMuted)),
      ),
    ),
  );
}

/// Sets and reps (or hold seconds, or minutes) for one exercise. Returns the
/// changed slot on Done, or null when closed.
Future<RoutineExercise?> _showSlotSheet(BuildContext context, Exercise ex, RoutineExercise e) {
  var sets = e.sets, lo = e.repsMin, hi = e.repsMax;
  final timed = ex.type == SetType.hold || ex.type == SetType.timeDistance;
  var start = e.start ?? (ex.type == SetType.timeDistance ? 600 : 30);
  return showGpSheet<RoutineExercise>(
    context,
    builder: (c) {
      return StatefulBuilder(
        builder: (c, set) {
          final g = c.gp;
          Widget label(String t) => Padding(
            padding: const EdgeInsets.only(top: s4, bottom: s2),
            child: Overline(t),
          );
          final secStep = ex.type == SetType.timeDistance ? 60.0 : 5.0;
          final secMax = ex.type == SetType.timeDistance ? 180 * 60.0 : 600.0;
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(s4, 0, s4, s6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(ex.name, style: GpText.title.copyWith(color: g.ink)),
                    ),
                    GpIconButton(Icons.close, label: 'Close', onPressed: () => Navigator.pop(c)),
                  ],
                ),
                label('Sets'),
                GpStepper(
                  value: '$sets',
                  unit: sets == 1 ? 'set' : 'sets',
                  semantic: 'sets',
                  onMinus: sets > 1 ? () => set(() => sets--) : null,
                  onPlus: sets < 10 ? () => set(() => sets++) : null,
                ),
                ...switch (ex.type) {
                  SetType.hold || SetType.timeDistance => [
                    label(ex.type == SetType.hold ? 'Hold for' : 'Time'),
                    GpStepper(
                      value: ex.type == SetType.hold ? '${start.round()}' : '${(start / 60).round()}',
                      unit: ex.type == SetType.hold ? 'seconds' : 'min',
                      semantic: ex.type == SetType.hold ? 'seconds' : 'minutes',
                      onMinus: start > secStep ? () => set(() => start -= secStep) : null,
                      onPlus: start < secMax ? () => set(() => start += secStep) : null,
                    ),
                  ],
                  _ => [
                    label('Reps, from'),
                    GpStepper(
                      value: '$lo',
                      unit: 'reps',
                      semantic: 'fewest reps',
                      onMinus: lo > 1 ? () => set(() => lo--) : null,
                      onPlus: lo < 100 ? () => set(() => hi = (++lo > hi) ? lo : hi) : null,
                    ),
                    label('Up to'),
                    GpStepper(
                      value: '$hi',
                      unit: 'reps',
                      semantic: 'most reps',
                      onMinus: hi > 1 ? () => set(() => lo = (--hi < lo) ? hi : lo) : null,
                      onPlus: hi < 100 ? () => set(() => hi++) : null,
                    ),
                  ],
                },
                const SizedBox(height: s6),
                GpButton(
                  'Done',
                  xl: true,
                  onPressed: () {
                    Navigator.pop(
                      c,
                      RoutineExercise(ex.id, sets: sets, repsMin: lo, repsMax: hi, start: timed ? start : e.start),
                    );
                  },
                ),
              ],
            ),
          );
        },
      );
    },
  );
}
