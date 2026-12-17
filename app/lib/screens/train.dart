import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/day.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../logic/schedule.dart';
import '../main.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'add_plan.dart';
import 'build_plan.dart';
import 'exercise_picker.dart' show fmtSet;
import 'plan_editor.dart';
import 'plan_sheet.dart';
import '../platform/notifications.dart';
import 'settings.dart';
import 'shell.dart';
import 'workout.dart' show checkRestAlert, confirmDeleteWorkout, resumeMeta;

class TrainScreen extends StatelessWidget {
  const TrainScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final g = context.gp;
    final active = st.active != null;
    final statuses = {for (final p in st.plans) p: st.status(p)};
    final today = [for (final p in st.plans) if (statuses[p]!.state != PlanState.comingUp) p];
    final coming = [for (final p in st.plans) if (statuses[p]!.state == PlanState.comingUp) p];
    final restDay = today.isEmpty;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(s4, s2, s4, s6),
        children: [
          Row(children: [
            Expanded(child: Text('TRAIN', style: GpText.titleLg.copyWith(color: g.ink))),
            GpIconButton(Icons.settings_outlined, label: 'Settings', onPressed: () => openSettings(context)),
          ]),
          const SizedBox(height: s2),
          if (active) ...[const _ResumeCard(), const SizedBox(height: s6)],
          if (st.plans.isEmpty)
            _Empty(active: active)
          else ...[
            Overline('Today · ${longDay(st.today)}${restDay ? ' · Rest day' : ''}'),
            const SizedBox(height: s3),
            for (final p in today) ...[_TodayCard(plan: p, status: statuses[p]!), const SizedBox(height: s3)],
            if (restDay) ...[
              Text('Nothing planned today. Rest, or start one early.', style: GpText.body.copyWith(color: g.ink)),
              const SizedBox(height: s3),
            ],
            if (coming.isNotEmpty) ...[
              if (!restDay) const SizedBox(height: s3),
              const Overline('Coming up'),
              const SizedBox(height: s3),
              for (final p in coming) ...[_ComingCard(plan: p, status: statuses[p]!), const SizedBox(height: s3)],
            ],
            // While a workout runs there is no footer: its Starts are hidden anyway.
            if (!active) ...[
              const SizedBox(height: s3),
              Row(children: [
                Expanded(
                    child: GpButton('Free workout',
                        kind: BtnKind.secondary, block: true, onPressed: () => _startFree(context))),
                const SizedBox(width: s3),
                Expanded(
                  child: GpButton('Add a plan',
                      kind: BtnKind.ghost, icon: Icons.add, block: true, onPressed: () => openAddPlan(context)),
                ),
              ]),
            ],
          ],
        ],
      ),
    );
  }
}

void _startFree(BuildContext context) {
  AppScope.read(context).startWorkout();
  openWorkout(context);
}

void _start(BuildContext context, Plan p, Routine r) {
  AppScope.read(context).startWorkout(plan: p, routine: r);
  openWorkout(context);
}

String _exerciseNames(AppState st, Routine r) => r.exercises.map((e) => st.exercise(e.exerciseId).name).join(' · ');

String _meta(AppState st, Routine r) {
  final n = r.exercises.length;
  return '$n exercise${n == 1 ? '' : 's'} · about ${st.estimateMinutes(r)} min';
}


class _ResumeCard extends StatefulWidget {
  const _ResumeCard();
  @override
  State<_ResumeCard> createState() => _ResumeCardState();
}

class _ResumeCardState extends State<_ResumeCard> {
  late final Timer _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final g = context.gp;
    final w = st.active!;
    checkRestAlert(st, w);
    return GpCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Overline('${w.planNameSnapshot ?? 'Free workout'} · in progress')),
          const GpBadge('Live', pr: true),
        ]),
        const SizedBox(height: s2),
        Text(w.routineNameSnapshot, style: GpText.title.copyWith(color: g.ink)),
        const SizedBox(height: s1),
        Text(resumeMeta(w), style: GpText.body.copyWith(color: g.inkMuted)),
        const SizedBox(height: s4),
        GpButton('Resume', icon: Icons.play_arrow_outlined, block: true, onPressed: () => openWorkout(context)),
        const SizedBox(height: s2),
        GpButton('Discard workout', kind: BtnKind.dangerGhost, block: true, onPressed: () async {
          final ok = await confirmDeleteWorkout(context);
          if (!ok || !context.mounted) return;
          reminderSync.cancelRest();
          reminderSync.cancelOngoing();
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          AppScope.read(context).dropActive();
        }),
      ]),
    );
  }
}

