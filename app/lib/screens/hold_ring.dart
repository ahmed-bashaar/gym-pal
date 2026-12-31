import 'package:material_ui/material_ui.dart';

import '../logic/targets.dart' show formatSeconds;
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'workout_session.dart' show holdGetReady;

/// Countdown of a running hold: the get-ready seconds, then the hold itself.
class HoldRing extends StatelessWidget {
  final DateTime holdStart;
  final int targetSeconds;

  /// What is being held, "Set 1 of 3".
  final String label;

  const HoldRing({super.key, required this.holdStart, required this.targetSeconds, required this.label});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    final elapsed = DateTime.now().difference(holdStart);
    final isGettingReady = elapsed < holdGetReady;
    final secondsLeft = isGettingReady
        ? holdGetReady.inSeconds - elapsed.inSeconds
        : targetSeconds - (elapsed - holdGetReady).inSeconds;
    final shareLeft = secondsLeft / (targetSeconds == 0 ? 1 : targetSeconds);

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: space4),
        child: SizedBox.square(
          dimension: 220,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: isGettingReady ? 1 : shareLeft.clamp(0.0, 1.0),
                  strokeWidth: 10,
                  color: colors.ink,
                  backgroundColor: colors.surface2,
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    child: Text(
                      isGettingReady ? '$secondsLeft' : formatSeconds(secondsLeft),
                      style: GpText.numXl.copyWith(color: colors.ink),
                    ),
                  ),
                  Overline(isGettingReady ? 'Get ready' : label),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
