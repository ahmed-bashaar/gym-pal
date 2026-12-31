import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/starter_plans.dart';
import '../data/store.dart';
import '../logic/routine_slots.dart';
import '../ui/app_scope.dart';
import '../ui/name_dialog.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'editable_routine.dart';
import 'exercise_picker.dart';
import 'plan_editor_routine_card.dart';
import 'slot_sheet.dart';

const _minHeightForSaveBar = 240.0;

/// Opens the plan editor: [plan] to edit it, [draft] (a built plan not saved
/// yet) or neither for a new plan of your own.
Future<void> openPlanEditor(BuildContext context, {Plan? plan, Starter? draft}) => Navigator.of(context).push(
  MaterialPageRoute(
    builder: (_) => PlanEditor(plan: plan, draft: draft),
  ),
);

class PlanEditor extends StatefulWidget {
  final Plan? plan;
  final Starter? draft;
  const PlanEditor({super.key, this.plan, this.draft});

  @override
  State<PlanEditor> createState() => _PlanEditorState();
}

class _PlanEditorState extends State<PlanEditor> {
  late final TextEditingController _nameField;
  late final List<EditableRoutine> _routines;
  bool _dirty = false;
  String? _nameError;

  /// Why Save did not save; shown above Save (the name field can be scrolled away).
  String? _saveError;

  bool get _isNewPlan => widget.plan == null;

  @override
  void initState() {
    super.initState();
    final appState = AppScope.read(context);
    _nameField = TextEditingController(text: _initialName(appState));
    _routines = _initialRoutines(appState);
  }

  String _initialName(AppState appState) {
    final plan = widget.plan;
    if (plan != null) return plan.name;

    // A draft gets the name Save routine would give it, so Save doesn't refuse a taken name.
    final draft = widget.draft;
    return draft == null ? '' : appState.uniquePlanName(draft.name);
  }

  List<EditableRoutine> _initialRoutines(AppState appState) {
    final plan = widget.plan;
    if (plan != null) {
      return [
        for (final routine in appState.routinesOf(plan))
          EditableRoutine(id: routine.id, name: routine.name, slots: routine.exercises),
      ];
    }
    final draft = widget.draft;
    if (draft != null) {
      return [for (final (name, slots) in draft.routines) EditableRoutine(name: name, slots: slots)];
    }
    return [EditableRoutine(name: 'Workout A')];
  }

  @override
  void dispose() {
    _nameField.dispose();
    super.dispose();
  }

  /// Every change by the user goes through here, so leaving asks before it is lost.
  void _edit(VoidCallback change) => setState(() {
    change();
    _saveError = null;
    _dirty = true;
  });

  // ---------- routines ----------

  void _addRoutine() => _edit(() => _routines.add(EditableRoutine(name: _nextRoutineName())));

  /// "Workout B" for the second routine, and so on; skips names in use.
  String _nextRoutineName() {
    final takenNames = {for (final routine in _routines) routine.name};
    for (var i = _routines.length; ; i++) {
      final suffix = i < 26 ? String.fromCharCode('A'.codeUnitAt(0) + i) : '${i + 1}';
      final name = 'Workout $suffix';
      if (!takenNames.contains(name)) return name;
    }
  }

  void _moveRoutine(int from, int to) => _edit(() => _routines.insert(to, _routines.removeAt(from)));

  void _onRoutineAction(EditableRoutine routine, RoutineAction action) {
    switch (action) {
      case RoutineAction.rename:
        _renameRoutine(routine);
      case RoutineAction.duplicate:
        final copy = EditableRoutine(name: '${routine.name} copy', slots: routine.slots);
        _edit(() => _routines.insert(_routines.indexOf(routine) + 1, copy));
      case RoutineAction.delete:
        _edit(() => _routines.remove(routine));
    }
  }

  void _renameRoutine(EditableRoutine routine) {
    showNameDialog(
      context,
      title: 'Rename workout',
      initial: routine.name,
      save: (name) {
        _edit(() => routine.name = name.trim());
        return null;
      },
    );
  }

  Future<void> _addExercises(EditableRoutine routine) async {
    final exerciseIds = await showExercisePicker(context);
    if (exerciseIds == null || !mounted) return;

    final appState = AppScope.read(context);
    final added = [for (final id in exerciseIds) EditableSlot(newSlot(appState.exercise(id)))];
    _edit(() => routine.editableSlots.addAll(added));
  }

  Future<void> _changeSlot(EditableSlot editableSlot) async {
    final exercise = AppScope.read(context).exercise(editableSlot.slot.exerciseId);
    final changedSlot = await showSlotSheet(context, exercise, editableSlot.slot);
    if (changedSlot != null && mounted) _edit(() => editableSlot.slot = changedSlot);
  }

  // ---------- save and leave ----------

  void _save() {
    final name = _nameField.text.trim();
    final nameError = _nameProblem(name);
    if (nameError != null) {
      setState(() {
        _nameError = nameError;
        _saveError = nameError;
      });
      return;
    }
    final emptyRoutine = _routines.where((routine) => routine.editableSlots.isEmpty).firstOrNull;
    if (emptyRoutine != null) {
      setState(() => _saveError = '${emptyRoutine.name} has no exercises. Add some or delete it.');
      return;
    }

    final plan = widget.plan;
    if (plan != null) {
      _saveChanges(plan, name);
    } else {
      _addPlan(name);
    }
  }

