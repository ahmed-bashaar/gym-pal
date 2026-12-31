import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../main.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'exercise_picker.dart' show formatSet;

/// One row per set of an exercise: the logged ones, the current one and those still to come.
class SetList extends StatelessWidget {
  final WorkoutExercise workoutExercise;

  /// Values of the next set, shown on every set not logged yet.
  final LoggedSet draft;

  /// The logged set being changed, if any.
  final LoggedSet? editing;

  final ValueChanged<LoggedSet> onTapLogged;

  const SetList({
    super.key,
    required this.workoutExercise,
    required this.draft,
    required this.editing,
    required this.onTapLogged,
  });

  @override
  Widget build(BuildContext context) {
    final logged = workoutExercise.logged;
    final openCount = max(0, workoutExercise.planned - logged.length);

    return Column(
      children: [
        for (final (i, loggedSet) in logged.indexed) ...[
          _SetRow(
            number: i + 1,
            exerciseId: workoutExercise.exerciseId,
            values: loggedSet,
            isLogged: true,
            isHighlighted: identical(loggedSet, editing),
            onTap: () => onTapLogged(loggedSet),
          ),
          const SizedBox(height: space2),
        ],
        for (var i = 0; i < openCount; i++) ...[
          _SetRow(
            number: logged.length + i + 1,
            exerciseId: workoutExercise.exerciseId,
            values: draft,
            isLogged: false,
            isHighlighted: i == 0,
          ),
          const SizedBox(height: space2),
        ],
      ],
    );
  }
}

class _SetRow extends StatelessWidget {
  final int number;
  final String exerciseId;
  final LoggedSet values;
  final bool isLogged;

  /// The set the steppers change: the next one to log, or a logged one being edited.
  final bool isHighlighted;

  final VoidCallback? onTap;

  const _SetRow({
    required this.number,
    required this.exerciseId,
    required this.values,
    required this.isLogged,
    required this.isHighlighted,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final colors = context.gp;
    final isUpcoming = !isLogged && !isHighlighted;
    final textColor = isUpcoming ? colors.inkMuted : colors.ink;

    return Material(
      color: isLogged ? colors.doneSoft : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radiusSm),
        side: isHighlighted ? BorderSide(color: colors.ink, width: 2) : BorderSide.none,
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radiusSm),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: tapGym),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: space3, vertical: space2),
            child: Row(
              children: [
                _SetNumber(number, isLogged: isLogged, isCurrent: !isLogged && isHighlighted),
                const SizedBox(width: space3),
                Expanded(
                  child: Text(
                    formatSet(appState.exercise(exerciseId), values, appState.units),
                    style: GpText.numMd.copyWith(color: textColor),
                  ),
                ),
                if (isLogged && values.pr) ...[
                  const GpBadge('PR', pr: true, icon: Icons.emoji_events_outlined),
                  const SizedBox(width: space2),
                ],
                Icon(
                  isLogged ? Icons.check : Icons.check_box_outline_blank,
                  color: isLogged ? colors.done : colors.lineStrong,
                  semanticLabel: isLogged ? 'Logged' : 'Not logged',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Plain once logged; on a filled square before, accented for the current set.
class _SetNumber extends StatelessWidget {
  final int number;
  final bool isLogged;
  final bool isCurrent;

  const _SetNumber(this.number, {required this.isLogged, required this.isCurrent});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;

    final Color textColor;
    final Color? fill;
    if (isLogged) {
      textColor = colors.ink;
      fill = null;
    } else if (isCurrent) {
      textColor = colors.onAccent;
      fill = colors.accent;
    } else {
      textColor = colors.inkMuted;
      fill = colors.surface2;
    }

    return Container(
      constraints: const BoxConstraints(minWidth: 28),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: fill == null ? null : BoxDecoration(color: fill, borderRadius: BorderRadius.circular(radiusSm)),
      child: Text(
        '$number',
        textAlign: TextAlign.center,
        style: GpText.numMd.copyWith(color: textColor, fontSize: 18),
      ),
    );
  }
}
