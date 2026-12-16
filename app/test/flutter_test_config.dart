import 'dart:async';

import 'package:gym_pal/data/store.dart';

/// The test host's locale is en_US; tests run in kg unless they switch units.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  AppState.defaultUnits = 'kg';
  await testMain();
}
