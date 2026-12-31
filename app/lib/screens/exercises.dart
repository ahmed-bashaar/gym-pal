import 'package:material_ui/material_ui.dart';

import '../data/day.dart';
import '../data/models.dart';
import '../data/seed.dart' show musclesOf;
import '../logic/targets.dart';
import '../logic/units.dart';
import '../main.dart';
import '../ui/form_art.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'exercise_picker.dart' show areaLabel, formatSet, showCreateExercise;
import 'settings.dart';

const equipmentLabel = {
  Equipment.barbell: 'Barbell',
  Equipment.dumbbell: 'Dumbbell',
  Equipment.kettlebell: 'Kettlebell',
  Equipment.cable: 'Cable',
  Equipment.machine: 'Machine',
  Equipment.bodyweight: 'Bodyweight',
};

IconData _icon(Exercise e) => e.type == SetType.hold || e.type == SetType.timeDistance
    ? Icons.timer_outlined
    : switch (e.equipment) {
        Equipment.barbell => Icons.fitness_center,
        Equipment.dumbbell || Equipment.kettlebell => Icons.sports_gymnastics,
        Equipment.cable => Icons.cable,
        Equipment.machine => Icons.precision_manufacturing_outlined,
        Equipment.bodyweight => Icons.accessibility_new,
      };

/// Comparable score of one set: weight first, then reps or seconds.
(double, int) _score(Exercise e, LoggedSet s) => switch (e.type) {
  SetType.weightReps => (s.weight ?? 0, s.reps ?? 0),
  SetType.repsOnly => (0, s.reps ?? 0),
  SetType.hold || SetType.timeDistance => (0, s.seconds ?? 0),
};

int _cmp((double, int) a, (double, int) b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2);

LoggedSet _top(Exercise e, Iterable<LoggedSet> sets) =>
    sets.reduce((a, b) => _cmp(_score(e, b), _score(e, a)) > 0 ? b : a);

/// "3 × 8 @ 80", "3 × 12", "3 × 0:45", "20:00 · 3.5 km"
String _sessionText(Exercise e, WorkoutExercise we, String units) {
  final n = we.logged.length;
  final top = _top(e, we.logged);
  return switch (e.type) {
    SetType.weightReps =>
      '$n × ${we.logged.map((s) => s.reps ?? 0).reduce((a, b) => a < b ? a : b)} @ ${formatWeight(top.weight ?? 0, units)}',
    SetType.repsOnly => '$n × ${top.reps ?? 0}',
    SetType.hold => '$n × ${formatSeconds(top.seconds ?? 0)}',
    SetType.timeDistance => [
      formatSeconds(top.seconds ?? 0),
      if (top.distanceKm != null) '${formatKg(top.distanceKm!)} km',
    ].join(' · '),
  };
}

/// "Today", "Fri" within the week, else "Fri 4 Dec".
String _dayLabel(DateTime today, String localDate) {
  final d = parseDay(localDate);
  final gap = daysBetween(d, today);
  if (gap <= 0) return 'Today';
  if (gap < 7) return weekdayShort[weekdayIndex(d)];
  return longDay(d);
}

class ExercisesScreen extends StatefulWidget {
  const ExercisesScreen({super.key});
  @override
  State<ExercisesScreen> createState() => _ExercisesScreenState();
}

class _ExercisesScreenState extends State<ExercisesScreen> {
  String _q = '';
  Area? _area;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final g = context.gp;
    final q = _q.trim().toLowerCase();
    final all = st.exercises.values.toList()..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final shown = all.where((e) => (_area == null || e.area == _area) && e.name.toLowerCase().contains(q)).toList();
    final hist = {for (final e in shown) e.id: history(e.id, st.workouts)};
    final done = shown.where((e) => hist[e.id]!.isNotEmpty).toList();
    final rest = shown.where((e) => hist[e.id]!.isEmpty).toList();

