import 'package:material_ui/material_ui.dart';

import '../data/day.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../logic/targets.dart';
import '../logic/units.dart';
import '../main.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'exercise_picker.dart' show formatSet;
import 'exercises.dart' show showExerciseDetail;
import 'finish.dart' show saveAsRoutineFlow;
import 'settings.dart';
import 'shell.dart' show openWorkout;
import 'workout.dart' show showKeypad;

/// "Gym · " only when 2+ plans exist (Session detail always shows the plan).
String? _planName(AppState st, Workout w) => st.plan(w.planId)?.name ?? w.planNameSnapshot;

int _minutes(Workout w) =>
    ((w.finishedAt ?? w.startedAt).difference(w.startedAt).inSeconds / 60).round().clamp(1, 1 << 20);

/// "Today", "Wed" (within the last 6 days) or "Fri 4 Dec".
String historyDay(DateTime day, DateTime today) {
  final gap = daysBetween(day, today);
  if (gap <= 0) return 'Today';
  if (gap < 7) return weekdayShort[weekdayIndex(day)];
  return longDay(day);
}

/// "This week", "Last week" or "Week of 7 Dec".
String historyWeek(DateTime start, DateTime thisWeek) {
  if (start == thisWeek) return 'This week';
  if (start == addDays(thisWeek, -7)) return 'Last week';
  return 'Week of ${start.day} ${monthShort[start.month - 1]}';
}

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final g = context.gp;
    final ws = [...st.workouts]..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    final thisWeek = weekStart(st.today, st.weekFirstDay);
    final weeks = <DateTime, List<Workout>>{};
    for (final w in ws) {
      weeks.putIfAbsent(weekStart(parseDay(w.localDate), st.weekFirstDay), () => []).add(w);
    }
    final tag = st.plans.length >= 2;

    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(space4, space2, space2, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text('HISTORY', style: GpText.titleLg.copyWith(color: g.ink)),
                ),
                GpIconButton(Icons.settings_outlined, label: 'Settings', onPressed: () => openSettings(context)),
              ],
            ),
          ),
          Expanded(
            child: ws.isEmpty
                ? const _Empty()
                : ListView(
                    padding: const EdgeInsets.fromLTRB(space4, 0, space4, space6),
                    children: [
                      for (final MapEntry(key: start, value: list) in weeks.entries) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(0, space3, 0, space2),
                          child: Overline(
                            '${historyWeek(start, thisWeek)} · ${list.length} ${list.length == 1 ? 'workout' : 'workouts'}',
                          ),
                        ),
                        GpCard(
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: [
                              for (final (i, w) in list.indexed) ...[
                                if (i > 0) Divider(height: 1, color: g.line),
                                _Row(w: w, tag: tag),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final Workout w;
  final bool tag;
  const _Row({required this.w, required this.tag});

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final g = context.gp;
    final plan = tag ? _planName(st, w) : null;
    final pr = w.exercises.any((e) => e.logged.any((s) => s.pr));
    return InkWell(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SessionScreen(workout: w))),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: tapGym),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(space4, space2, space2, space2),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(w.routineNameSnapshot, style: GpText.bodyStrong.copyWith(color: g.ink)),
                    Text(
                      [?plan, historyDay(parseDay(w.localDate), st.today), '${_minutes(w)} min'].join(' · '),
                      style: GpText.caption.copyWith(color: g.inkMuted),
                    ),
                  ],
                ),
              ),
              if (pr) const GpBadge('PR', pr: true, icon: Icons.emoji_events_outlined),
              Icon(Icons.chevron_right, color: g.ink),
            ],
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final g = context.gp;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(space6, space12, space6, space6),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: g.surface2, shape: BoxShape.circle),
            child: Icon(Icons.fitness_center, color: g.inkMuted),
          ),
          const SizedBox(height: space4),
          Text(
            'No workouts yet',
            style: GpText.title.copyWith(color: g.ink),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: space4),
          GpButton(
            'Go to Train',
            block: true,
            onPressed: () {
              // The shell owns the tab index; select Train through its NavigationBar.
              final nav = context.findAncestorWidgetOfExactType<Scaffold>()?.bottomNavigationBar;
              if (nav is NavigationBar) nav.onDestinationSelected?.call(0);
            },
          ),
        ],
      ),
    );
  }
}

/// One finished workout: every set, editable in place.
class SessionScreen extends StatefulWidget {
  final Workout workout;
  const SessionScreen({super.key, required this.workout});

