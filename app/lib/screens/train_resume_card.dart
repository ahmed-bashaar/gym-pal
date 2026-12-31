import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../platform/notifications.dart';
import '../ui/app_scope.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'resume_bar.dart';
import 'shell.dart';
import 'workout.dart' show confirmDeleteWorkout;
import 'workout_alerts.dart';

/// The running workout on Train: resume or discard it. Needs an active workout.
class ResumeCard extends StatefulWidget {
  const ResumeCard({super.key});

  @override
  State<ResumeCard> createState() => _ResumeCardState();
}

class _ResumeCardState extends State<ResumeCard> {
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

  Future<void> _discardWorkout() async {
    final confirmed = await confirmDeleteWorkout(context);
    if (!confirmed || !mounted) return;

    reminderSync.cancelRest();
    reminderSync.cancelOngoing();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    AppScope.read(context).dropActive();
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final colors = context.gp;
    final workout = appState.active!;
    checkRestAlert(appState, workout);

    return GpCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Overline(workout.planNameSnapshot ?? Workout.oneTimeName)),
              const GpBadge('Live', pr: true),
            ],
          ),
          const SizedBox(height: space2),
          Text(workout.routineNameSnapshot, style: GpText.title.copyWith(color: colors.ink)),
          const SizedBox(height: space1),
          Text(resumeMeta(workout), style: GpText.body.copyWith(color: colors.inkMuted)),
          const SizedBox(height: space4),
          GpButton('Resume', icon: Icons.play_arrow_outlined, block: true, onPressed: () => openWorkout(context)),
          const SizedBox(height: space2),
          GpButton('Discard workout', kind: BtnKind.dangerGhost, block: true, onPressed: _discardWorkout),
        ],
      ),
    );
  }
}
