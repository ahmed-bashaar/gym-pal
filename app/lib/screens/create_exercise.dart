import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../logic/exercise_labels.dart';
import '../ui/app_scope.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

/// Sheet that asks how to log [name] and adds it as the user's own exercise.
/// Returns it, or null when closed. [area] is the area chip selected on the screen below, if any.
Future<Exercise?> showCreateExercise(BuildContext context, String name, {Area? area}) => showGpSheet<Exercise>(
  context,
  builder: (_) => _CreateExerciseSheet(name: name, selectedArea: area),
);

class _CreateExerciseSheet extends StatelessWidget {
  final String name;
  final Area? selectedArea;

  const _CreateExerciseSheet({required this.name, required this.selectedArea});

  @override
  Widget build(BuildContext context) {
    void create(SetType type) {
      final area = areaForNewExercise(type, selectedArea);
      Navigator.pop(context, AppScope.read(context).addCustomExercise(name, type, area));
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(space4, 0, space4, space6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetTitleRow('Create “$name”'),
            const SizedBox(height: space2),
            SetTypeQuestion(onPicked: create),
          ],
        ),
      ),
    );
  }
}

/// "How do you log it?" with one chip per set type.
class SetTypeQuestion extends StatelessWidget {
  final ValueChanged<SetType> onPicked;

  const SetTypeQuestion({super.key, required this.onPicked});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text('How do you log it?', style: GpText.body.copyWith(color: context.gp.ink)),
      const SizedBox(height: space2),
      Wrap(
        spacing: space2,
        runSpacing: space2,
        children: [
          for (final type in SetType.values)
            ActionChip(
              label: Text(typeLabel[type]!),
              materialTapTargetSize: MaterialTapTargetSize.padded,
              onPressed: () => onPicked(type),
            ),
        ],
      ),
    ],
  );
}

/// The selected area chip, or a guess from the set type when none is selected.
Area areaForNewExercise(SetType type, Area? selectedArea) {
  if (selectedArea != null) return selectedArea;
  return switch (type) {
    SetType.timeDistance => Area.cardio,
    SetType.hold => Area.core,
    SetType.weightReps || SetType.repsOnly => Area.push,
  };
}
