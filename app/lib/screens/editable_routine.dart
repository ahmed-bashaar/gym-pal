import 'package:flutter/foundation.dart';

import '../data/models.dart';

/// The plan editor's working copy of a routine; the saved one stays as it is until Save routine.
class EditableRoutine {
  /// Identifies the card while it is dragged: a new routine has no [id] yet.
  final key = UniqueKey();

  /// The saved routine this edits, or null for a new one.
  final String? id;
  String name;
  final List<EditableSlot> editableSlots;

  EditableRoutine({this.id, required this.name, List<RoutineExercise> slots = const []})
    : editableSlots = [for (final slot in slots) EditableSlot(slot)];

  List<RoutineExercise> get slots => [for (final editableSlot in editableSlots) editableSlot.slot];
}

/// One exercise row. The same exercise can be in a routine twice, so each row has its own key.
class EditableSlot {
  final key = UniqueKey();
  RoutineExercise slot;

  EditableSlot(this.slot);
}
