import 'package:material_ui/material_ui.dart';

import '../data/day.dart';
import '../logic/schedule.dart';
import '../ui/app_scope.dart';
import '../ui/large_text.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'add_plan.dart';
import 'build_plan.dart';
import 'plan_editor.dart';
import 'settings.dart';
import 'shell.dart';
import 'train_plan_cards.dart';
import 'train_resume_card.dart';

/// The first tab: the running workout, today's plans, then what is coming up.
class TrainScreen extends StatelessWidget {
  const TrainScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final hasActiveWorkout = appState.active != null;
    final statuses = {for (final plan in appState.plans) plan: appState.status(plan)};
    final todayPlans = [
      for (final plan in appState.plans)
        if (statuses[plan]!.state != PlanState.comingUp) plan,
    ];
    final comingUpPlans = [
      for (final plan in appState.plans)
        if (statuses[plan]!.state == PlanState.comingUp) plan,
    ];
    final isRestDay = todayPlans.isEmpty;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(space4, space2, space4, space6),
        children: [
          const _Header(),
          const SizedBox(height: space2),
          if (hasActiveWorkout) ...[const ResumeCard(), const SizedBox(height: space6)],
          if (appState.plans.isEmpty)
            _NoPlans(hasActiveWorkout: hasActiveWorkout)
          else ...[
            Overline('Today · ${longDay(appState.today)}${isRestDay ? ' · Rest day' : ''}'),
            const SizedBox(height: space3),
            for (final plan in todayPlans) ...[
              TodayCard(plan: plan, status: statuses[plan]!),
              const SizedBox(height: space3),
            ],
            if (comingUpPlans.isNotEmpty) ...[
              if (!isRestDay) const SizedBox(height: space3),
              const Overline('Coming up'),
              const SizedBox(height: space3),
              for (final plan in comingUpPlans) ...[
                ComingUpCard(plan: plan, status: statuses[plan]!),
                const SizedBox(height: space3),
              ],
            ],
            // While a workout runs there is no footer: its Starts are hidden anyway.
            if (!hasActiveWorkout) ...[const SizedBox(height: space3), const _Footer()],
          ],
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: ScreenTitle('TRAIN')),
      GpIconButton(Icons.settings_outlined, label: 'Settings', onPressed: () => openSettings(context)),
    ],
  );
}

class _NoPlans extends StatelessWidget {
  final bool hasActiveWorkout;
  const _NoPlans({required this.hasActiveWorkout});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    return Padding(
      padding: const EdgeInsets.only(top: space8),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(color: colors.surface2, shape: BoxShape.circle),
            child: Icon(Icons.fitness_center, color: colors.inkMuted, semanticLabel: 'Gym Pal'),
          ),
          const SizedBox(height: space4),
          Text(
            'No routine yet',
            style: GpText.title.copyWith(color: colors.ink),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: space4),
          GpButton('Build a routine', block: true, onPressed: () => openBuildPlan(context)),
          const SizedBox(height: space3),
          GpButton('Make my own', kind: BtnKind.secondary, block: true, onPressed: () => openPlanEditor(context)),
          const SizedBox(height: space3),
          GpButton('Starter routines', kind: BtnKind.ghost, block: true, onPressed: () => openAddPlan(context)),
          if (!hasActiveWorkout)
            GpButton('One-time workout', kind: BtnKind.ghost, block: true, onPressed: () => _startFreeWorkout(context)),
        ],
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    final oneTimeWorkout = GpButton(
      'One-time workout',
      kind: BtnKind.secondary,
      block: true,
      onPressed: () => _startFreeWorkout(context),
    );
    final addRoutine = GpButton(
      'Add a routine',
      kind: BtnKind.ghost,
      icon: Icons.add,
      block: true,
      onPressed: () => openAddPlan(context),
    );

    if (usesLargeText(context)) return Column(spacing: space2, children: [oneTimeWorkout, addRoutine]);
    return Row(
      spacing: space3,
      children: [
        Expanded(child: oneTimeWorkout),
        Expanded(child: addRoutine),
      ],
    );
  }
}

void _startFreeWorkout(BuildContext context) {
  AppScope.read(context).startWorkout();
  openWorkout(context);
}
