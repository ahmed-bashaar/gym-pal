import 'package:material_ui/material_ui.dart';

import '../data/day.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../logic/routine_slots.dart';
import '../main.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

/// Lets the user pick any routine of [plan] for today; null when closed.
Future<Routine?> showRoutinePicker(BuildContext context, Plan plan) =>
    showGpSheet<Routine>(context, builder: (_) => _RoutinePicker(plan: plan));

/// "last Fri" within the past week, else "last 3 Dec"; null if never done.
@visibleForTesting
String? lastLabel(AppState appState, Routine routine) {
  final doneDays = [
    for (final workout in appState.workouts)
      if (workout.routineId == routine.id && workout.counts) parseDay(workout.localDate),
  ];
  if (doneDays.isEmpty) return null;

  final lastDay = doneDays.reduce((a, b) => a.isAfter(b) ? a : b);
  final daysAgo = daysBetween(lastDay, appState.today);
  if (daysAgo <= 0) return 'last today';
  if (daysAgo < 7) return 'last ${weekdayShort[weekdayIndex(lastDay)]}';
  return 'last ${lastDay.day} ${monthShort[lastDay.month - 1]}';
}

class _RoutinePicker extends StatelessWidget {
  final Plan plan;
  const _RoutinePicker({required this.plan});

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.read(context);
    final colors = context.gp;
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
                    Text('Pick a routine', style: GpText.title.copyWith(color: colors.ink)),
                  ],
                ),
              ),
              GpIconButton(Icons.close, label: 'Close', onPressed: () => Navigator.pop(context)),
            ],
          ),
          const SizedBox(height: space3),
          Text('Just for today', style: GpText.body.copyWith(color: colors.ink)),
          const SizedBox(height: space3),
          Container(
            decoration: BoxDecoration(color: colors.surface2, borderRadius: BorderRadius.circular(radiusMd)),
            child: Column(
              children: [
                for (final routine in appState.routinesOf(plan))
                  _RoutineRow(
                    routine: routine,
                    isNext: routine.id == plan.nextRoutineId,
                    lastDone: lastLabel(appState, routine),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RoutineRow extends StatelessWidget {
  final Routine routine;
  final bool isNext;
  final String? lastDone;
  const _RoutineRow({required this.routine, required this.isNext, required this.lastDone});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    return Padding(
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
                    Text(routine.name, style: GpText.bodyStrong.copyWith(color: colors.ink)),
                    if (isNext) const GpBadge('Next', inset: true),
                  ],
                ),
                Text(
                  [exerciseCountLabel(routine), ?lastDone].join(' · '),
                  style: GpText.caption.copyWith(color: colors.ink),
                ),
              ],
            ),
          ),
          GpButton(
            'Start',
            semantic: 'Start ${routine.name}',
            kind: BtnKind.secondary,
            onPressed: () => Navigator.pop(context, routine),
          ),
        ],
      ),
    );
  }
}