    Widget row(Exercise e) {
      final h = hist[e.id]!;
      final sub = h.isEmpty
          ? null
          : 'Best ${formatSet(e, _top(e, h.expand((x) => x.$2.logged)), st.units)} · ${_dayLabel(st.today, h.first.$1.localDate)}';
      return InkWell(
        onTap: () => showExerciseDetail(context, e.id),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: tapGym),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: space4, vertical: space2),
            child: Row(
              children: [
                Icon(_icon(e), color: g.ink, semanticLabel: equipmentLabel[e.equipment]),
                const SizedBox(width: space3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e.name, style: GpText.bodyStrong.copyWith(color: g.ink)),
                      if (sub != null) Text(sub, style: GpText.caption.copyWith(color: g.inkMuted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    Widget group(String title, List<Exercise> xs) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(padding: const EdgeInsets.fromLTRB(0, space4, 0, space2), child: Overline(title)),
        // Material so the row ink shows (GpCard is a plain Container).
        Material(
          color: g.surface,
          borderRadius: BorderRadius.circular(radiusLg),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final (i, e) in xs.indexed) ...[if (i > 0) Divider(height: 1, thickness: 1, color: g.line), row(e)],
            ],
          ),
        ),
      ],
    );

    final browsing = q.isEmpty && _area == null;
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(space4, space2, space4, space6),
        children: [
          Row(
            children: [
              Expanded(
                child: Text('EXERCISES', style: GpText.titleLg.copyWith(color: g.ink)),
              ),
              GpIconButton(Icons.settings_outlined, label: 'Settings', onPressed: () => openSettings(context)),
            ],
          ),
          const SizedBox(height: space2),
          TextField(
            onChanged: (v) => setState(() => _q = v),
            style: GpText.body.copyWith(color: g.ink),
            decoration: InputDecoration(
              hintText: 'Search ${all.length} exercises',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: g.surface,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(radiusMd),
                borderSide: BorderSide(color: g.lineStrong, width: 1.5),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(radiusMd),
                borderSide: BorderSide(color: g.focus, width: 2),
              ),
            ),
          ),
          const SizedBox(height: space3),
          Wrap(
            spacing: space2,
            runSpacing: space2,
            children: [
              for (final a in Area.values)
                _AreaChip(
                  label: areaLabel[a]!,
                  selected: _area == a,
                  onTap: () => setState(() => _area = _area == a ? null : a),
                ),
            ],
          ),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: space12),
              child: Column(
                children: [
                  Icon(Icons.search, size: 32, color: g.inkMuted),
                  const SizedBox(height: space3),
                  Text('No match', style: GpText.title.copyWith(color: g.ink)),
                  if (_q.trim().isNotEmpty) ...[
                    const SizedBox(height: space4),
                    GpButton(
                      'Create “${_q.trim()}”',
                      kind: BtnKind.secondary,
                      icon: Icons.add,
                      onPressed: () async {
                        final e = await showCreateExercise(context, _q.trim(), area: _area);
                        if (e != null && context.mounted) showGpSnack(context, '${e.name} added');
                      },
                    ),
                  ],
                ],
              ),
            )
          else if (browsing) ...[
            if (done.isNotEmpty) group('Done before', done),
            if (rest.isNotEmpty) group('All, A–Z', rest),
          ] else
            group('${_area == null ? 'Results' : areaLabel[_area]!} · ${shown.length}', [...done, ...rest]),
        ],
      ),
    );
  }
}

/// Body area chip: outlined, ink fill when selected (single select).
class _AreaChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _AreaChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final g = context.gp;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radiusSm),
        child: Container(
          constraints: const BoxConstraints(minHeight: tapMin, minWidth: tapMin),
          padding: const EdgeInsets.symmetric(horizontal: space3),
          decoration: BoxDecoration(
            color: selected ? g.ink : null,
            borderRadius: BorderRadius.circular(radiusSm),
            border: Border.all(color: g.ink, width: 1.5),
          ),
          // widthFactor keeps the chip its own width (a plain alignment would fill the row).
          child: Align(
            widthFactor: 1,
            child: Text(label, style: GpText.label.copyWith(color: selected ? g.bg : g.ink)),
          ),
        ),
      ),
    );
  }
}

/// Exercise detail, the same sheet everywhere: how-to, target, best set, the
/// last 5 sessions and the per-exercise settings row.
Future<void> showExerciseDetail(BuildContext context, String exerciseId) =>
    showGpSheet<void>(context, full: true, builder: (_) => _Detail(exerciseId));