class _Empty extends StatelessWidget {
  final bool active;
  const _Empty({required this.active});

  @override
  Widget build(BuildContext context) {
    final g = context.gp;
    return Padding(
      padding: const EdgeInsets.only(top: s8),
      child: Column(children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(color: g.surface2, shape: BoxShape.circle),
          child: Icon(Icons.fitness_center, color: g.inkMuted, semanticLabel: 'Gym Pal'),
        ),
        const SizedBox(height: s4),
        Text('No plan yet', style: GpText.title.copyWith(color: g.ink), textAlign: TextAlign.center),
        const SizedBox(height: s2),
        Text('Answer a few questions and get a plan made for you, or make your own.',
            style: GpText.body.copyWith(color: g.inkMuted), textAlign: TextAlign.center),
        const SizedBox(height: s4),
        GpButton('Build a plan', block: true, onPressed: () => openBuildPlan(context)),
        const SizedBox(height: s3),
        GpButton('Make my own', kind: BtnKind.secondary, block: true, onPressed: () => openPlanEditor(context)),
        const SizedBox(height: s3),
        GpButton('Pick a starter plan', kind: BtnKind.ghost, block: true, onPressed: () => openAddPlan(context)),
        if (!active) GpButton('Free workout', kind: BtnKind.ghost, block: true, onPressed: () => _startFree(context)),
      ]),
    );
  }
}

/// Tappable plan line: kit icon, name, rule, chevron. Opens the Plan sheet.
class _PlanLine extends StatelessWidget {
  final Plan plan;
  final bool small;
  const _PlanLine({required this.plan, this.small = false});

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final g = context.gp;
    final rule = ruleLabel(plan, weekFirstDay: st.weekFirstDay);
    return Semantics(
      button: true,
      label: '${plan.name}, $rule. Edit plan',
      excludeSemantics: true,
      child: InkWell(
        onTap: () => openPlanSheet(context, plan),
        borderRadius: BorderRadius.circular(rSm),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: small ? tapMin : tapGym),
          child: Row(children: [
            Icon(kitIcon(plan.kit), size: small ? 18 : 24, color: g.ink),
            const SizedBox(width: s3),
            Expanded(
              child: small
                  ? Text('${plan.name} · $rule', style: GpText.caption.copyWith(color: g.ink, fontWeight: FontWeight.w600))
                  : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(plan.name, style: GpText.titleSm.copyWith(color: g.ink)),
                      Text(rule, style: GpText.caption.copyWith(color: g.ink)),
                    ]),
            ),
            Icon(Icons.chevron_right, size: small ? 20 : 28, color: g.ink),
          ]),
        ),
      ),
    );
  }
}

class _TodayCard extends StatelessWidget {
  final Plan plan;
  final PlanStatus status;
  const _TodayCard({required this.plan, required this.status});

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final g = context.gp;
    final r = st.nextRoutine(plan);
    final done = status.state == PlanState.doneToday ? st.doneTodayWorkout(plan) : null;
    final active = st.active != null;

    List<Widget> body;
    if (status.state == PlanState.doneToday) {
      final mins = done?.finishedAt == null ? null : done!.finishedAt!.difference(done.startedAt).inMinutes.clamp(1, 999);
      final prs = [
        for (final e in done?.exercises ?? const <WorkoutExercise>[])
          for (final s in e.logged)
            if (s.pr) (st.exercise(e.exerciseId), s)
      ];
      body = [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(s1),
            decoration: BoxDecoration(color: g.doneSoft, shape: BoxShape.circle),
            child: Icon(Icons.check, size: 18, color: g.done),
          ),
          const SizedBox(width: s2),
          Expanded(
            child: Text('${done?.routineNameSnapshot ?? 'Workout'} done${mins == null ? '' : ' · $mins min'}',
                style: GpText.title.copyWith(color: g.ink)),
          ),
        ]),
        if (prs.isNotEmpty) ...[
          const SizedBox(height: s2),
          Text(
              '${prs.length} new best${prs.length == 1 ? '' : 's'}: ${prs.first.$1.name} ${fmtSet(prs.first.$1, prs.first.$2, st.units)}',
              style: GpText.body.copyWith(color: g.ink)),
        ],
        const SizedBox(height: s2),
        Text(st.nextLineFor(plan), style: GpText.body.copyWith(color: g.inkMuted)),
      ];
    } else {
      body = [
        Text(r.name, style: GpText.title.copyWith(color: g.ink)),
        const SizedBox(height: s2),
        Text(_exerciseNames(st, r),
            maxLines: 2, overflow: TextOverflow.ellipsis, style: GpText.body.copyWith(color: g.inkMuted)),
        const SizedBox(height: s2),
        // Wrap: at large text "Pick another" drops below the meta line instead of overflowing.
        Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(_meta(st, r), style: GpText.caption.copyWith(color: g.ink)),
          if (!active && plan.routineIds.length > 1)
            GpButton('Pick another', kind: BtnKind.ghost, onPressed: () => _showRoutinePicker(context, plan)),
        ]),
        if (!active) ...[
          const SizedBox(height: s3),
          GpButton('Start ${r.name}', icon: Icons.play_arrow_outlined, block: true, onPressed: () => _start(context, plan, r)),
        ],
      ];
    }

    return GpCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _PlanLine(plan: plan),
        Divider(height: s6, color: g.line),
        ...body,
      ]),
    );
  }
}