  String? _nameProblem(String name) {
    if (name.isEmpty) return 'Give your routine a name.';

    final otherPlans = AppScope.read(context).plans.where((plan) => plan != widget.plan);
    final isTaken = otherPlans.any((plan) => plan.name.toLowerCase() == name.toLowerCase());
    return isTaken ? 'You already have a routine called $name.' : null;
  }

  void _saveChanges(Plan plan, String name) {
    final saved = AppScope.read(context)
        .savePlan(plan, name, [for (final routine in _routines) (routine.id, routine.name, routine.slots)]);
    if (!saved) {
      setState(() => _saveError = 'Finish or discard the workout in progress first.');
      return;
    }
    Navigator.of(context).pop();
  }

  void _addPlan(String name) {
    final navigator = Navigator.of(context);
    final draft = widget.draft;
    final added = AppScope.read(context).addStarter(
      Starter(
        name,
        draft?.who ?? '',
        draft?.kit ?? Kit.gym,
        [for (final routine in _routines) (routine.name, routine.slots)],
        family: draft?.family ?? 'custom',
        aim: draft?.aim,
      ),
    );
    navigator.popUntil((route) => route.isFirst);
    showGpSnack(navigator.context, '${added.name} added');
  }

  Future<void> _confirmLeave() async {
    final navigator = Navigator.of(context);
    final confirmed = await showGpConfirm(
      context,
      title: _isNewPlan ? 'Discard this routine?' : 'Discard your changes?',
      text: _isNewPlan ? 'It won’t be saved.' : 'Your routine stays as it was.',
      action: 'Discard',
      danger: true,
      cancel: 'Keep editing',
    );
    if (confirmed && mounted) {
      setState(() => _dirty = false);
      navigator.pop();
    }
  }

  /// Not on a phone held sideways with the keyboard open, where the bar would leave nothing to type in.
  static bool _hasRoomForSaveBar(BuildContext context) {
    final heightAboveKeyboard = MediaQuery.sizeOf(context).height - MediaQuery.viewInsetsOf(context).bottom;
    return heightAboveKeyboard >= _minHeightForSaveBar;
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_dirty,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) _confirmLeave();
    },
    child: Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _Header(title: _isNewPlan ? 'NEW ROUTINE' : 'EDIT ROUTINE'),
            Expanded(
              child: ReorderableListView(
                buildDefaultDragHandles: false,
                padding: const EdgeInsets.fromLTRB(space4, space4, space4, space6),
                header: _NameAndRoutinesTitle(
                  nameField: _nameField,
                  nameError: _nameError,
                  onNameChanged: () => _edit(() => _nameError = null),
                ),
                footer: Align(
                  alignment: Alignment.centerLeft,
                  child: GpButton('Add workout', kind: BtnKind.secondary, icon: Icons.add, onPressed: _addRoutine),
                ),
                onReorderItem: _moveRoutine,
                children: [
                  for (final (i, routine) in _routines.indexed)
                    Padding(
                      key: routine.key,
                      padding: const EdgeInsets.only(bottom: space3),
                      // Names what the list's own Move up and Move down actions move.
                      child: Semantics(
                        label: routine.name,
                        child: RoutineCard(
                          index: i,
                          routine: routine,
                          isOnlyRoutine: _routines.length == 1,
                          edit: _edit,
                          onAction: (action) => _onRoutineAction(routine, action),
                          onAddExercises: () => _addExercises(routine),
                          onChangeSlot: _changeSlot,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (_hasRoomForSaveBar(context)) _SaveBar(error: _saveError, onSave: _save),
          ],
        ),
      ),
    ),
  );
}

class _Header extends StatelessWidget {
  final String title;
  const _Header({required this.title});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(space2, space2, space4, 0),
    child: Row(
      children: [
        GpIconButton(Icons.arrow_back, label: 'Back', onPressed: () => Navigator.maybePop(context)),
        const SizedBox(width: space2),
        Expanded(child: ScreenTitle(title)),
      ],
    ),
  );
}

class _NameAndRoutinesTitle extends StatelessWidget {
  final TextEditingController nameField;
  final String? nameError;
  final VoidCallback onNameChanged;
  const _NameAndRoutinesTitle({required this.nameField, required this.nameError, required this.onNameChanged});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: space4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: nameField,
          textCapitalization: TextCapitalization.sentences,
          style: GpText.body.copyWith(color: context.gp.ink),
          onChanged: (_) => onNameChanged(),
          decoration: InputDecoration(labelText: 'Routine name', errorText: nameError, errorMaxLines: 3),
        ),
        const SizedBox(height: space6),
        const Overline('Workouts'),
      ],
    ),
  );
}

class _SaveBar extends StatelessWidget {
  final String? error;
  final VoidCallback onSave;
  const _SaveBar({required this.error, required this.onSave});

  @override
  Widget build(BuildContext context) {
    final error = this.error;
    return Padding(
      padding: const EdgeInsets.fromLTRB(space4, space2, space4, space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (error != null) ...[
            Semantics(
              liveRegion: true,
              child: Text(error, style: GpText.body.copyWith(color: context.gp.danger)),
            ),
            const SizedBox(height: space2),
          ],
          GpButton('Save routine', xl: true, onPressed: onSave),
        ],
      ),
    );
  }
}
