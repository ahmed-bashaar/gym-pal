import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../logic/targets.dart';
import '../logic/units.dart';
import '../main.dart';
import '../ui/form_art.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

/// Multi-select exercise picker. Returns exercise ids, or null when closed.
Future<List<String>?> showExercisePicker(BuildContext context) =>
    showGpSheet<List<String>>(context, full: true, builder: (_) => const _Picker());

const areaLabel = {Area.legs: 'Legs', Area.push: 'Push', Area.pull: 'Pull', Area.core: 'Core', Area.cardio: 'Cardio'};
const typeLabel = {
  SetType.weightReps: 'Weight × reps',
  SetType.repsOnly: 'Reps only',
  SetType.timeDistance: 'Time + distance',
  SetType.hold: 'Hold',
};

/// "60 kg × 8", "135 lb × 8", "12 reps", "12 reps + 10 kg", "0:45", "20:00 · 3.2 km".
String formatSet(Exercise ex, LoggedSet s, String units) => switch (ex.type) {
  SetType.weightReps => '${formatWeightWithUnit(s.weight ?? 0, units)} × ${s.reps ?? 0}',
  SetType.repsOnly => '${s.reps ?? 0} reps${(s.weight ?? 0) > 0 ? ' + ${formatWeightWithUnit(s.weight!, units)}' : ''}',
  SetType.hold => formatSeconds(s.seconds ?? 0),
  SetType.timeDistance => [
    formatSeconds(s.seconds ?? 0),
    if ((s.distanceKm ?? 0) > 0) '${formatKg(s.distanceKm!)} km',
  ].join(' · '),
};

/// Area for a new exercise when no area chip is selected.
Area _areaFor(SetType t, Area? chosen) =>
    chosen ??
    switch (t) {
      SetType.timeDistance => Area.cardio,
      SetType.hold => Area.core,
      _ => Area.push,
    };

/// Set type chips for a new exercise ("How do you log it?").
Widget _typeChips(ValueChanged<SetType> onPick) => Wrap(
  spacing: space2,
  runSpacing: space2,
  children: [
    for (final t in SetType.values)
      ActionChip(
        label: Text(typeLabel[t]!),
        materialTapTargetSize: MaterialTapTargetSize.padded,
        onPressed: () => onPick(t),
      ),
  ],
);

/// "How do you log it?" sheet that adds [name] as the user's own exercise.
/// Returns it, or null when closed.
Future<Exercise?> showCreateExercise(BuildContext context, String name, {Area? area}) => showGpSheet<Exercise>(
  context,
  builder: (c) {
    final g = c.gp;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(space4, 0, space4, space6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Create “$name”', style: GpText.title.copyWith(color: g.ink)),
                ),
                GpIconButton(Icons.close, label: 'Close', onPressed: () => Navigator.pop(c)),
              ],
            ),
            const SizedBox(height: space2),
            Text('How do you log it?', style: GpText.body.copyWith(color: g.ink)),
            const SizedBox(height: space2),
            _typeChips((t) => Navigator.pop(c, AppScope.read(c).addCustomExercise(name, t, _areaFor(t, area)))),
          ],
        ),
      ),
    );
  },
);

class _Picker extends StatefulWidget {
  const _Picker();
  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  String _q = '';
  Area? _area;
  bool _creating = false;
  final _picked = <String>[];

  void _create(SetType t) {
    final e = AppScope.read(context).addCustomExercise(_q, t, _areaFor(t, _area));
    Navigator.pop(context, [..._picked, e.id]);
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final g = context.gp;
    final all = st.exercises.values.toList()..sort((a, b) => a.name.compareTo(b.name));
    final q = _q.trim().toLowerCase();
    final shown = all.where((e) => (_area == null || e.area == _area) && e.name.toLowerCase().contains(q)).toList();
    // Recent: exercises from finished workouts, newest first, at most 8.
    final recent = <String>[];
    for (final w in st.workouts.toList()..sort((a, b) => b.startedAt.compareTo(a.startedAt))) {
      for (final e in w.exercises) {
        if (recent.length < 8 && !recent.contains(e.exerciseId) && st.exercises.containsKey(e.exerciseId))
          recent.add(e.exerciseId);
      }
    }
    final browsing = q.isEmpty && _area == null && recent.isNotEmpty;

    Widget row(Exercise e) {
      final last = history(e.id, st.workouts).firstOrNull;
      final on = _picked.contains(e.id);
      return InkWell(
        onTap: () => setState(() => on ? _picked.remove(e.id) : _picked.add(e.id)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: tapGym),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: space4, vertical: space2),
            child: Row(
              children: [
                ExcludeSemantics(child: FocusThumb.exercise(e.id, size: 44)),
                const SizedBox(width: space3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e.name, style: GpText.bodyStrong.copyWith(color: g.ink)),
                      if (last != null)
                        Text(
                          formatSet(e, last.$2.logged.first, st.units),
                          style: GpText.caption.copyWith(color: g.inkMuted),
                        ),
                    ],
                  ),
                ),
                Checkbox(value: on, onChanged: (_) => setState(() => on ? _picked.remove(e.id) : _picked.add(e.id))),
              ],
            ),
          ),
        ),
      );
    }

    Widget head(String t) =>
        Padding(padding: const EdgeInsets.fromLTRB(space4, space4, space4, space2), child: Overline(t));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(space4, 0, space2, space2),
          child: Row(
            children: [
              Expanded(
                child: Text('Add exercises', style: GpText.title.copyWith(color: g.ink)),
              ),
              GpIconButton(Icons.close, label: 'Close', onPressed: () => Navigator.pop(context)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: space4),
          child: TextField(
            autofocus: true,
            onChanged: (v) => setState(() {
              _q = v;
              _creating = false;
            }),
            style: GpText.body.copyWith(color: g.ink),
            decoration: InputDecoration(
              hintText: 'Search exercises',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: g.surface2,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(radiusMd), borderSide: BorderSide.none),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(radiusMd),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(space4, space3, space4, 0),
          // The sheet's Column centres a narrow Wrap; keep the chips flush left like the search field.
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Wrap(
              spacing: space2,
              runSpacing: space2,
              children: [
                for (final a in Area.values)
                  ChoiceChip(
                    label: Text(areaLabel[a]!),
                    selected: _area == a,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (on) => setState(() => _area = on ? a : null),
                  ),
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView(
            children: [
              if (browsing) ...[
                head('Recent'),
                for (final id in recent) row(st.exercise(id)),
                head('All exercises'),
                for (final e in shown.where((e) => !recent.contains(e.id))) row(e),
              ] else
                for (final e in shown) row(e),
              if (shown.isEmpty && q.isNotEmpty) ...[
                InkWell(
                  onTap: () => setState(() => _creating = true),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: tapGym),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: space4, vertical: space2),
                      child: Row(
                        children: [
                          Icon(Icons.add, color: g.accentInk),
                          const SizedBox(width: space2),
                          Expanded(
                            child: Text('Create "${_q.trim()}"', style: GpText.label.copyWith(color: g.accentInk)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (_creating)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: space4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('How do you log it?', style: GpText.body.copyWith(color: g.ink)),
                        const SizedBox(height: space2),
                        _typeChips(_create),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(space4),
          child: GpButton(
            _picked.isEmpty ? 'Add' : 'Add (${_picked.length})',
            xl: true,
            onPressed: _picked.isEmpty ? null : () => Navigator.pop(context, [..._picked]),
          ),
        ),
      ],
    );
  }
}