class _ComingCard extends StatelessWidget {
  final Plan plan;
  final PlanStatus status;
  const _ComingCard({required this.plan, required this.status});

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final g = context.gp;
    final r = st.nextRoutine(plan);
    return GpCard(
      outline: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _PlanLine(plan: plan, small: true),
        const SizedBox(height: s2),
        Builder(builder: (context) {
          final info = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${r.name} · ${whenLabel(plan, status, st.today)}', style: GpText.titleSm.copyWith(color: g.ink)),
            Text(_meta(st, r), style: GpText.caption.copyWith(color: g.ink)),
          ]);
          if (st.active != null) return info;
          final start = GpButton('Start early', kind: BtnKind.secondary, onPressed: () => _start(context, plan, r));
          // At large text the button gets its own line so the title is not squeezed.
          if (MediaQuery.textScalerOf(context).scale(1) > 1.5) {
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [info, const SizedBox(height: s2), start]);
          }
          return Row(children: [Expanded(child: info), const SizedBox(width: s3), start]);
        }),
      ]),
    );
  }
}

/// "last Fri" within the past week, else "last 3 Dec"; "not done yet" if never done.
@visibleForTesting
String lastLabel(AppState st, Routine r) {
  final ds = [for (final w in st.workouts) if (w.routineId == r.id && w.counts) parseDay(w.localDate)];
  if (ds.isEmpty) return 'not done yet';
  final d = ds.reduce((a, b) => a.isAfter(b) ? a : b);
  final gap = daysBetween(d, st.today);
  if (gap <= 0) return 'last today';
  if (gap < 7) return 'last ${weekdayShort[weekdayIndex(d)]}';
  return 'last ${d.day} ${monthShort[d.month - 1]}';
}

Future<void> _showRoutinePicker(BuildContext context, Plan plan) async {
  final st = AppScope.read(context);
  final label = whenLabel(plan, st.status(plan), st.today);
  // Keep weekday names capitalised ("Next Sun"), lower the rest ("Next today").
  final when = weekdayShort.contains(label) ? label : label[0].toLowerCase() + label.substring(1);
  final next = st.nextRoutine(plan);
  final picked = await showGpSheet<Routine>(context, builder: (c) {
    final g = c.gp;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(s4, 0, s4, s6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Overline('${plan.name} · Next $when'),
              Text('Pick a routine', style: GpText.title.copyWith(color: g.ink)),
            ]),
          ),
          GpIconButton(Icons.close, label: 'Close', onPressed: () => Navigator.pop(c)),
        ]),
        const SizedBox(height: s3),
        Text('Just for today. ${next.name} stays next.', style: GpText.body.copyWith(color: g.ink)),
        const SizedBox(height: s3),
        Container(
          decoration: BoxDecoration(color: g.surface2, borderRadius: BorderRadius.circular(rMd)),
          child: Column(children: [
            for (final r in st.routinesOf(plan))
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: s4, vertical: s2),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Wrap(spacing: s2, crossAxisAlignment: WrapCrossAlignment.center, children: [
                        Text(r.name, style: GpText.bodyStrong.copyWith(color: g.ink)),
                        if (r.id == next.id) const GpBadge('Next'),
                      ]),
                      Text('${r.exercises.length} exercises · ${lastLabel(st, r)}',
                          style: GpText.caption.copyWith(color: g.ink)),
                    ]),
                  ),
                  GpButton('Start', kind: BtnKind.secondary, onPressed: () => Navigator.pop(c, r)),
                ]),
              ),
          ]),
        ),
      ]),
    );
  });
  // Off-order pick: never moves next.
  if (picked != null && context.mounted && st.active == null) _start(context, plan, picked);
}
