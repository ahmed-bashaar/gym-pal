import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/seed.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/main.dart';
import 'package:gym_pal/platform/first_run.dart';

class _BrokenRead extends MemoryStorage {
  _BrokenRead(super.data);
  @override
  Future<String?> read() async => throw StateError('locked');
}

void main() {
  Future<void> open(WidgetTester t, MemoryStorage mem) async {
    firstRun = FirstRun(true);
    final st = AppState(mem);
    await st.load();
    await t.pumpWidget(GymPalApp(state: st));
    await t.pump();
    await t.pump();
  }

  testWidgets('B1: a failed read shows a lasting banner that nothing is saved, not that a copy was kept', (t) async {
    final good = jsonEncode((AppState(MemoryStorage())..addStarter(starters.first)).toJson());
    await open(t, _BrokenRead(good));
    expect(find.textContaining('aren’t being saved'), findsOneWidget);
    expect(find.textContaining('A copy was kept'), findsNothing);
    await t.pump(const Duration(seconds: 15));
    expect(find.textContaining('aren’t being saved'), findsOneWidget); // not a passing snackbar
  });

  testWidgets('B1: an unparsable file that was kept aside says so', (t) async {
    await open(t, MemoryStorage('{not json'));
    expect(find.textContaining('A copy was kept'), findsOneWidget);
  });
}