class _Detail extends StatefulWidget {
  final String id;
  const _Detail(this.id);
  @override
  State<_Detail> createState() => _DetailState();
}

class _DetailState extends State<_Detail> {
  bool _editing = false;

  static const _kgSteps = [0.5, 1.0, 1.25, 2.0, 2.5, 5.0];
  static const _lbSteps = [1.0, 2.5, 5.0, 10.0];

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final g = context.gp;
    final e = st.exercise(widget.id);
    final u = st.units;
    final h = history(e.id, st.workouts);
    final body = GpText.body.copyWith(color: g.ink);

    Widget session(int i) {
      final (w, we) = h[i];
      final diff = i + 1 < h.length
          ? _cmp(_score(e, _top(e, we.logged)), _score(e, _top(e, h[i + 1].$2.logged)))
          : null;
      final mark = switch (diff) {
        null || < 0 => null,
        0 => Icon(Icons.drag_handle, size: 20, color: g.ink, semanticLabel: 'Same as the time before'),
        _ => Icon(Icons.arrow_upward, size: 20, color: g.ink, semanticLabel: 'Better than the time before'),
      };
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: tapGym),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: space4, vertical: space2),
          child: Row(
            children: [
              Expanded(
                child: Text(_dayLabel(st.today, w.localDate), style: GpText.bodyStrong.copyWith(color: g.ink)),
              ),
              const SizedBox(width: space2),
              Flexible(
                child: Text(
                  _sessionText(e, we, u),
                  textAlign: TextAlign.end,
                  style: GpText.numMd.copyWith(color: g.ink),
                ),
              ),
              SizedBox(
                width: space6,
                child: Align(alignment: Alignment.centerRight, child: mark),
              ),
            ],
          ),
        ),
      );
    }

    final weighted = e.type == SetType.weightReps;
    final bar = e.equipment == Equipment.barbell ? e.barKg : null;
    final settings = [
      'Rest ${formatSeconds(e.restSec)}',
      if (weighted) '+${formatWeight(e.increment, u)} $u',
      if (bar != null) 'Bar ${formatWeightWithUnit(bar, u)}',
    ].join(' · ');
    final steps = u == 'lb' ? _lbSteps : _kgSteps;
    final inc = toDisplay(e.increment, u);
    // Nearest listed step, so an odd value still moves to a neighbour.
    final k = [for (final x in steps) (x - inc).abs()].indexed.reduce((a, b) => b.$2 < a.$2 ? b : a).$1;
    final barStep = u == 'lb' ? 5.0 : 2.5;
    final barDisp = bar == null ? 0.0 : toDisplay(bar, u);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(space4, 0, space4, space6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Overline(equipmentLabel[e.equipment]!),
                      Text(e.name, style: GpText.title.copyWith(color: g.ink)),
                    ],
                  ),
                ),
                GpIconButton(Icons.close, label: 'Close', onPressed: () => Navigator.pop(context)),
              ],
            ),
            Center(child: FormPreview(e, size: 200)),
            const SizedBox(height: space3),
            if (e.cues.isNotEmpty) ...[
              const Overline('How to'),
              const SizedBox(height: space2),
              for (final (i, cue) in e.cues.take(3).indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: space2),
                  child: Text('${i + 1}. $cue', style: body),
                ),
              if (e.mistake != null)
                Text.rich(
                  TextSpan(
                    style: body,
                    children: [
                      const TextSpan(
                        text: 'Common mistake: ',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(text: e.mistake),
                    ],
                  ),
                ),
              if (musclesOf(e.id) case final ms when ms.isNotEmpty) ...[
                const SizedBox(height: space3),
                Semantics(
                  label: 'Works: ${ms.join(', ')}',
                  excludeSemantics: true,
                  child: Row(
                    children: [
                      FocusThumb(ms, size: 64),
                      const SizedBox(width: space3),
                      Expanded(
                        child: Wrap(
                          spacing: space2,
                          runSpacing: space2,
                          children: [
                            for (final m in ms)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: space2, vertical: space1),
                                decoration: BoxDecoration(
                                  border: Border.all(color: g.lineStrong, width: 1.5),
                                  borderRadius: BorderRadius.circular(radiusSm),
                                ),
                                child: Text(m, style: GpText.caption.copyWith(color: g.ink)),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
            if (e.type != SetType.timeDistance) ...[
              const SizedBox(height: space4),
              if (!_editing)
                Semantics(
                  button: true,
                  label: '$settings. Edit',
                  excludeSemantics: true,
                  child: InkWell(
                    onTap: () => setState(() => _editing = true),
                    borderRadius: BorderRadius.circular(radiusMd),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: tapMin),
                      padding: const EdgeInsets.symmetric(horizontal: space3, vertical: space2),
                      decoration: BoxDecoration(color: g.surface2, borderRadius: BorderRadius.circular(radiusMd)),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(settings, style: GpText.body.copyWith(color: g.ink)),
                          ),
                          Icon(Icons.edit_outlined, color: g.inkMuted, size: 20),
                        ],
                      ),
                    ),
                  ),
                )
              else ...[
                GpStepper(
                  value: formatSeconds(e.restSec),
                  unit: 'rest',
                  semantic: 'rest',
                  onMinus: e.restSec > 15 ? () => st.setOverride(e.id, restSec: e.restSec - 15) : null,
                  onPlus: e.restSec < 600 ? () => st.setOverride(e.id, restSec: e.restSec + 15) : null,
                ),
                if (weighted) ...[
                  const SizedBox(height: space2),
                  GpStepper(
                    value: '+${formatKg(inc)}',
                    unit: '$u step',
                    semantic: 'weight step',
                    onMinus: k > 0 ? () => st.setOverride(e.id, increment: steps[k - 1]) : null,
                    onPlus: k < steps.length - 1 ? () => st.setOverride(e.id, increment: steps[k + 1]) : null,
                  ),
                ],
                if (bar != null) ...[
                  const SizedBox(height: space2),
                  GpStepper(
                    value: formatWeight(bar, u),
                    unit: '$u bar',
                    semantic: 'bar weight',
                    onMinus: barDisp > barStep * 2
                        ? () => st.setOverride(e.id, barKg: fromDisplay(barDisp - barStep, u))
                        : null,
                    onPlus: barDisp < barStep * 13
                        ? () => st.setOverride(e.id, barKg: fromDisplay(barDisp + barStep, u))
                        : null,
                  ),
                ],
                Align(
                  alignment: Alignment.centerRight,
                  child: GpButton('Done', kind: BtnKind.ghost, onPressed: () => setState(() => _editing = false)),
                ),
              ],
            ],
            const SizedBox(height: space6),
            if (h.isEmpty) ...[
              Center(
                child: Text('Not done yet', style: GpText.titleSm.copyWith(color: g.ink)),
              ),
            ] else ...[
              // The last session's slot and plan, so this matches what the workout prefills.
              if (st.targetFor(e.id, slot: st.slotFor(h.first.$1, e.id), planId: h.first.$1.planId) case final t
                  when e.type != SetType.timeDistance) ...[
                const Overline('Next target'),
                Text(switch (e.type) {
                  SetType.weightReps => '${formatWeightWithUnit(t.weight ?? 0, u)} × ${t.reps}',
                  SetType.repsOnly => '${t.reps} reps',
                  _ => formatSeconds(t.seconds ?? 0),
                }, style: GpText.numMd.copyWith(color: g.ink)),
                const SizedBox(height: space4),
              ],
              const Overline('Best set'),
              Text(formatSet(e, _top(e, h.expand((x) => x.$2.logged)), u), style: GpText.numMd.copyWith(color: g.ink)),
              const SizedBox(height: space4),
              const Overline('Last sessions'),
              const SizedBox(height: space2),
              // Sheets are already surface, so the list sits on surface2.
              Container(
                decoration: BoxDecoration(color: g.surface2, borderRadius: BorderRadius.circular(radiusLg)),
                child: Column(
                  children: [
                    for (var i = 0; i < h.length && i < 5; i++) ...[
                      if (i > 0) Divider(height: 1, thickness: 1, color: g.line),
                      session(i),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
