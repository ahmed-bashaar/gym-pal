import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../logic/workout_clock.dart';
import '../ui/app_scope.dart';
import '../ui/theme.dart';
import 'shell.dart' show openWorkout;
import 'workout_alerts.dart';
import 'workout_session.dart';

/// Resume card line: "12:40 · 1 of 5 · Rest 0:45".
String resumeMeta(Workout workout) {
  final now = DateTime.now();
  return [
    formatClock(now.difference(workout.startedAt)),
    if (workout.exercises.isNotEmpty) '${currentExerciseIndex(workout) + 1} of ${workout.exercises.length}',
    ?_restLabel(workout, now),
  ].join(' · ');
}

/// "Rest 0:45" while resting, else null.
String? _restLabel(Workout workout, DateTime now) {
  final restEnd = sessionFor(workout).restEnd;
  if (restEnd == null || !restEnd.isAfter(now)) return null;
  return 'Rest ${formatRestLeft(restEnd.difference(now))}';
}

/// Minimized workout bar above the nav on Exercises and History.
class ResumeBar extends StatefulWidget {
  const ResumeBar({super.key});

  @override
  State<ResumeBar> createState() => _ResumeBarState();
}

class _ResumeBarState extends State<ResumeBar> {
  late final Timer _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final workout = appState.active;
    if (workout == null) return const SizedBox.shrink();

    checkRestAlert(appState, workout);
    final colors = context.gp;
    final now = DateTime.now();
    final status = [
      workout.routineNameSnapshot,
      formatClock(now.difference(workout.startedAt)),
      ?_restLabel(workout, now),
    ].join(' · ');

    return Material(
      color: colors.surface,
      child: InkWell(
        onTap: () => openWorkout(context),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: tapGym),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: space4, vertical: space2),
            child: Row(
              children: [
                Icon(Icons.fitness_center, color: colors.ink),
                const SizedBox(width: space3),
                Expanded(
                  child: Text(status, style: GpText.bodyStrong.copyWith(color: colors.ink)),
                ),
                Text('Resume', style: GpText.label.copyWith(color: colors.accentInk)),
                Icon(Icons.keyboard_arrow_up, color: colors.accentInk),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
