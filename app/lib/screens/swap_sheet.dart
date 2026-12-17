import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/seed.dart' show musclesOf;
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

const kitLabel = {Kit.gym: 'Full gym', Kit.dumbbells: 'Dumbbells', Kit.none: 'No equipment'};

/// Kit picked with the sheet's chip, for one workout only.
String? _kitFor;
Kit? _kitPicked;

/// The kit [w]'s alternatives are filtered by: the chip's pick for this
/// workout, else the plan's kit. Free workouts use the latest plan workout's kit, else Full gym.
Kit swapKit(AppState st, Workout w) {
  if (_kitFor == w.id && _kitPicked != null) return _kitPicked!;
  final planId = w.planId ?? st.workouts.where((x) => x.planId != null).lastOrNull?.planId;
  return st.plan(planId)?.kit ?? Kit.gym;
}

void pickSwapKit(Workout w, Kit k) {
  _kitFor = w.id;
  _kitPicked = k;
}

/// 2-3 alternatives for [ex]: same area and set family, allowed by the kit,
/// not already in [w].
List<Exercise> swapAlternatives(AppState st, Workout w, Exercise ex) {
  final kit = swapKit(st, w);
  bool fits(Equipment e) => switch (kit) {
    Kit.gym => true,
    // shortcut: kettlebells share the home free-weights kit; split it if users ask.
    Kit.dumbbells => e == Equipment.dumbbell || e == Equipment.kettlebell || e == Equipment.bodyweight,
    Kit.none => e == Equipment.bodyweight,
  };
  final taken = {for (final e in w.exercises) e.exerciseId};
  final xs =
      st.exercises.values
          .where((x) => x.area == ex.area && _family(x.type) == _family(ex.type) && fits(x.equipment) && !taken.contains(x.id))
          .toList()
        // "Same muscles, different equipment": most shared muscles first, then other equipment,
        // then names sharing a word (bench press → dumbbell bench press).
        ..sort((a, b) {
          final m = _sharedMuscles(b.id, ex.id) - _sharedMuscles(a.id, ex.id);
          if (m != 0) return m;
          final d = (a.equipment == ex.equipment ? 1 : 0) - (b.equipment == ex.equipment ? 1 : 0);
          if (d != 0) return d;
          final s = _shared(b.name, ex.name) - _shared(a.name, ex.name);
          return s != 0 ? s : a.name.compareTo(b.name);
        });
  return xs.take(3).toList();
}

const _kitWords = {'barbell', 'dumbbell', 'cable', 'machine'};
Set<String> _words(String n) => n.toLowerCase().split(RegExp(r'[^a-z]+')).where((x) => x.length > 2 && !_kitWords.contains(x)).toSet();
int _shared(String a, String b) => _words(a).intersection(_words(b)).length;
int _sharedMuscles(String a, String b) => musclesOf(a).toSet().intersection(musclesOf(b).toSet()).length;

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
    // Only a routine that holds this exercise can change for next time.
    final routine = st.routines[w.routineId];
    final inRoutine = routine?.exercises.any((x) => x.exerciseId == widget.e.exerciseId) ?? false;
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
                  ? 'Nothing else fits this equipment.'
                  : 'Same muscles, different equipment.',
              style: GpText.body.copyWith(color: g.ink),
            ),
            if (canSwap) ...[
              const SizedBox(height: s2),
              // Changes the equipment for this workout only.
              PopupMenuButton<Kit>(
                tooltip: 'Equipment for this workout',
                initialValue: swapKit(st, w),
                onSelected: (k) => setState(() => pickSwapKit(w, k)),
                itemBuilder: (_) => [for (final k in Kit.values) PopupMenuItem(value: k, child: Text(kitLabel[k]!))],
                child: Chip(
                  label: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [Flexible(child: Text(kitLabel[swapKit(st, w)]!)), const Icon(Icons.arrow_drop_down, size: 20)],
                  ),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                ),
              ),
            ],
            if (alts.isNotEmpty) ...[
              const SizedBox(height: s2),
              // Set before tapping Use: it decides what Use does.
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
                  // No routine (free workout), or added today: nothing to change for next time.
                  if (inRoutine)
                    ChoiceChip(
                      label: Text('Always in ${routine!.name}'),
                      selected: _always,
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      onSelected: (_) => setState(() => _always = true),
                    ),
                ],
              ),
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
                              onPressed: () => Navigator.pop(context, (skip: false, exerciseId: a.id, always: _always && inRoutine)),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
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
