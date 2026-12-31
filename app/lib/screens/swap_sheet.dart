import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../main.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'exercises.dart' show equipmentLabel;
import 'swap_alternatives.dart';

const kitLabel = {Kit.gym: 'Full gym', Kit.dumbbells: 'Dumbbells', Kit.none: 'No equipment'};

/// What the Swap sheet chose.
class SwapChoice {
  /// The exercise to do instead; null = skip it today.
  final String? exerciseId;

  /// Also change the routine for next time.
  final bool always;

  const SwapChoice.skipToday() : exerciseId = null, always = false;

  const SwapChoice.use(String this.exerciseId, {required this.always});
}

/// Returns null when closed without a choice.
Future<SwapChoice?> showSwapSheet(BuildContext context, WorkoutExercise workoutExercise) =>
    showGpSheet<SwapChoice>(context, builder: (_) => _SwapSheet(workoutExercise));

class _SwapSheet extends StatefulWidget {
  final WorkoutExercise workoutExercise;

  const _SwapSheet(this.workoutExercise);

  @override
  State<_SwapSheet> createState() => _SwapSheetState();
}

class _SwapSheetState extends State<_SwapSheet> {
  bool _always = false;

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final colors = context.gp;
    final workout = appState.active;
    if (workout == null) return const SizedBox();

    final exercise = appState.exercise(widget.workoutExercise.exerciseId);
    final canSwap = widget.workoutExercise.logged.isEmpty;
    final alternatives = canSwap ? swapAlternatives(appState, workout, exercise) : const <Exercise>[];

    // Only a routine that holds this exercise can change for next time.
    final routine = appState.routines[workout.routineId];
    final isInRoutine = routine != null && routine.exercises.any((slot) => slot.exerciseId == exercise.id);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(space4, 0, space4, space6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Overline(exercise.name),
                      Text('Swap', style: GpText.title.copyWith(color: colors.ink)),
                    ],
                  ),
                ),
                GpIconButton(Icons.close, label: 'Close', onPressed: () => Navigator.pop(context)),
              ],
            ),
            if (alternatives.isEmpty) ...[
              const SizedBox(height: space2),
              Text(
                canSwap ? 'Nothing else fits this equipment.' : 'Already logged, so it stays today.',
                style: GpText.body.copyWith(color: colors.ink),
              ),
            ],
            if (canSwap) ...[
              const SizedBox(height: space2),
              _KitMenu(kit: swapKit(appState, workout), onSelected: (kit) => setState(() => pickSwapKit(workout, kit))),
            ],
            if (alternatives.isNotEmpty) ...[
              const SizedBox(height: space2),
              // Set before tapping Use: it decides what Use does.
              _DurationChoice(
                always: _always,
                // No routine (free workout), or added today: nothing to change for next time.
                routineName: isInRoutine ? routine.name : null,
                onChanged: (always) => setState(() => _always = always),
              ),
              const SizedBox(height: space3),
              _AlternativeList(
                alternatives,
                onUse: (id) => Navigator.pop(context, SwapChoice.use(id, always: _always && isInRoutine)),
              ),
            ],
            const SizedBox(height: space3),
            GpButton(
              'Skip today',
              kind: BtnKind.ghost,
              onPressed: () => Navigator.pop(context, const SwapChoice.skipToday()),
            ),
          ],
        ),
      ),
    );
  }
}

/// Changes the equipment for this workout only.
class _KitMenu extends StatelessWidget {
  final Kit kit;
  final ValueChanged<Kit> onSelected;

  const _KitMenu({required this.kit, required this.onSelected});

  @override
  Widget build(BuildContext context) => PopupMenuButton<Kit>(
    tooltip: 'Equipment for this workout',
    initialValue: kit,
    onSelected: onSelected,
    itemBuilder: (_) => [for (final option in Kit.values) PopupMenuItem(value: option, child: Text(kitLabel[option]!))],
    child: Chip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: Text(kitLabel[kit]!)),
          const Icon(Icons.arrow_drop_down, size: 20),
        ],
      ),
      materialTapTargetSize: MaterialTapTargetSize.padded,
    ),
  );
}

/// "Just today" or "Always"; without a [routineName] only "Just today".
class _DurationChoice extends StatelessWidget {
  final bool always;
  final String? routineName;
  final ValueChanged<bool> onChanged;

  const _DurationChoice({required this.always, required this.routineName, required this.onChanged});

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: space2,
    runSpacing: space2,
    children: [
      ChoiceChip(
        label: const Text('Just today'),
        selected: !always,
        materialTapTargetSize: MaterialTapTargetSize.padded,
        onSelected: (_) => onChanged(false),
      ),
      if (routineName != null)
        ChoiceChip(
          label: Text('Always', semanticsLabel: 'Always in $routineName'),
          selected: always,
          materialTapTargetSize: MaterialTapTargetSize.padded,
          onSelected: (_) => onChanged(true),
        ),
    ],
  );
}

class _AlternativeList extends StatelessWidget {
  final List<Exercise> alternatives;

  /// Called with the exercise's id.
  final ValueChanged<String> onUse;

  const _AlternativeList(this.alternatives, {required this.onUse});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;

    return Container(
      decoration: BoxDecoration(color: colors.surface2, borderRadius: BorderRadius.circular(radiusMd)),
      child: Column(
        children: [
          for (final alternative in alternatives)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: space4, vertical: space2),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(alternative.name, style: GpText.bodyStrong.copyWith(color: colors.ink)),
                        Text(equipmentLabel[alternative.equipment]!, style: GpText.caption.copyWith(color: colors.ink)),
                      ],
                    ),
                  ),
                  GpButton(
                    'Use',
                    semantic: 'Use ${alternative.name}',
                    kind: BtnKind.secondary,
                    onPressed: () => onUse(alternative.id),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
