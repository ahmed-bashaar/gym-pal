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
import 'exercise_picker.dart' show formatSet;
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
    final today = [
      for (final p in st.plans)
        if (statuses[p]!.state != PlanState.comingUp) p,
    ];
    final coming = [
      for (final p in st.plans)
        if (statuses[p]!.state == PlanState.comingUp) p,
    ];
    final restDay = today.isEmpty;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(space4, space2, space4, space6),
        children: [
          Row(
            children: [
              Expanded(
                child: Text('TRAIN', style: GpText.titleLg.copyWith(color: g.ink)),
              ),
              GpIconButton(Icons.settings_outlined, label: 'Settings', onPressed: () => openSettings(context)),
            ],
          ),
          const SizedBox(height: space2),
          if (active) ...[const _ResumeCard(), const SizedBox(height: space6)],
          if (st.plans.isEmpty)
            _Empty(active: active)
          else ...[
            Overline('Today · ${longDay(st.today)}${restDay ? ' · Rest day' : ''}'),
            const SizedBox(height: space3),
            for (final p in today) ...[_TodayCard(plan: p, status: statuses[p]!), const SizedBox(height: space3)],
            if (coming.isNotEmpty) ...[
              if (!restDay) const SizedBox(height: space3),
              const Overline('Coming up'),
              const SizedBox(height: space3),
              for (final p in coming) ...[_ComingCard(plan: p, status: statuses[p]!), const SizedBox(height: space3)],
            ],
            // While a workout runs there is no footer: its Starts are hidden anyway.
            if (!active) ...[
              const SizedBox(height: space3),
              Row(
                children: [
                  Expanded(
                    child: GpButton(
                      'Free workout',
                      kind: BtnKind.secondary,
                      block: true,
                      onPressed: () => _startFree(context),
                    ),
                  ),
                  const SizedBox(width: space3),
                  Expanded(
                    child: GpButton(
                      'Add a plan',
                      kind: BtnKind.ghost,
                      icon: Icons.add,
                      block: true,
                      onPressed: () => openAddPlan(context),
                    ),
                  ),
                ],
              ),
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

String _meta(AppState st, Routine r) {
  final n = r.exercises.length;
  return '$n exercise${n == 1 ? '' : 's'} · ~${st.estimateMinutes(r)} min';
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Overline(w.planNameSnapshot ?? 'Free workout')),
              const GpBadge('Live', pr: true),
            ],
          ),
          const SizedBox(height: space2),
          Text(w.routineNameSnapshot, style: GpText.title.copyWith(color: g.ink)),
          const SizedBox(height: space1),
          Text(resumeMeta(w), style: GpText.body.copyWith(color: g.inkMuted)),
          const SizedBox(height: space4),
          GpButton('Resume', icon: Icons.play_arrow_outlined, block: true, onPressed: () => openWorkout(context)),
          const SizedBox(height: space2),
          GpButton(
            'Discard workout',
            kind: BtnKind.dangerGhost,
            block: true,
            onPressed: () async {
              final ok = await confirmDeleteWorkout(context);
              if (!ok || !context.mounted) return;
              reminderSync.cancelRest();
              reminderSync.cancelOngoing();
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
              AppScope.read(context).dropActive();
            },
          ),
        ],
      ),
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
      padding: const EdgeInsets.only(top: space8),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(color: g.surface2, shape: BoxShape.circle),
            child: Icon(Icons.fitness_center, color: g.inkMuted, semanticLabel: 'Gym Pal'),
          ),
          const SizedBox(height: space4),
          Text(
            'No plan yet',
            style: GpText.title.copyWith(color: g.ink),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: space4),
          GpButton('Build a plan', block: true, onPressed: () => openBuildPlan(context)),
          const SizedBox(height: space3),
          GpButton('Make my own', kind: BtnKind.secondary, block: true, onPressed: () => openPlanEditor(context)),
          const SizedBox(height: space3),
          GpButton('Starter plans', kind: BtnKind.ghost, block: true, onPressed: () => openAddPlan(context)),
          if (!active) GpButton('Free workout', kind: BtnKind.ghost, block: true, onPressed: () => _startFree(context)),
        ],
      ),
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
        borderRadius: BorderRadius.circular(radiusSm),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: small ? tapMin : tapGym),
          child: Row(
            children: [
              Icon(kitIcon(plan.kit), size: small ? 18 : 24, color: g.ink),
              const SizedBox(width: space3),
              Expanded(
                child: small
                    ? Text(
                        '${plan.name} · $rule',
                        style: GpText.caption.copyWith(color: g.ink, fontWeight: FontWeight.w600),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(plan.name, style: GpText.titleSm.copyWith(color: g.ink)),
                          Text(rule, style: GpText.caption.copyWith(color: g.ink)),
                        ],
                      ),
              ),
              Icon(Icons.chevron_right, size: small ? 20 : 28, color: g.ink),
            ],
          ),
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
      final mins = done?.finishedAt == null
          ? null
          : done!.finishedAt!.difference(done.startedAt).inMinutes.clamp(1, 999);
      final prs = [
        for (final e in done?.exercises ?? const <WorkoutExercise>[])
          for (final s in e.logged)
            if (s.pr) (st.exercise(e.exerciseId), s),
      ];
      body = [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(space1),
              decoration: BoxDecoration(color: g.doneSoft, shape: BoxShape.circle),
              child: Icon(Icons.check, size: 18, color: g.done),
            ),
            const SizedBox(width: space2),
            Expanded(
              child: Text(
                '${done?.routineNameSnapshot ?? 'Workout'} done${mins == null ? '' : ' · $mins min'}',
                style: GpText.title.copyWith(color: g.ink),
              ),
            ),
          ],
        ),
        if (prs.isNotEmpty) ...[
          const SizedBox(height: space2),
          HintLine(
            icon: Icons.emoji_events_outlined,
            iconLabel: 'New best',
            text: Text(
              '${prs.first.$1.name} ${formatSet(prs.first.$1, prs.first.$2, st.units)}${prs.length > 1 ? ', +${prs.length - 1} more' : ''}',
            ),
          ),
        ],
        const SizedBox(height: space2),
        Text(st.nextLineFor(plan), style: GpText.body.copyWith(color: g.inkMuted)),
      ];
    } else {
      body = [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.name, style: GpText.title.copyWith(color: g.ink)),
                  Text(_meta(st, r), style: GpText.caption.copyWith(color: g.ink)),
                ],
              ),
            ),
            if (!active && plan.routineIds.length > 1)
              GpIconButton(
                Icons.swap_horiz,
                label: 'Pick another routine from ${plan.name}',
                onPressed: () => _showRoutinePicker(context, plan),
              ),
          ],
        ),
        if (!active) ...[
          const SizedBox(height: space3),
          GpButton(
            'Start',
            semantic: 'Start ${r.name}',
            icon: Icons.play_arrow_outlined,
            block: true,
            onPressed: () => _start(context, plan, r),
          ),
        ],
      ];
    }

    return GpCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _PlanLine(plan: plan),
          Divider(height: space6, color: g.line),
          ...body,
        ],
      ),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _PlanLine(plan: plan, small: true),
          const SizedBox(height: space2),
          Builder(
            builder: (context) {
              final info = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    [r.name, ?whenLabel(plan, status, st.today)].join(' · '),
                    style: GpText.titleSm.copyWith(color: g.ink),
                  ),
                  Text(_meta(st, r), style: GpText.caption.copyWith(color: g.ink)),
                ],
              );
              if (st.active != null) return info;
              final start = GpButton(
                'Start',
                semantic: 'Start ${r.name} early',
                kind: BtnKind.secondary,
                onPressed: () => _start(context, plan, r),
              );
              // At large text the button gets its own line so the title is not squeezed.
              if (MediaQuery.textScalerOf(context).scale(1) > 1.5) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    info,
                    const SizedBox(height: space2),
                    start,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: info),
                  const SizedBox(width: space3),
                  start,
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// "last Fri" within the past week, else "last 3 Dec"; null if never done.
@visibleForTesting
String? lastLabel(AppState st, Routine r) {
  final ds = [
    for (final w in st.workouts)
      if (w.routineId == r.id && w.counts) parseDay(w.localDate),
  ];
  if (ds.isEmpty) return null;
  final d = ds.reduce((a, b) => a.isAfter(b) ? a : b);
  final gap = daysBetween(d, st.today);
  if (gap <= 0) return 'last today';
  if (gap < 7) return 'last ${weekdayShort[weekdayIndex(d)]}';
  return 'last ${d.day} ${monthShort[d.month - 1]}';
}

