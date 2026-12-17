import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../data/day.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../logic/schedule.dart';
import '../logic/targets.dart';
import '../logic/units.dart';
import '../main.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'exercise_picker.dart' show fmtSet;

/// Shows the Finish summary sheet over the workout. Returns true when the
/// workout was saved (the caller then pops the workout route), false on Keep going / back.
Future<bool> showFinishSheet(BuildContext context) async => await showGpSheet<bool>(context, builder: (_) => const _FinishSheet()) ?? false;

/// "3 × 8 @ 82.5 kg", "3 × 10", "3 × 10 + 10 kg", "3 × 0:45", "20:00".
String finishSetsLine(Exercise ex, List<LoggedSet> sets, [String units = 'kg']) {
  int minOf(int Function(LoggedSet) f) => sets.map(f).reduce((a, b) => a < b ? a : b);
  return switch (ex.type) {
    SetType.weightReps => '${sets.length} × ${minOf((s) => s.reps ?? 0)} @ ${wt(topWeight(sets), units)}',
    SetType.repsOnly => '${sets.length} × ${minOf((s) => s.reps ?? 0)}${(sets.first.weight ?? 0) > 0 ? ' + ${wt(sets.first.weight!, units)}' : ''}',
    SetType.hold => '${sets.length} × ${fmtSec(minOf((s) => s.seconds ?? 0))}',
    SetType.timeDistance => fmtSet(ex, sets.first, units),
  };
}

/// Today vs the last session of this exercise: (better, words). Null words = nothing to say.
(bool, String?) compareToLast(Exercise ex, List<LoggedSet> now, List<LoggedSet>? last) {
  if (last == null || last.isEmpty) return (false, 'First time');
  double top(List<LoggedSet> s, num Function(LoggedSet) f) => s.map((x) => f(x).toDouble()).reduce((a, b) => a > b ? a : b);
  int total(List<LoggedSet> s) => s.fold(0, (n, x) => n + (x.reps ?? 0));
  switch (ex.type) {
    case SetType.weightReps:
      final w = top(now, (s) => s.weight ?? 0), lw = top(last, (s) => s.weight ?? 0);
      if (w > lw) return (true, 'Heavier than before');
      if (w < lw) return (false, null);
      final d = total(now) - total(last);
      if (d > 0) return (true, d == 1 ? '1 more rep' : '$d more reps');
      return d == 0 ? (false, 'Same as before') : (false, null);
    case SetType.repsOnly:
      final d = total(now) - total(last);
      if (d > 0) return (true, d == 1 ? '1 more rep' : '$d more reps');
      return d == 0 ? (false, 'Same as before') : (false, null);
    case SetType.hold:
      final s = top(now, (x) => x.seconds ?? 0), ls = top(last, (x) => x.seconds ?? 0);
      if (s > ls) return (true, 'Longer than before');
      return s == ls ? (false, 'Same as before') : (false, null);
    case SetType.timeDistance:
      return (false, null);
  }
}

/// The "next time" words from the target the next session gets.
String? nextTimeWords(Exercise ex, List<LoggedSet> today, Target t, [String units = 'kg']) => switch (ex.type) {
  SetType.weightReps when (t.weight ?? 0) > topWeight(today) => 'next time ${wt(t.weight!, units)}',
  SetType.weightReps => t.up ? 'same weight, aim for +1 rep' : 'same weight next time',
  SetType.repsOnly => 'next time aim for ${t.reps}',
  SetType.hold => 'next time ${fmtSec(t.seconds ?? 0)}',
  SetType.timeDistance => null,
};

class _FinishSheet extends StatelessWidget {
  const _FinishSheet();

  /// The active workout as it will be once saved (for week count and next line).
  Workout _asSaved(AppState st, Workout w) => Workout(
    id: w.id,
    planId: w.planId,
    routineId: w.routineId,
    routineNameSnapshot: w.routineNameSnapshot,
    localDate: w.localDate,
    startedAt: w.startedAt,
    finishedAt: st.now,
    exercises: w.exercises,
    repeat: w.repeat,
  );

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final g = context.gp;
    final w = st.active;
    if (w == null) return const SizedBox();
    final done = [
      for (final e in w.exercises)
        if (e.logged.isNotEmpty) e,
    ];
    final open = [
      for (final e in w.exercises)
        if (!e.skipped && e.planned > e.logged.length) e,
    ];
    final unlogged = open.fold(0, (n, e) => n + e.planned - e.logged.length);
    final plan = st.plan(w.planId);

