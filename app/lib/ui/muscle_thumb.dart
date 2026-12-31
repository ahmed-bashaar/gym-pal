import 'package:material_ui/material_ui.dart';

import '../data/seed.dart' show musclesOf;
import 'form_art.dart';
import 'theme.dart';

/// Plain-language muscle names (seed.dart) to muscles.json layer keys.
const muscleLayer = {
  'Front of thighs': 'thighF',
  'Back of thighs': 'thighB',
  'Glutes': 'glutes',
  'Calves': 'calves',
  'Chest': _chestLayer,
  'Front of shoulders': 'shF',
  'Side of shoulders': 'shS',
  'Back of shoulders': 'shB',
  'Back of arms': 'armB',
  'Front of arms': 'armF',
  'Upper back': 'upBack',
  'Sides of back': 'lats',
  'Lower back': 'lowBack',
  'Belly': 'belly',
  'Sides of belly': 'sides',
  'Forearms': 'forearms',
};
const _chestLayer = 'chest';

/// The outline of both figures in muscles.json, under the muscles.
const _bodyLayer = 'body';

/// The one muscle name without a layer.
const _heart = 'Heart and lungs';

/// Front and back body map with the worked muscles in the accent: the main
/// (first mapped) muscle in full accent, the rest in a softer mix.
/// "Heart and lungs" has no layer, so it shows as a heart on the chest.
class FocusThumb extends StatelessWidget {
  final List<String> muscles;
  final double size;

  const FocusThumb(this.muscles, {super.key, this.size = 48});
  FocusThumb.exercise(String exerciseId, {Key? key, double size = 48})
    : this(musclesOf(exerciseId), key: key, size: size);

  @override
  Widget build(BuildContext context) => Semantics(
    label: muscles.isEmpty ? null : 'Works: ${muscles.join(', ')}',
    image: muscles.isNotEmpty,
    excludeSemantics: true,
    child: SizedBox(
      width: size * _MusclePainter.aspectRatio,
      height: size,
      // No known muscles (custom exercises): an empty body would read as "works nothing".
      child: muscles.isEmpty
          ? null
          : FutureBuilder(
              initialData: loadedMuscleArt,
              future: loadMuscleArt(),
              builder: (context, snapshot) {
                final art = snapshot.data;
                if (art == null) return const SizedBox.shrink();
                return _MuscleMap(art: art, muscles: muscles, heartSize: size * .14);
              },
            ),
    ),
  );
}

class _MuscleMap extends StatelessWidget {
  final MuscleArt art;
  final List<String> muscles;
  final double heartSize;

  const _MuscleMap({required this.art, required this.muscles, required this.heartSize});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    final workedLayers = [for (final muscle in muscles) ?muscleLayer[muscle]];
    // Quiet greys darker than the accent in both themes, so worked muscles stand out by lightness.
    final idleColor = colors.lineStrong;
    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _MusclePainter(
              art,
              workedLayers,
              bodyColor: Color.lerp(colors.line, colors.lineStrong, .5)!,
              idleColor: idleColor,
              mainColor: colors.accent,
              secondaryColor: Color.lerp(idleColor, colors.accent, .5)!,
            ),
          ),
        ),
        if (muscles.contains(_heart))
          // Front figure's chest; small enough to sit inside the chest so a worked chest stays visible.
          Align(
            alignment: const Alignment(-.5, -.56),
            // Dark on a worked (yellow) chest, yellow on the grey one: never yellow on yellow.
            child: Icon(
              Icons.favorite,
              size: heartSize,
              color: workedLayers.contains(_chestLayer) ? colors.onAccent : colors.accent,
            ),
          ),
      ],
    );
  }
}

/// Draws the two figures of muscles.json side by side, the wide gap between them squeezed to [_gap].
class _MusclePainter extends CustomPainter {
  // Figure bounds in muscles.json.
  static const _top = 52.0, _bottom = 1699.0;
  static const _frontLeft = 164.0, _frontRight = 1006.0;
  static const _backLeft = 1332.0, _backRight = 2172.0;

  static const _gap = 60.0;
  static const _frontWidth = _frontRight - _frontLeft;
  static const _backWidth = _backRight - _backLeft;
  static const _height = _bottom - _top;
  static const aspectRatio = (_frontWidth + _gap + _backWidth) / _height;

  /// Room around a figure, so the crop never shaves its edge.
  static const _cropMargin = 4.0;

  final MuscleArt art;

  /// Layer keys of the worked muscles, the main one first.
  final List<String> workedLayers;
  final Color bodyColor, idleColor, mainColor, secondaryColor;

  _MusclePainter(
    this.art,
    this.workedLayers, {
    required this.bodyColor,
    required this.idleColor,
    required this.mainColor,
    required this.secondaryColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(size.height / _height)
      ..translate(0, -_top);
    _paintFigure(canvas, left: _frontLeft, right: _frontRight, x: 0);
    _paintFigure(canvas, left: _backLeft, right: _backRight, x: _frontWidth + _gap);
  }

  /// Draws the part of the art between [left] and [right] with its left edge at [x].
  void _paintFigure(Canvas canvas, {required double left, required double right, required double x}) {
    canvas
      ..save()
      ..translate(x - left, 0)
      ..clipRect(Rect.fromLTRB(left - _cropMargin, _top - _cropMargin, right + _cropMargin, _bottom + _cropMargin));
    _paintLayers(canvas, [_bodyLayer], bodyColor);

    // Idle muscles first, then secondary, main last, so overlaps favour the main one.
    final mainLayer = workedLayers.firstOrNull;
    final muscleLayers = art.layers.keys.where((layer) => layer != _bodyLayer);
    _paintLayers(canvas, muscleLayers.where((layer) => !workedLayers.contains(layer)), idleColor);
    _paintLayers(
      canvas,
      muscleLayers.where((layer) => workedLayers.contains(layer) && layer != mainLayer),
      secondaryColor,
    );
    _paintLayers(canvas, muscleLayers.where((layer) => layer == mainLayer), mainColor);
    canvas.restore();
  }

  void _paintLayers(Canvas canvas, Iterable<String> layers, Color color) {
    for (final layer in layers) {
      final path = art.layers[layer];
      if (path != null) canvas.drawPath(path, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_MusclePainter old) =>
      old.art != art ||
      old.workedLayers.join() != workedLayers.join() ||
      old.bodyColor != bodyColor ||
      old.idleColor != idleColor ||
      old.mainColor != mainColor ||
      old.secondaryColor != secondaryColor;
}
