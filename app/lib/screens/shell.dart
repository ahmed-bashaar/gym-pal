import 'package:material_ui/material_ui.dart';

import '../logic/schedule.dart';
import '../main.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'exercises.dart';
import 'history.dart';
import 'train.dart';
import 'workout.dart';

/// Three tabs: Train · Exercises · History. The active workout is a full-screen
/// route on top; minimizing it shows the resume bar on Exercises and History.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;
  bool _resumedOnLaunch = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final st = AppScope.of(context);
    st.onReset = () {
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
      setState(() => _tab = 0);
    };
    // Device locale's week start; the app's own localizations stay English, left to right.
    st.weekFirstDay = localeWeekFirstDay('${View.of(context).platformDispatcher.locales.firstOrNull}');
    // A cold open with an active workout lands on the current set.
    // Checked once only: this runs on every state change, and a workout started
    // later is opened by its own Start button.
    if (!_resumedOnLaunch) {
      _resumedOnLaunch = true;
      if (st.active != null) WidgetsBinding.instance.addPostFrameCallback((_) => openWorkout(context));
      // Blocked saves get the banner in build instead, for as long as they last.
      if (st.loadError != null && !st.savesBlocked) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => showGpSnack(
            context,
            'Your saved data could not be read. A copy was kept and Gym Pal started fresh.',
            duration: const Duration(seconds: 10),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final g = context.gp;
    final pages = [const TrainScreen(), const ExercisesScreen(), const HistoryScreen()];
    // System Back on Exercises or History goes to Train first instead of leaving the app.
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => _tab = 0);
      },
      child: Scaffold(
        body: Column(
          children: [
            Expanded(
              child: IndexedStack(index: _tab, children: pages),
            ),
            if (st.savesBlocked)
              Container(
                width: double.infinity,
                color: g.dangerFill,
                padding: const EdgeInsets.all(space3),
                child: Text(
                  'Can’t read your saved data. Changes aren’t being saved.',
                  style: GpText.caption.copyWith(color: g.onDanger),
                ),
              ),
            if (st.active != null && _tab != 0) const ResumeBar(),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          backgroundColor: g.surface,
          indicatorColor: g.accent,
          height: 80,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.fitness_center), label: 'Train'),
            NavigationDestination(icon: Icon(Icons.list), label: 'Exercises'),
            NavigationDestination(icon: Icon(Icons.history), label: 'History'),
          ],
        ),
      ),
    );
  }
}

/// Opens the active workout (focus mode) as a full-screen route.
Future<void> openWorkout(BuildContext context) {
  // A Train snackbar (e.g. "X added") would otherwise sit over the Log set button.
  ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
  return Navigator.of(context).push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => const WorkoutScreen()));
}