    final saved = _asSaved(st, w);
    final all = [...st.workouts, saved];
    // A workout belongs to the day it started, even if Finish is after midnight.
    final day = parseDay(w.localDate);
    String? weekLine, next;
    if (plan != null) {
      weekLine = '${plan.name} · ${weekCountLabel(plan, all, day, weekFirstDay: st.weekFirstDay)}';
      final after = Plan.fromJson(plan.toJson());
      advanceRotation(after, saved);
      final s = planStatus(after, all, day, weekFirstDay: st.weekFirstDay);
      // Counted from the start day, but "Today"/"Tomorrow" is said from the real today.
      next = nextLine(after, s, st.today, st.routines[after.nextRoutineId]!.name);
    }

    final bests = [
      for (final e in done)
        for (final s in e.logged)
          if (s.pr) '${st.exercise(e.exerciseId).name} ${fmtSet(st.exercise(e.exerciseId), s, st.units)}',
    ];
    final rows = [for (final e in done) (e, compareToLast(st.exercise(e.exerciseId), e.logged, _last(st, e.exerciseId, w.planId)))];
    final routine = st.routines[w.routineId];
    final kept = AppState.keptExercises(w);
    final changed = routine != null && !listEquals([for (final e in kept) e.exerciseId], [for (final e in routine.exercises) e.exerciseId]);
    final allSame = rows.isNotEmpty && rows.every((r) => r.$2.$2 == 'Same as before');
    final secs = st.now.difference(w.startedAt).inSeconds.clamp(0, 1 << 31);