  @override
  State<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends State<SessionScreen> {
  LoggedSet? _editing;

  Future<void> _repeat(AppState st) async {
    final w = widget.workout;
    final routine = st.routines[w.routineId];
    st.startWorkout(plan: routine == null ? null : st.plan(w.planId), routine: routine, repeat: true);
    if (routine == null) st.addExercises([for (final e in w.exercises) e.exerciseId]);
    await openWorkout(context);
  }

  void _delete(AppState st) {
    final w = st.deleteWorkout(widget.workout);
    showGpSnack(context, 'Workout deleted', action: 'Undo', onAction: () => st.restoreWorkout(w));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final g = context.gp;
    final w = widget.workout;
    final bests = w.exercises.fold(0, (n, e) => n + e.logged.where((s) => s.pr).length);
    final meta = [
      ?_planName(st, w),
      historyDay(parseDay(w.localDate), st.today),
      '${_minutes(w)} min',
      '${w.loggedSets} ${w.loggedSets == 1 ? 'set' : 'sets'}',
      if (bests > 0) '$bests new ${bests == 1 ? 'best' : 'bests'}',
    ].join(' · ');

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(space1, space2, space1, 0),
              child: Row(
                children: [
                  GpIconButton(Icons.arrow_back, label: 'Back', onPressed: () => Navigator.pop(context)),
                  const SizedBox(width: space2),
                  Expanded(
                    child: Text(w.routineNameSnapshot.toUpperCase(), style: GpText.titleLg.copyWith(color: g.ink)),
                  ),
                  PopupMenuButton<int>(
                    tooltip: 'More',
                    icon: Icon(Icons.more_vert, color: g.ink),
                    onSelected: (v) async {
                      if (v == 0) return _delete(st);
                      if (await saveAsRoutineFlow(context, st, () => w) && context.mounted)
                        showGpSnack(context, 'Saved as a routine');
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: 1, child: Text('Save as routine')),
                      const PopupMenuItem(value: 0, child: Text('Delete workout')),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(space4, space1, space4, space4),
                children: [
                  Text(meta, style: GpText.body.copyWith(color: g.inkMuted)),
                  for (final e in w.exercises)
                    if (e.logged.isNotEmpty) ...[
                      const SizedBox(height: space4),
                      GpCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Name opens the Exercise detail sheet.
                            Semantics(
                              button: true,
                              child: InkWell(
                                onTap: () => showExerciseDetail(context, e.exerciseId),
                                borderRadius: BorderRadius.circular(radiusSm),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(minHeight: tapMin),
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      st.exercise(e.exerciseId).name,
                                      style: GpText.titleSm.copyWith(color: g.ink),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            for (final (i, s) in e.logged.indexed) ...[
                              const SizedBox(height: space2),
                              _SetRow(
                                ex: st.exercise(e.exerciseId),
                                s: s,
                                n: i + 1,
                                editing: _editing == s,
                                onTap: () => setState(() => _editing = _editing == s ? null : s),
                              ),
                              if (_editing == s) ...[
                                const SizedBox(height: space2),
                                _SetEditor(
                                  w: w,
                                  e: e,
                                  s: s,
                                  onClose: () => setState(() => _editing = null),
                                  onDeleteWorkout: () => _delete(st),
                                ),
                              ],
                            ],
                          ],
                        ),
                      ),
                    ],
                ],
              ),
            ),
            if (st.active == null)
              Padding(
                padding: const EdgeInsets.all(space4),
                child: GpButton('Repeat this workout', xl: true, onPressed: () => _repeat(st)),
              ),
          ],
        ),
      ),
    );
  }
}

