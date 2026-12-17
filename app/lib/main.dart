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
  Timer? _dayCheck;
  late DateTime _shownDay = widget.state.today;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleMidnight();
    // A clock or time zone change while open would leave the midnight timer on the old day.
    _dayCheck = Timer.periodic(const Duration(minutes: 1), (_) {
      if (widget.state.today != _shownDay) _refreshDay();
    });
  }

  void _refreshDay() {
    _shownDay = widget.state.today;
    widget.state.tick();
    _scheduleMidnight();
  }

  // "Today" refreshes at local midnight, on resume and when the day changes under it.
  void _scheduleMidnight() {
    _midnight?.cancel();
    final now = DateTime.now();
    final next = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(next.difference(now) + const Duration(seconds: 1), _refreshDay);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      _refreshDay();
      widget.state.retryRead();
    } else if (s == AppLifecycleState.paused) {
      widget.state.flush();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _midnight?.cancel();
    _dayCheck?.cancel();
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
