import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../logic/schedule.dart';
import '../ui/app_scope.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'exercises.dart';
import 'history.dart';
import 'resume_bar.dart';
import 'train.dart';
import 'workout.dart';

const _trainTab = 0;
const _loadErrorDuration = Duration(seconds: 10);

/// Three tabs: Train · Exercises · History. The active workout is a full-screen
/// route on top; minimizing it shows the resume bar on Exercises and History.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = _trainTab;
  bool _launchHandled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appState = AppScope.of(context);
    appState.onReset = _returnToTrain;
    // Device locale's week start; the app's own localizations stay English, left to right.
    final deviceLocale = View.of(context).platformDispatcher.locales.firstOrNull;
    appState.weekFirstDay = localeWeekFirstDay('$deviceLocale');

    // Checked once only: this runs on every state change, and a workout started
    // later is opened by its own Start button.
    if (!_launchHandled) {
      _launchHandled = true;
      _handleLaunch(appState);
    }
  }

  void _returnToTrain() {
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    setState(() => _tab = _trainTab);
  }

  void _handleLaunch(AppState appState) {
    // A cold open with an active workout lands on the current set.
    if (appState.active != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => openWorkout(context));
    }
    // Blocked saves get the banner in build instead, for as long as they last.
    if (appState.loadError != null && !appState.savesBlocked) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showLoadError());
    }
  }

  void _showLoadError() => showGpSnack(
    context,
    'Your saved data could not be read. A copy was kept and Gym Pal started fresh.',
    duration: _loadErrorDuration,
  );

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final colors = context.gp;
    final isTyping = MediaQuery.viewInsetsOf(context).bottom > 0;
    final pages = [const TrainScreen(), const ExercisesScreen(), const HistoryScreen()];

    // System Back on Exercises or History goes to Train first instead of leaving the app.
    return PopScope(
      canPop: _tab == _trainTab,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => _tab = _trainTab);
      },
      child: Scaffold(
        body: Column(
          children: [
            Expanded(
              child: IndexedStack(index: _tab, children: pages),
            ),
            if (appState.savesBlocked)
              const _NotSavedBanner('Can’t read your saved data. Changes aren’t being saved.')
            else if (appState.saveFailed)
              const _NotSavedBanner('Changes aren’t being saved. Your phone may be full.'),
            // Hidden, not left out: its ticker also tells when the rest is over.
            if (appState.active != null) Offstage(offstage: _tab == _trainTab || isTyping, child: const ResumeBar()),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (tab) => setState(() => _tab = tab),
          backgroundColor: colors.surface,
          indicatorColor: colors.accent,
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

class _NotSavedBanner extends StatelessWidget {
  final String text;

  const _NotSavedBanner(this.text);

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    return Container(
      width: double.infinity,
      color: colors.dangerFill,
      padding: const EdgeInsets.all(space3),
      child: Text(text, style: GpText.caption.copyWith(color: colors.onDanger)),
    );
  }
}
