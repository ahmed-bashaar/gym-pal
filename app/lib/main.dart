import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'data/storage.dart';
import 'data/store.dart';
import 'platform/notifications.dart';
import 'screens/shell.dart';
import 'ui/app_scope.dart';
import 'ui/double_tap_guard.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final appState = AppState(defaultStorage());
  await appState.load();
  // Reminders are optional: a failure here must never block app start.
  try {
    await reminderSync.init();
    reminderSync.attach(appState);
  } catch (e) {
    debugPrint('Reminders off: $e');
  }
  runApp(GymPalApp(state: appState));
}

class GymPalApp extends StatefulWidget {
  final AppState state;
  const GymPalApp({super.key, required this.state});

  @override
  State<GymPalApp> createState() => _GymPalAppState();
}

/// Keeps "today" current and the state saved while the app comes and goes.
class _GymPalAppState extends State<GymPalApp> with WidgetsBindingObserver {
  AppState get _appState => widget.state;

  final _screenChanges = ScreenChanges();

  Timer? _midnightTimer;
  Timer? _dayCheckTimer;
  late DateTime _shownDay;

  @override
  void initState() {
    super.initState();
    _shownDay = _appState.today;
    WidgetsBinding.instance.addObserver(this);
    _scheduleMidnightRefresh();
    // A clock or time zone change while open would leave the midnight timer on the old day.
    _dayCheckTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (_appState.today != _shownDay) _refreshDay();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshDay();
      _appState.retryRead();
    } else if (state == AppLifecycleState.paused) {
      _appState.flush();
    }
  }

  // "Today" refreshes at local midnight, on resume and when the day changes under it.
  void _refreshDay() {
    _shownDay = _appState.today;
    _appState.tick();
    _scheduleMidnightRefresh();
  }

  void _scheduleMidnightRefresh() {
    _midnightTimer?.cancel();
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day + 1);
    _midnightTimer = Timer(midnight.difference(now) + const Duration(seconds: 1), _refreshDay);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _midnightTimer?.cancel();
    _dayCheckTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppScope(
    state: _appState,
    // Rebuilt on state changes so the theme choice applies at once.
    child: ListenableBuilder(
      listenable: _appState,
      builder: (context, _) => MaterialApp(
        title: 'Gym Pal',
        debugShowCheckedModeBanner: false,
        theme: gpTheme(Brightness.light),
        darkTheme: gpTheme(Brightness.dark),
        themeMode: ThemeMode.values.asNameMap()[_appState.theme] ?? ThemeMode.system,
        navigatorObservers: [_screenChanges],
        builder: (_, child) => DoubleTapGuard(screenChanges: _screenChanges, child: child!),
        home: const Shell(),
      ),
    ),
  );
}
