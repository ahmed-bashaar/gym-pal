import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'data/store.dart';
import 'platform/notifications.dart';
import 'screens/shell.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState(defaultStorage());
  await state.load();
  // Reminders are optional: a failure here must never block app start.
  try {
    await reminderSync.init();
    reminderSync.attach(state);
  } catch (e) {
    debugPrint('Reminders off: $e');
  }
  runApp(GymPalApp(state: state));
}

/// Makes the store reachable from any widget.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  static AppState of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Read without rebuilding on change (for callbacks).
  static AppState read(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

class GymPalApp extends StatefulWidget {
  final AppState state;
  const GymPalApp({super.key, required this.state});

  @override
  State<GymPalApp> createState() => _GymPalAppState();
}

class _GymPalAppState extends State<GymPalApp> with WidgetsBindingObserver {
  Timer? _midnight;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleMidnight();
  }

  // "Today" refreshes at local midnight and on resume.
  void _scheduleMidnight() {
    _midnight?.cancel();
    final now = DateTime.now();
    final next = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(next.difference(now) + const Duration(seconds: 1), () {
      widget.state.tick();
      _scheduleMidnight();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      widget.state.tick();
      _scheduleMidnight();
    } else if (s == AppLifecycleState.paused) {
      widget.state.flush();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _midnight?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppScope(
        state: widget.state,
        // Rebuilt on state changes so the theme choice applies at once.
        child: ListenableBuilder(
          listenable: widget.state,
          builder: (context, _) => MaterialApp(
            title: 'Gym Pal',
            debugShowCheckedModeBanner: false,
            theme: gpTheme(Brightness.light),
            darkTheme: gpTheme(Brightness.dark),
            themeMode: ThemeMode.values.asNameMap()[widget.state.theme] ?? ThemeMode.system,
            home: const Shell(),
          ),
        ),
      );
}
