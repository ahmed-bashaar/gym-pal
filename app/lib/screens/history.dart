import 'package:material_ui/material_ui.dart';

import '../data/day.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../logic/day_labels.dart';
import '../ui/app_scope.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'session.dart';
import 'settings.dart';

/// The History tab: finished workouts by week, newest first.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(space4, space2, space2, 0),
          child: Row(
            children: [
              Expanded(
                child: Text('HISTORY', style: GpText.titleLg.copyWith(color: context.gp.ink)),
              ),
              GpIconButton(Icons.settings_outlined, label: 'Settings', onPressed: () => openSettings(context)),
            ],
          ),
        ),
        Expanded(child: AppScope.of(context).workouts.isEmpty ? const _NoWorkouts() : const _WorkoutsByWeek()),
      ],
    ),
  );
}

class _WorkoutsByWeek extends StatelessWidget {
  const _WorkoutsByWeek();

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final thisWeek = weekStart(appState.today, appState.weekFirstDay);
    return ListView(
      padding: const EdgeInsets.fromLTRB(space4, 0, space4, space6),
      children: [
        for (final MapEntry(key: week, value: workouts) in _groupByWeek(appState).entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(0, space3, 0, space2),
            child: Overline(
              '${historyWeek(week, thisWeek)} · ${workouts.length} ${workouts.length == 1 ? 'workout' : 'workouts'}',
            ),
          ),
          GpCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (i, workout) in workouts.indexed) ...[
                  if (i > 0) Divider(height: 1, color: context.gp.line),
                  _WorkoutRow(workout),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Workouts by the first day of their week; weeks and workouts both newest first.
Map<DateTime, List<Workout>> _groupByWeek(AppState appState) {
  final newestFirst = [...appState.workouts]..sort((a, b) => b.startedAt.compareTo(a.startedAt));
  final weeks = <DateTime, List<Workout>>{};
  for (final workout in newestFirst) {
    final week = weekStart(parseDay(workout.localDate), appState.weekFirstDay);
    weeks.putIfAbsent(week, () => []).add(workout);
  }
  return weeks;
}

class _WorkoutRow extends StatelessWidget {
  final Workout workout;

  const _WorkoutRow(this.workout);

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final colors = context.gp;
    // With a single plan its name would say nothing here; the session screen always shows it.
    final planName = appState.plans.length >= 2 ? workoutPlanName(appState, workout) : null;
    final meta = [
      ?planName,
      historyDay(parseDay(workout.localDate), appState.today),
      '${workoutMinutes(workout)} min',
    ].join(' · ');
    return InkWell(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SessionScreen(workout: workout))),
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
                    Text(workout.routineNameSnapshot, style: GpText.bodyStrong.copyWith(color: colors.ink)),
                    Text(meta, style: GpText.caption.copyWith(color: colors.inkMuted)),
                  ],
                ),
              ),
              if (newBestCount(workout) > 0) const GpBadge('PR', pr: true, icon: Icons.emoji_events_outlined),
              Icon(Icons.chevron_right, color: colors.ink),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoWorkouts extends StatelessWidget {
  const _NoWorkouts();

  /// The shell owns the tab index; select Train through its NavigationBar.
  void _goToTrain(BuildContext context) {
    final navigationBar = context.findAncestorWidgetOfExactType<Scaffold>()?.bottomNavigationBar;
    if (navigationBar is NavigationBar) navigationBar.onDestinationSelected?.call(0);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(space6, space12, space6, space6),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: colors.surface2, shape: BoxShape.circle),
            child: Icon(Icons.fitness_center, color: colors.inkMuted),
          ),
          const SizedBox(height: space4),
          Text(
            'No workouts yet',
            style: GpText.title.copyWith(color: colors.ink),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: space4),
          GpButton('Go to Train', block: true, onPressed: () => _goToTrain(context)),
        ],
      ),
    );
  }
}
