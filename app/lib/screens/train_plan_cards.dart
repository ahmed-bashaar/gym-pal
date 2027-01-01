import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../logic/routine_slots.dart';
import '../logic/schedule.dart';
import '../logic/set_text.dart';
import '../ui/app_scope.dart';
import '../ui/large_text.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'plan_sheet.dart';
import 'routine_picker.dart';
import 'session.dart';
import 'shell.dart';

/// A plan that is due or ready today, or was already trained today.
class TodayCard extends StatelessWidget {
  final Plan plan;
  final PlanStatus status;
  const TodayCard({super.key, required this.plan, required this.status});

  @override
  Widget build(BuildContext context) => GpCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _PlanLine(plan: plan),
        Divider(height: space6, color: context.gp.line),
        if (status.state == PlanState.doneToday) _DoneToday(plan: plan) else _NextRoutine(plan: plan),
      ],
    ),
  );
}

/// A plan that is not due today; it can be started early.
class ComingUpCard extends StatelessWidget {
  final Plan plan;
  final PlanStatus status;
  const ComingUpCard({super.key, required this.plan, required this.status});

  @override
  Widget build(BuildContext context) => GpCard(
    outline: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _PlanLine(plan: plan, small: true),
        const SizedBox(height: space2),
        _UpcomingRoutine(plan: plan, status: status),
      ],
    ),
  );
}

/// Tappable plan line: kit icon, name, rule, chevron. Opens the Plan sheet.
class _PlanLine extends StatelessWidget {
  final Plan plan;
  final bool small;
  const _PlanLine({required this.plan, this.small = false});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    final rule = ruleLabel(plan, weekFirstDay: AppScope.of(context).weekFirstDay);
    final smallText = Text(
      '${plan.name} · $rule',
      style: GpText.caption.copyWith(color: colors.ink, fontWeight: FontWeight.w600),
    );
    final regularText = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(plan.name, style: GpText.titleSm.copyWith(color: colors.ink)),
        Text(rule, style: GpText.caption.copyWith(color: colors.ink)),
      ],
    );

    return Semantics(
      button: true,
      label: '${plan.name}, $rule. Edit routine',
      excludeSemantics: true,
      onTap: () => openPlanSheet(context, plan),
      child: InkWell(
        onTap: () => openPlanSheet(context, plan),
        borderRadius: BorderRadius.circular(radiusSm),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: small ? tapMin : tapGym),
          child: Row(
            children: [
              Icon(kitIcon(plan.kit), size: small ? 18 : 24, color: colors.ink),
              const SizedBox(width: space3),
              Expanded(child: small ? smallText : regularText),
              Icon(Icons.chevron_right, size: small ? 20 : 28, color: colors.ink),
            ],
          ),
        ),
      ),
    );
  }
}

/// What was done today, its new bests and what comes next.
class _DoneToday extends StatelessWidget {
  final Plan plan;
  const _DoneToday({required this.plan});

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final colors = context.gp;
    final workout = appState.doneTodayWorkout(plan);
    final newBests = _newBestsLabel(appState, workout);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(space1),
              decoration: BoxDecoration(color: colors.doneSoft, shape: BoxShape.circle),
              child: Icon(Icons.check, size: 18, color: colors.done),
            ),
            const SizedBox(width: space2),
            Expanded(
              child: Text(_doneLabel(workout), style: GpText.title.copyWith(color: colors.ink)),
            ),
            if (_canPickRoutine(appState, plan)) _PickRoutineButton(plan: plan),
          ],
        ),
        if (newBests != null) ...[
          const SizedBox(height: space2),
          HintLine(icon: Icons.emoji_events_outlined, iconLabel: 'New best', text: Text(newBests)),
        ],
        const SizedBox(height: space2),
        Text(appState.nextLineFor(plan), style: GpText.body.copyWith(color: colors.inkMuted)),
      ],
    );
  }
}

/// "Push day done · 42 min".
String _doneLabel(Workout? workout) {
  final done = '${workout?.routineNameSnapshot ?? 'Workout'} done';
  return workout == null ? done : '$done · ${workoutMinutes(workout)} min';
}

