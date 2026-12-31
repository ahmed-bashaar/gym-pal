import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/exercise_library.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/muscle_map.dart';
import 'package:gym_pal/ui/form_art.dart';
import 'package:gym_pal/ui/form_preview.dart';
import 'package:gym_pal/ui/muscle_thumb.dart';
import 'package:gym_pal/ui/svg_path.dart';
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
      for (final e in library) {
        final art = await loadFormArt(e.id);
        expect(art?.frames.length, inInclusiveRange(2, 3), reason: e.id);
      }
      expect(await loadFormArt('my-own-exercise'), isNull);
      final m = await loadMuscleArt();
      expect(m!.layers.keys, containsAll([...muscleLayer.values, 'body']));
    });
  });

  testWidgets('FormPreview: still frame with reduced motion, tap steps; nothing without art', (t) async {
    final squat = library.firstWhere((e) => e.id == 'goblet-squat');
    final own = Exercise(
      id: 'my-own',
      name: 'My own',
      type: SetType.weightReps,
      area: Area.legs,
      equipment: Equipment.dumbbell,
      restSec: 60,
      custom: true,
    );
    await t.runAsync(() async => [await loadFormArt('goblet-squat'), await loadFormArt('my-own')]);
    await t.pumpWidget(
      MaterialApp(
        theme: gpTheme(Brightness.dark),
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Scaffold(body: Column(children: [FormPreview(squat), FormPreview(own)])),
        ),
      ),
    );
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

  testWidgets('FormPreview draws cached art on its first frame and stops ticking in the background', (t) async {
    final squat = library.firstWhere((e) => e.id == 'goblet-squat');
    await t.runAsync(() => loadFormArt('goblet-squat'));
    await t.pumpWidget(
      MaterialApp(
        theme: gpTheme(Brightness.light),
        home: Scaffold(body: FormPreview(squat)),
      ),
    );
    final paint = find.descendant(of: find.byType(FormPreview), matching: find.byType(CustomPaint));
    expect(paint, findsOneWidget); // no empty first frame
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    final before = t.widget<CustomPaint>(paint).painter!;
    await t.pump(const Duration(seconds: 2));
    expect(t.widget<CustomPaint>(paint).painter!.shouldRepaint(before), isFalse);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump(const Duration(seconds: 1));
    expect(t.widget<CustomPaint>(paint).painter!.shouldRepaint(before), isTrue);
    await t.pumpWidget(const SizedBox()); // stop the timer
  });

  testWidgets('FormPreview rests on the start position while paused and plays again after', (t) async {
    final squat = library.firstWhere((e) => e.id == 'goblet-squat');
    await t.runAsync(() => loadFormArt('goblet-squat'));
    Widget preview({required bool paused}) => MaterialApp(
      theme: gpTheme(Brightness.light),
      home: Scaffold(body: FormPreview(squat, paused: paused)),
    );
    CustomPainter painter() => t
        .widget<CustomPaint>(find.descendant(of: find.byType(FormPreview), matching: find.byType(CustomPaint)))
        .painter!;

    await t.pumpWidget(preview(paused: false));
    final start = painter();
    await t.pump(const Duration(milliseconds: 700));
    expect(painter().shouldRepaint(start), isTrue); // on the end position

    await t.pumpWidget(preview(paused: true));
    await t.pump(const Duration(seconds: 1));
    expect(painter().shouldRepaint(start), isFalse);

    await t.pumpWidget(preview(paused: false));
    await t.pump(const Duration(milliseconds: 700));
    expect(painter().shouldRepaint(start), isTrue);
    await t.pumpWidget(const SizedBox()); // stop the timer
  });

  testWidgets('FocusThumb: nothing for unknown muscles; the heart never matches a worked chest', (t) async {
    await t.runAsync(() => loadMuscleArt());
    await t.pumpWidget(
      MaterialApp(
        theme: gpTheme(Brightness.dark),
        home: Scaffold(
          body: Column(
            children: [FocusThumb.exercise('my-own'), FocusThumb.exercise('burpee'), FocusThumb.exercise('treadmill')],
          ),
        ),
      ),
    );
    final thumbs = find.byType(FocusThumb);
    expect(find.descendant(of: thumbs.at(0), matching: find.byType(CustomPaint)), findsNothing);
    expect(
      find.descendant(of: thumbs.at(1), matching: find.byType(CustomPaint)),
      findsOneWidget,
    ); // drawn on the first frame
    final g = gpTheme(Brightness.dark).extension<Gp>()!;
    Color heart(int i) =>
        t.widget<Icon>(find.descendant(of: thumbs.at(i), matching: find.byIcon(Icons.favorite))).color!;
    expect(musclesOf('burpee').where(muscleLayer.containsKey).first, 'Chest');
    expect(heart(1), g.onAccent); // dark on the yellow chest
    expect(heart(2), g.accent); // yellow on the grey chest
  });

  test('worked muscles stand out from the quiet body by lightness in both themes', () {
    double lum(Color c) => c.computeLuminance();
    for (final b in Brightness.values) {
      final g = gpTheme(b).extension<Gp>()!;
      final (hi, lo) = (lum(g.accent), lum(g.lineStrong));
      expect((hi + .05) / (lo + .05), greaterThan(2.5), reason: b.name);
    }
  });
}
