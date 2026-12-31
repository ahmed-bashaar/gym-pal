import 'package:material_ui/material_ui.dart';

import '../logic/routine_slots.dart';
import '../ui/app_scope.dart';
import '../ui/exercise_thumb.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'editable_routine.dart';

enum RoutineAction { rename, duplicate, delete }

/// One routine in the plan editor: its name, a menu, and its exercises to reorder, change and remove.
/// Changes inside the routine go through [edit]; what needs another sheet or
/// the list of routines is left to the editor.
class RoutineCard extends StatelessWidget {
  final int index;
  final EditableRoutine routine;
  final bool isOnlyRoutine;
  final ValueChanged<VoidCallback> edit;
  final ValueChanged<RoutineAction> onAction;
  final VoidCallback onAddExercises;
  final ValueChanged<EditableSlot> onChangeSlot;

  const RoutineCard({
    super.key,
    required this.index,
    required this.routine,
    required this.isOnlyRoutine,
    required this.edit,
    required this.onAction,
    required this.onAddExercises,
    required this.onChangeSlot,
  });

  void _moveSlot(int from, int to) {
    final slots = routine.editableSlots;
    edit(() => slots.insert(to, slots.removeAt(from)));
  }

  @override
  Widget build(BuildContext context) {
    final slots = routine.editableSlots;
    // Explicit nodes: the routine name and Add exercises stay apart from each other for screen readers.
    return Semantics(
      explicitChildNodes: true,
      child: GpCard(
        padding: const EdgeInsets.fromLTRB(space2, space2, space2, space3),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (isOnlyRoutine)
                  const SizedBox(width: space2)
                else
                  _DragHandle(index: index, label: 'Move ${routine.name}'),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(routine.name, style: GpText.title.copyWith(color: context.gp.ink)),
                  ),
                ),
                _RoutineMenu(routine: routine, canDelete: !isOnlyRoutine, onAction: onAction),
              ],
            ),
            ReorderableListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              onReorderItem: _moveSlot,
              children: [
                for (final (i, editableSlot) in slots.indexed)
                  _SlotRow(
                    key: editableSlot.key,
                    index: i,
                    editableSlot: editableSlot,
                    canMove: slots.length > 1,
                    onChange: () => onChangeSlot(editableSlot),
                    onRemove: () => edit(() => slots.remove(editableSlot)),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(left: space2),
              child: GpButton(
                'Add exercises',
                semantic: 'Add exercises to ${routine.name}',
                kind: BtnKind.ghost,
                icon: Icons.add,
                onPressed: onAddExercises,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoutineMenu extends StatelessWidget {
  final EditableRoutine routine;
  final bool canDelete;
  final ValueChanged<RoutineAction> onAction;
  const _RoutineMenu({required this.routine, required this.canDelete, required this.onAction});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    // The routine of the workout in progress can't go, as in the Plan sheet.
    final isRunning = routine.id != null && routine.id == AppScope.of(context).active?.routineId;
    return PopupMenuButton<RoutineAction>(
      tooltip: 'More for ${routine.name}',
      icon: Icon(Icons.more_vert, color: colors.ink),
      color: colors.surface,
      onSelected: onAction,
      itemBuilder: (_) => [
        PopupMenuItem(
          value: RoutineAction.rename,
          child: Text('Rename', style: GpText.body.copyWith(color: colors.ink)),
        ),
        PopupMenuItem(
          value: RoutineAction.duplicate,
          child: Text('Duplicate', style: GpText.body.copyWith(color: colors.ink)),
        ),
        if (canDelete)
          PopupMenuItem(
            value: RoutineAction.delete,
            enabled: !isRunning,
            child: Text('Delete', style: GpText.body.copyWith(color: colors.danger)),
          ),
      ],
    );
  }
}

/// One exercise: drag it, tap it to change sets and reps, or remove it.
class _SlotRow extends StatelessWidget {
  final int index;
  final EditableSlot editableSlot;
  final bool canMove;
  final VoidCallback onChange;
  final VoidCallback onRemove;
  const _SlotRow({
    super.key,
    required this.index,
    required this.editableSlot,
    required this.canMove,
    required this.onChange,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final slot = editableSlot.slot;
    final exercise = AppScope.of(context).exercise(slot.exerciseId);
    return Material(
      color: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: tapGym),
        child: Row(
          children: [
            if (canMove) _DragHandle(index: index, label: 'Move ${exercise.name}') else const SizedBox(width: tapMin),
            exerciseThumb(context, exercise),
            Expanded(
              child: _SlotButton(name: exercise.name, target: slotLabel(exercise, slot), onTap: onChange),
            ),
            GpIconButton(Icons.close, label: 'Remove ${exercise.name}', onPressed: onRemove),
          ],
        ),
      ),
    );
  }
}

/// Exercise name over its sets and reps, with a pencil.
class _SlotButton extends StatelessWidget {
  final String name;
  final String target;
  final VoidCallback onTap;
  const _SlotButton({required this.name, required this.target, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    return Semantics(
      button: true,
      label: '$name, $target. Change sets and reps',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radiusSm),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: tapMin),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: space1, vertical: space1),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(name, style: GpText.bodyStrong.copyWith(color: colors.ink)),
                Row(
                  children: [
                    Flexible(
                      child: Text(target, style: GpText.label.copyWith(color: colors.accentInk)),
                    ),
                    const SizedBox(width: space1),
                    Icon(Icons.edit_outlined, size: 16, color: colors.accentInk),
                  ],
                ),
              ],
            ),
          ),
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
