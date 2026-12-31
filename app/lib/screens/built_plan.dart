import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/starter_plans.dart';
import '../logic/routine_slots.dart';
import '../ui/app_scope.dart';
import '../ui/exercise_thumb.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

/// The plan the builder made, as children of the build screen's ListView.
List<Widget> builtPlanSections(BuildContext context, Starter draft) => [
  const Overline('Your routine'),
  const SizedBox(height: space2),
  Text(draft.name.toUpperCase(), style: GpText.titleLg.copyWith(color: context.gp.ink)),
  const SizedBox(height: space4),
  for (final (i, (name, slots)) in draft.routines.indexed) ...[
    _RoutineCard(name: name, slots: slots, isNext: i == 0),
    const SizedBox(height: space3),
  ],
];

class _RoutineCard extends StatelessWidget {
  final String name;
  final List<RoutineExercise> slots;
  final bool isNext;
  const _RoutineCard({required this.name, required this.slots, required this.isNext});

  @override
  Widget build(BuildContext context) => GpCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(name, style: GpText.title.copyWith(color: context.gp.ink)),
            ),
            if (isNext) const GpBadge('Next'),
          ],
        ),
        const SizedBox(height: space2),
        for (final slot in slots) _SlotLine(slot: slot),
      ],
    ),
  );
}

class _SlotLine extends StatelessWidget {
  final RoutineExercise slot;
  const _SlotLine({required this.slot});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    final exercise = AppScope.of(context).exercise(slot.exerciseId);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: space1),
      child: Row(
        children: [
          exerciseThumb(context, exercise),
          // Wrap: at large text the sets drop below the name instead of squeezing it.
          Expanded(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: space2,
              children: [
                Text(exercise.name, style: GpText.body.copyWith(color: colors.ink)),
                Text(slotLabel(exercise, slot), style: GpText.label.copyWith(color: colors.inkMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