Future<void> _showRoutinePicker(BuildContext context, Plan plan) async {
  final st = AppScope.read(context);
  final next = st.nextRoutine(plan);
  final picked = await showGpSheet<Routine>(
    context,
    builder: (c) {
      final g = c.gp;
      return SingleChildScrollView(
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
                      Overline(plan.name),
                      Text('Pick a routine', style: GpText.title.copyWith(color: g.ink)),
                    ],
                  ),
                ),
                GpIconButton(Icons.close, label: 'Close', onPressed: () => Navigator.pop(c)),
              ],
            ),
            const SizedBox(height: space3),
            Text('Just for today', style: GpText.body.copyWith(color: g.ink)),
            const SizedBox(height: space3),
            Container(
              decoration: BoxDecoration(color: g.surface2, borderRadius: BorderRadius.circular(radiusMd)),
              child: Column(
                children: [
                  for (final r in st.routinesOf(plan))
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: space4, vertical: space2),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: space2,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(r.name, style: GpText.bodyStrong.copyWith(color: g.ink)),
                                    if (r.id == next.id) const GpBadge('Next', inset: true),
                                  ],
                                ),
                                Text(
                                  [
                                    '${r.exercises.length} exercise${r.exercises.length == 1 ? '' : 's'}',
                                    ?lastLabel(st, r),
                                  ].join(' · '),
                                  style: GpText.caption.copyWith(color: g.ink),
                                ),
                              ],
                            ),
                          ),
                          GpButton(
                            'Start',
                            semantic: 'Start ${r.name}',
                            kind: BtnKind.secondary,
                            onPressed: () => Navigator.pop(c, r),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
  // Off-order pick: never moves next.
  if (picked != null && context.mounted && st.active == null) _start(context, plan, picked);
}