class _SetRow extends StatelessWidget {
  final Exercise ex;
  final LoggedSet s;
  final int n;
  final bool editing;
  final VoidCallback onTap;
  const _SetRow({required this.ex, required this.s, required this.n, required this.editing, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final g = context.gp;
    return Semantics(
      button: true,
      selected: editing,
      label: 'Set $n, ${formatSet(ex, s, AppScope.of(context).units)}${s.pr ? ', new best' : ''}. Edit',
      excludeSemantics: true,
      child: Material(
        color: g.doneSoft,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSm),
          side: editing ? BorderSide(color: g.ink, width: 2) : BorderSide.none,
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
                  // minWidth, not width: at 200% text "10" must not split in two.
                  Container(
                    constraints: const BoxConstraints(minWidth: 28),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: Text(
                      '$n',
                      textAlign: TextAlign.center,
                      style: GpText.numMd.copyWith(color: g.ink, fontSize: 18),
                    ),
                  ),
                  const SizedBox(width: space3),
                  Expanded(
                    child: Text(
                      formatSet(ex, s, AppScope.of(context).units),
                      style: GpText.numMd.copyWith(color: g.ink),
                    ),
                  ),
                  if (s.pr) ...[
                    const GpBadge('PR', pr: true, icon: Icons.emoji_events_outlined),
                    const SizedBox(width: space2),
                  ],
                  Icon(Icons.check, color: g.done),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Under the row of the set being changed: steppers, Delete set, Done.
class _SetEditor extends StatelessWidget {
  final Workout w;
  final WorkoutExercise e;
  final LoggedSet s;
  final VoidCallback onClose;

  /// Deleting the last set deletes the workout (a 0-set workout never stays).
  final VoidCallback onDeleteWorkout;
  const _SetEditor({
    required this.w,
    required this.e,
    required this.s,
    required this.onClose,
    required this.onDeleteWorkout,
  });

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final ex = st.exercise(e.exerciseId);
    void edit({double? weight, int? reps, int? seconds}) =>
        st.editSet(e, s, weight: weight, reps: reps, seconds: seconds, inWorkout: w);
    final weightKg = s.weight ?? 0, reps = s.reps ?? 0, secs = s.seconds ?? 0;
    final secStep = ex.type == SetType.hold ? ex.increment.round() : 30;
    final u = st.units;
    // Same rules as the workout: never below the bar; reps-only adds weight in plain steps.
    final minKg = ex.type == SetType.weightReps && ex.equipment == Equipment.barbell ? ex.barKg ?? 0 : 0.0;
    final inc = ex.type == SetType.weightReps ? ex.increment : fromDisplay(u == 'lb' ? 5 : 2.5, u);
    Widget repsStepper() => GpStepper(
      value: '$reps',
      unit: 'reps',
      semantic: 'reps',
      onMinus: reps > 1 ? () => edit(reps: reps - 1) : null,
      onPlus: () => edit(reps: reps + 1),
      onTapValue: () async {
        final v = await showKeypad(context, 'Reps', reps.toDouble(), 'reps');
        if (v != null) edit(reps: v.round().clamp(1, 999));
      },
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ex.type == SetType.weightReps || ex.type == SetType.repsOnly) ...[
          if (ex.type == SetType.repsOnly) ...[repsStepper(), const SizedBox(height: space2)],
          GpStepper(
            value: formatWeight(weightKg, u),
            unit: ex.type == SetType.repsOnly
                ? '+ $u (optional)'
                : (ex.equipment == Equipment.dumbbell ? '$u per hand' : u),
            semantic: 'weight',
            onMinus: weightKg > minKg ? () => edit(weight: stepWeight(weightKg, -1, inc, u, minKg: minKg)) : null,
            onPlus: () => edit(weight: stepWeight(weightKg, 1, inc, u)),
            onTapValue: () async {
              final v = await showKeypad(context, 'Weight', toDisplay(weightKg, u), u, decimal: true);
              if (v != null) edit(weight: fromDisplay(v, u).clamp(minKg, 999.0));
            },
          ),
          const SizedBox(height: space2),
        ],
        if (ex.type == SetType.weightReps) repsStepper(),
        if (ex.type == SetType.hold || ex.type == SetType.timeDistance)
          GpStepper(
            value: formatSeconds(secs),
            unit: 'min:sec',
            semantic: 'time',
            onMinus: secs > secStep ? () => edit(seconds: secs - secStep) : null,
            onPlus: () => edit(seconds: secs + secStep),
            onTapValue: () async {
              final v = await showKeypad(context, 'Seconds', secs.toDouble(), 's');
              if (v != null) edit(seconds: v.round().clamp(1, 24 * 3600));
            },
          ),
        const SizedBox(height: space2),
        // Wrap: at large text Done drops below Delete set instead of overflowing.
        Wrap(
          spacing: space2,
          runSpacing: space2,
          children: [
            GpButton(
              'Delete set',
              kind: BtnKind.dangerGhost,
              icon: Icons.delete_outline,
              onPressed: () {
                onClose();
                if (w.loggedSets == 1) return onDeleteWorkout();
                st.deleteSet(e, s, inWorkout: w);
              },
            ),
            GpButton('Done', kind: BtnKind.ghost, onPressed: onClose),
          ],
        ),
      ],
    );
  }
}
