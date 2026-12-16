import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../main.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'exercise_picker.dart' show typeLabel;
import 'exercises.dart' show equipLabel;

/// What the "Can't do this?" sheet chose: skip it today, or use [exerciseId].
typedef SwapChoice = ({bool skip, String? exerciseId, bool always});

/// Reps and weight × reps swap with each other; holds and cardio only with their own kind.
int _family(SetType t) => t == SetType.repsOnly ? SetType.weightReps.index : t.index;

/// 2-3 alternatives for [ex]: same area and set family, allowed by the kit,
/// not already in [w]. Free workouts use the kit of the latest plan workout, else Full gym.
List<Exercise> swapAlternatives(AppState st, Workout w, Exercise ex) {
  final planId = w.planId ?? st.workouts.where((x) => x.planId != null).lastOrNull?.planId;
  final kit = st.plan(planId)?.kit ?? Kit.gym;
  bool fits(Equipment e) => switch (kit) {
    Kit.gym => true,
    Kit.dumbbells => e == Equipment.dumbbell || e == Equipment.bodyweight,
    Kit.none => e == Equipment.bodyweight,
  };
  final taken = {for (final e in w.exercises) e.exerciseId};
  final xs =
      st.exercises.values
          .where((x) => x.area == ex.area && _family(x.type) == _family(ex.type) && fits(x.equipment) && !taken.contains(x.id))
          .toList()
        // "Same muscles, different equipment": other equipment first.
        ..sort((a, b) {
          final d = (a.equipment == ex.equipment ? 1 : 0) - (b.equipment == ex.equipment ? 1 : 0);
          return d != 0 ? d : a.name.compareTo(b.name);
        });
  return xs.take(3).toList();
}

Future<SwapChoice?> showSwapSheet(BuildContext context, WorkoutExercise e) =>
    showGpSheet<SwapChoice>(context, builder: (_) => _SwapSheet(e));

class _SwapSheet extends StatefulWidget {
  final WorkoutExercise e;
  const _SwapSheet(this.e);
  @override
  State<_SwapSheet> createState() => _SwapSheetState();
}

class _SwapSheetState extends State<_SwapSheet> {
  bool _always = false;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final g = context.gp;
    final w = st.active;
    if (w == null) return const SizedBox();
    final ex = st.exercise(widget.e.exerciseId);
    final routine = st.routines[w.routineId];
    final canSwap = widget.e.logged.isEmpty;
    final alts = canSwap ? swapAlternatives(st, w, ex) : const <Exercise>[];
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(s4, 0, s4, s6),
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
                      Overline(ex.name),
                      Text('Can’t do this?', style: GpText.title.copyWith(color: g.ink)),
                    ],
                  ),
                ),
                GpIconButton(Icons.close, label: 'Close', onPressed: () => Navigator.pop(context)),
              ],
            ),
            const SizedBox(height: s2),
            Text(
              !canSwap
                  ? 'You’ve logged sets of this one, so it stays today.'
                  : alts.isEmpty
                  ? 'Nothing else fits this plan’s equipment.'
                  : 'Same muscles, different equipment.',
              style: GpText.body.copyWith(color: g.ink),
            ),
            if (alts.isNotEmpty) ...[
              const SizedBox(height: s3),
              Container(
                decoration: BoxDecoration(color: g.surface2, borderRadius: BorderRadius.circular(rMd)),
                child: Column(
                  children: [
                    for (final a in alts)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: s4, vertical: s2),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(a.name, style: GpText.bodyStrong.copyWith(color: g.ink)),
                                  Text(
                                    '${equipLabel[a.equipment]} · ${typeLabel[a.type]!.toLowerCase()}',
                                    style: GpText.caption.copyWith(color: g.ink),
                                  ),
                                ],
                              ),
                            ),
                            GpButton(
                              'Use',
                              kind: BtnKind.secondary,
                              onPressed: () => Navigator.pop(context, (skip: false, exerciseId: a.id, always: _always && routine != null)),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: s3),
              Wrap(
                spacing: s2,
                runSpacing: s2,
                children: [
                  ChoiceChip(
                    label: const Text('Just today'),
                    selected: !_always,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (_) => setState(() => _always = false),
                  ),
                  // No routine (free workout): nothing to change for next time.
                  if (routine != null)
                    ChoiceChip(
                      label: Text('Always in ${routine.name}'),
                      selected: _always,
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      onSelected: (_) => setState(() => _always = true),
                    ),
                ],
              ),
            ],
            const SizedBox(height: s3),
            GpButton(
              'Skip it today',
              kind: BtnKind.ghost,
              onPressed: () => Navigator.pop(context, (skip: true, exerciseId: null, always: false)),
            ),
          ],
        ),
      ),
    );
  }
}