/// "Bench press 80 kg × 8, +2 more"; null when the workout has no new best.
String? _newBestsLabel(AppState appState, Workout? workout) {
  if (workout == null) return null;
  final newBests = [
    for (final workoutExercise in workout.exercises)
      for (final loggedSet in workoutExercise.logged)
        if (loggedSet.pr) (workoutExercise: workoutExercise, loggedSet: loggedSet),
  ];
  if (newBests.isEmpty) return null;

  final first = newBests.first;
  final exercise = appState.exercise(first.workoutExercise.exerciseId);
  final firstLabel = '${exercise.name} ${formatSet(exercise, first.loggedSet, appState.units)}';
  return newBests.length == 1 ? firstLabel : '$firstLabel, +${newBests.length - 1} more';
}

/// The plan's next routine, with Start and the routine picker while no workout runs.
class _NextRoutine extends StatelessWidget {
  final Plan plan;
  const _NextRoutine({required this.plan});

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final colors = context.gp;
    final routine = appState.nextRoutine(plan);
    final canStart = appState.active == null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(routine.name, style: GpText.title.copyWith(color: colors.ink)),
                  Text(_sizeLabel(appState, routine), style: GpText.caption.copyWith(color: colors.ink)),
                ],
              ),
            ),
            if (_canPickRoutine(appState, plan)) _PickRoutineButton(plan: plan),
          ],
        ),
        if (canStart) ...[
          const SizedBox(height: space3),
          GpButton(
            'Start',
            semantic: 'Start ${routine.name}',
            icon: Icons.play_arrow_outlined,
            block: true,
            onPressed: () => _startRoutine(context, plan, routine),
          ),
        ],
      ],
    );
  }
}

bool _canPickRoutine(AppState appState, Plan plan) => appState.active == null && plan.routineIds.length > 1;

/// The two arrows: starts any routine of the plan. One out of order never moves next (see [advanceRotation]).
class _PickRoutineButton extends StatelessWidget {
  final Plan plan;
  const _PickRoutineButton({required this.plan});

  Future<void> _pickAndStart(BuildContext context) async {
    final appState = AppScope.read(context);
    final picked = await showRoutinePicker(context, plan);
    if (picked != null && context.mounted && appState.active == null) _startRoutine(context, plan, picked);
  }

  @override
  Widget build(BuildContext context) => GpIconButton(
    Icons.swap_horiz,
    label: 'Pick another workout from ${plan.name}',
    onPressed: () => _pickAndStart(context),
  );
}

/// The next routine and its day, with an early Start while no workout runs.
class _UpcomingRoutine extends StatelessWidget {
  final Plan plan;
  final PlanStatus status;
  const _UpcomingRoutine({required this.plan, required this.status});

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final colors = context.gp;
    final routine = appState.nextRoutine(plan);

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          [routine.name, ?whenLabel(plan, status, appState.today)].join(' · '),
          style: GpText.titleSm.copyWith(color: colors.ink),
        ),
        Text(_sizeLabel(appState, routine), style: GpText.caption.copyWith(color: colors.ink)),
      ],
    );
    if (appState.active != null) return info;

    final startButton = GpButton(
      'Start',
      semantic: 'Start ${routine.name} early',
      kind: BtnKind.secondary,
      onPressed: () => _startRoutine(context, plan, routine),
    );
    // At large text the button gets its own line so the title is not squeezed.
    if (usesLargeText(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          info,
          const SizedBox(height: space2),
          startButton,
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: info),
        const SizedBox(width: space3),
        startButton,
      ],
    );
  }
}

/// "5 exercises · ~45 min".
String _sizeLabel(AppState appState, Routine routine) =>
    '${exerciseCountLabel(routine)} · ~${appState.estimateMinutes(routine)} min';

void _startRoutine(BuildContext context, Plan plan, Routine routine) {
  AppScope.read(context).startWorkout(plan: plan, routine: routine);
  openWorkout(context);
}