    Widget stat(String v, String l) => Padding(
      padding: const EdgeInsets.only(right: s8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(v, style: GpText.numMd.copyWith(color: g.ink)),
          Text(l, style: GpText.caption.copyWith(color: g.inkMuted)),
        ],
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(s4, 0, s4, s4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (unlogged > 0) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(s3),
                    decoration: BoxDecoration(color: g.surface2, borderRadius: BorderRadius.circular(rMd)),
                    // Wrap: at large text "Keep going" drops below the line instead of overflowing.
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: s2,
                      runSpacing: s2,
                      children: [
                        Text(
                          '$unlogged ${unlogged == 1 ? 'set' : 'sets'} not logged'
                          '${open.length == 1 ? ' on ${st.exercise(open.first.exerciseId).name}' : ''}',
                          style: GpText.bodyStrong.copyWith(color: g.ink),
                        ),
                        GpButton('Keep going', kind: BtnKind.secondary, onPressed: () => Navigator.pop(context, false)),
                      ],
                    ),
                  ),
                  const SizedBox(height: s4),
                ],
                const Overline('Workout summary'),
                const SizedBox(height: s1),
                Text('${w.routineNameSnapshot} done', style: GpText.title.copyWith(color: g.ink)),
                const SizedBox(height: s3),
                Wrap(
                  runSpacing: s2,
                  children: [
                    stat(fmtSec(secs), 'time'),
                    stat('${done.length}', done.length == 1 ? 'exercise' : 'exercises'),
                    stat('${w.loggedSets}', w.loggedSets == 1 ? 'set' : 'sets'),
                  ],
                ),
                if (plan != null) ...[
                  const SizedBox(height: s4),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(s3),
                    decoration: BoxDecoration(color: g.surface2, borderRadius: BorderRadius.circular(rMd)),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(kitIcon(plan.kit), size: 20, color: g.ink),
                        const SizedBox(width: s2),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(weekLine!, style: GpText.bodyStrong.copyWith(color: g.ink)),
                              Text(next!, style: GpText.body.copyWith(color: g.ink)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: s4),
                if (bests.isNotEmpty) ...[
                  const Overline('New best'),
                  const SizedBox(height: s2),
                  for (final b in bests)
                    Padding(
                      padding: const EdgeInsets.only(bottom: s2),
                      child: Row(
                        children: [
                          const GpBadge('PR', pr: true, icon: Icons.emoji_events_outlined),
                          const SizedBox(width: s2),
                          Expanded(
                            child: Text(b, style: GpText.bodyStrong.copyWith(color: g.ink)),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: s2),
                ] else if (rows.isNotEmpty) ...[
                  Text(
                    allSame ? 'No new bests today. Same as last time on every move.' : 'No new bests today.',
                    style: GpText.body.copyWith(color: g.ink),
                  ),
                  const SizedBox(height: s4),
                ],
                if (rows.isNotEmpty)
                  Container(
                    decoration: BoxDecoration(color: g.surface2, borderRadius: BorderRadius.circular(rMd)),
                    child: Column(
                      children: [
                        for (final (i, (e, (up, words))) in rows.indexed) ...[
                          if (i > 0) Divider(height: 1, color: g.line),
                          _ExerciseRow(
                            name: st.exercise(e.exerciseId).name,
                            sub: [
                              finishSetsLine(st.exercise(e.exerciseId), e.logged, st.units),
                              ?words,
                              ?nextTimeWords(
                                st.exercise(e.exerciseId),
                                e.logged,
                                target(st.exercise(e.exerciseId), st.slotFor(w, e.exerciseId), all, planId: w.planId, units: st.units),
                                st.units,
                              ),
                            ].join(' · '),
                            up: up,
                            same: words != null && words != 'First time' && !up,
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(s4, 0, s4, s4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GpButton(
                'Save workout',
                xl: true,
                onPressed: () {
                  st.finishActive();
                  Navigator.pop(context, true);
                },
              ),
              if (changed) ...[
                const SizedBox(height: s2),
                GpButton(
                  'Update routine',
                  kind: BtnKind.secondary,
                  block: true,
                  onPressed: w.counts
                      ? () {
                          if (st.finishActive() != null) st.updateRoutine(routine, kept);
                          Navigator.pop(context, true);
                        }
                      : null,
                ),
              ],
              if (w.planId == null) ...[
                const SizedBox(height: s2),
                GpButton(
                  'Save as routine',
                  kind: BtnKind.secondary,
                  block: true,
                  onPressed: w.counts
                      ? () async {
                          if (await saveAsRoutineFlow(context, st, st.finishActive) && context.mounted) Navigator.pop(context, true);
                        }
                      : null,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// The last session's sets the target is based on (same plan, else global).
  List<LoggedSet>? _last(AppState st, String exerciseId, String? planId) {
    final h = history(exerciseId, st.workouts);
    return (h.where((x) => planId != null && x.$1.planId == planId).firstOrNull ?? h.firstOrNull)?.$2.logged;
  }
}

/// Save as routine (Finish and Session detail): picks a plan on the "Add to"
/// sheet (skipped with no plans: "My routines") and saves the workout from
/// [workout] there. A past workout that has a plan keeps counting in it.
/// Returns false when the sheet was closed.
Future<bool> saveAsRoutineFlow(BuildContext context, AppState st, Workout? Function() workout) async {
  Plan? plan;
  String? newName;
  var when = When.inOrder;
  var days = 0, everyN = 2;
  if (st.plans.isEmpty) {
    newName = 'My routines';
  } else {
    final pick = await showGpSheet<_AddTo>(context, builder: (_) => const _AddToSheet());
    if (pick == null || !context.mounted) return false;
    (plan, newName) = (pick.plan, pick.name);
    when = pick.when;
    days = pick.days;
    everyN = pick.everyN;
  }
  final w = workout();
  if (w != null) {
    final p = plan ?? st.createPlan(newName!);
    if (plan == null && when != When.inOrder) st.setWhen(p, when, days: days, everyN: everyN);
    st.saveAsRoutine(w, p, '${p.name} routine ${p.routineIds.length + 1}', claim: w.planId == null || st.plan(w.planId) == null);
  }
  return true;
}

class _ExerciseRow extends StatelessWidget {
  final String name, sub;
  final bool up, same;
  const _ExerciseRow({required this.name, required this.sub, required this.up, required this.same});

  @override
  Widget build(BuildContext context) {
    final g = context.gp;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: s3, vertical: s2),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: GpText.bodyStrong.copyWith(color: g.ink)),
                Text(sub, style: GpText.caption.copyWith(color: g.inkMuted)),
              ],
            ),
          ),
          // The icon's label carries the comparison for screen readers.
          if (up) Icon(Icons.arrow_upward, color: g.ink, semanticLabel: 'Better than last time'),
          if (same) Icon(Icons.drag_handle, color: g.ink, semanticLabel: 'Same as last time'),
        ],
      ),
    );
  }
}

typedef _AddTo = ({Plan? plan, String? name, When when, int days, int everyN});

/// "Add it to which plan?": pops a picked plan, or a new plan's name and When.
class _AddToSheet extends StatefulWidget {
  const _AddToSheet();
  @override
  State<_AddToSheet> createState() => _AddToSheetState();
}

class _AddToSheetState extends State<_AddToSheet> {
  Plan? _plan;
  bool _new = false;
  final _name = TextEditingController();
  When _when = When.inOrder;
  int _days = 0, _everyN = 2;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final g = context.gp;
    final ready = _plan != null || (_new && _name.text.trim().isNotEmpty && (_when != When.setDays || _days != 0));

    Widget row({required bool selected, required IconData icon, required String title, required String sub, required VoidCallback onTap}) =>
        Semantics(
          inMutuallyExclusiveGroup: true,
          checked: selected,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: tapGym),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: s3, vertical: s2),
                child: Row(
                  children: [
                    Icon(selected ? Icons.radio_button_checked : Icons.radio_button_unchecked, color: g.ink),
                    const SizedBox(width: s3),
                    Icon(icon, color: g.ink, size: 20),
                    const SizedBox(width: s3),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: GpText.bodyStrong.copyWith(color: g.ink)),
                          Text(sub, style: GpText.caption.copyWith(color: g.inkMuted)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(s4, 0, s4, s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Overline('Save as routine'),
                      Text('Add it to which plan?', style: GpText.title.copyWith(color: g.ink)),
                    ],
                  ),
                ),
                GpIconButton(Icons.close, label: 'Close', onPressed: () => Navigator.pop(context)),
              ],
            ),
            const SizedBox(height: s3),
            Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: g.surface2, borderRadius: BorderRadius.circular(rMd)),
              child: Column(
                children: [
                  for (final p in st.plans) ...[
                    row(
                      selected: _plan == p,
                      icon: kitIcon(p.kit),
                      title: p.name,
                      sub: 'It’ll come after ${st.routines[p.routineIds.last]!.name}',
                      onTap: () => setState(() {
                        _plan = p;
                        _new = false;
                      }),
                    ),
                    Divider(height: 1, color: g.line),
                  ],
                  row(
                    selected: _new,
                    icon: Icons.add,
                    title: 'New plan…',
                    sub: 'Name it and pick when',
                    onTap: () => setState(() {
                      _plan = null;
                      _new = true;
                    }),
                  ),
                  if (_new)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(s3, 0, s3, s3),
                      child: TextField(
                        controller: _name,
                        autofocus: true,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(labelText: 'Plan name'),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  if (_new)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(s3, 0, s3, s3),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Overline('When'),
                          const SizedBox(height: s2),
                          _toggles({for (final w in When.values) w: _whenLabels[w]!}, (w) => w == _when, (w) => setState(() => _when = w)),
                          if (_when == When.setDays) ...[
                            const SizedBox(height: s2),
                            _toggles(
                              {for (var k = 0; k < 7; k++) (st.weekFirstDay + k) % 7: weekdayShort[(st.weekFirstDay + k) % 7]},
                              (i) => _days & (1 << i) != 0,
                              (i) => setState(() => _days ^= 1 << i),
                            ),
                          ],
                          if (_when == When.everyN) ...[
                            const SizedBox(height: s2),
                            GpStepper(
                              value: '$_everyN',
                              unit: _everyN == 1 ? 'day' : 'days',
                              semantic: 'days between workouts',
                              onMinus: _everyN > 1 ? () => setState(() => _everyN--) : null,
                              onPlus: _everyN < 7 ? () => setState(() => _everyN++) : null,
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: s4),
            GpButton(
              'Save routine',
              xl: true,
              onPressed: ready
                  ? () => Navigator.pop<_AddTo>(context, (
                      plan: _plan,
                      name: _plan == null ? _name.text.trim() : null,
                      when: _when,
                      days: _days,
                      everyN: _everyN,
                    ))
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  static const _whenLabels = {When.inOrder: 'In order', When.setDays: 'On set days', When.everyN: 'Every few days'};

  /// A row of 48dp toggles; selected = ink fill.
  Widget _toggles<T>(Map<T, String> items, bool Function(T) on, ValueChanged<T> tap) {
    final g = context.gp;
    return Wrap(
      spacing: s1,
      runSpacing: s1,
      children: [
        for (final MapEntry(:key, :value) in items.entries)
          Semantics(
            button: true,
            selected: on(key),
            child: Material(
              color: on(key) ? g.ink : g.surface,
              borderRadius: BorderRadius.circular(rSm),
              child: InkWell(
                onTap: () => tap(key),
                borderRadius: BorderRadius.circular(rSm),
                child: Container(
                  constraints: const BoxConstraints(minHeight: tapMin, minWidth: tapMin),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: s3),
                  // A check mark too, so selection is never fill colour alone.
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (on(key)) ...[Icon(Icons.check, size: 18, color: g.bg), const SizedBox(width: s1)],
                    Flexible(child: Text(value, style: GpText.label.copyWith(color: on(key) ? g.bg : g.ink))),
                  ]),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
