import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/seed.dart';
import 'package:gym_pal/ui/form_art.dart';
import 'package:gym_pal/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('parses absolute M/L/C/Z path data', () {
    expect(parsePathData('M0 0L10 0L10 10Z').getBounds(), const Rect.fromLTRB(0, 0, 10, 10));
    // Implicit lines after M, decimals and negatives.
    expect(parsePathData('M-2.5 0 4 0 4 6.5Z').getBounds(), const Rect.fromLTRB(-2.5, 0, 4, 6.5));
    // The curve peaks at y 7.5, below its control points.
    final c = parsePathData('M0 0C0 10 10 10 10 0Z');
    expect(c.contains(const Offset(5, 7)), isTrue);
    expect(c.contains(const Offset(5, 8)), isFalse);
    expect(parsePathData('').getBounds(), Rect.zero);
  });

  test('rejects commands it does not know', () {
    expect(() => parsePathData('M0 0Q1 1 2 2'), throwsFormatException);
    expect(() => parsePathData('M0 0L1'), throwsFormatException);
  });

  test('every muscle name maps to a layer, except heart and lungs', () {
    final names = muscleMap.values.expand((m) => m).toSet()..remove('Heart and lungs');
    expect(names.difference(muscleLayer.keys.toSet()), isEmpty);
  });

  testWidgets('loads shipped art; a missing file gives null', (t) async {
    await t.runAsync(() async {
      final squat = await loadFormArt('goblet-squat');
      expect(squat!.frames.length, greaterThanOrEqualTo(2));
      expect(await loadFormArt('my-own-exercise'), isNull);
      final m = await loadMuscleArt();
      expect(m!.layers.keys, containsAll([...muscleLayer.values, 'body']));
    });
  });

  testWidgets('FormPreview: still frame with reduced motion, tap steps; nothing without art', (t) async {
    final squat = library.firstWhere((e) => e.id == 'goblet-squat');
    final own = Exercise(id: 'my-own', name: 'My own', type: SetType.weightReps, area: Area.legs, equipment: Equipment.dumbbell, restSec: 60, custom: true);
    await t.runAsync(() async => [await loadFormArt('goblet-squat'), await loadFormArt('my-own')]);
    await t.pumpWidget(MaterialApp(
      theme: gpTheme(Brightness.dark),
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Scaffold(body: Column(children: [FormPreview(squat), FormPreview(own)])),
      ),
    ));
    await t.runAsync(() => Future<void>.delayed(Duration.zero)); // Let the cached load resolve.
    await t.pump();
    final paint = find.descendant(of: find.byType(FormPreview), matching: find.byType(CustomPaint));
    expect(paint, findsOneWidget); // Only the squat has art.
    expect(find.bySemanticsLabel('How to do Goblet squat: start and end position'), findsOneWidget);
    final before = (t.widget<CustomPaint>(paint).painter!);
    await t.pump(const Duration(seconds: 2));
    expect(t.widget<CustomPaint>(paint).painter!.shouldRepaint(before), isFalse); // No timer.
    await t.tap(find.byType(FormPreview).first);
    await t.pump();
    expect(t.widget<CustomPaint>(paint).painter!.shouldRepaint(before), isTrue);
  });
}
