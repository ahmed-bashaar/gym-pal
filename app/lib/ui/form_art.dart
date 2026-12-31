import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/seed.dart';
import 'theme.dart';

/// Parses SVG path data that uses only absolute M, L, C and Z (what
/// tool/form_art writes). Throws [FormatException] on anything else.
Path parsePathData(String d) {
  final path = Path();
  final tokens = RegExp(r'[A-Za-z]|-?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?').allMatches(d).map((m) => m[0]!).toList();
  var i = 0;
  var cmd = '';
  double n() {
    if (i >= tokens.length) throw const FormatException('Path data ends mid-command');
    final v = double.tryParse(tokens[i++]);
    if (v == null) throw FormatException('Expected a number, got ${tokens[i - 1]}');
    return v;
  }

  while (i < tokens.length) {
    final t = tokens[i];
    if (double.tryParse(t) == null) {
      cmd = t;
      i++;
      if (cmd == 'Z') {
        path.close();
        continue;
      }
    }
    switch (cmd) {
      case 'M':
        path.moveTo(n(), n());
        cmd = 'L'; // Extra pairs after M are lines (SVG rule).
      case 'L':
        path.lineTo(n(), n());
      case 'C':
        path.cubicTo(n(), n(), n(), n(), n(), n());
      default:
        throw FormatException('Unsupported path command "$cmd"');
    }
  }
  return path;
}

/// One exercise's form frames: start, (middle,) end.
class FormArt {
  final Size size;
  final List<({Path figure, Path kit})> frames;
  FormArt(this.size, this.frames);

  factory FormArt.fromJson(Map<String, dynamic> j) =>
      FormArt(Size((j['w'] as num).toDouble(), (j['h'] as num).toDouble()), [
        for (final f in j['frames'] as List)
          (figure: parsePathData(f['figure'] as String), kit: parsePathData(f['kit'] as String? ?? '')),
      ]);
}

/// Front + back muscle map, one path per layer key.
class MuscleArt {
  final Size size;
  final Map<String, Path> layers;
  MuscleArt(this.size, this.layers);

  factory MuscleArt.fromJson(Map<String, dynamic> j) => MuscleArt(
    Size((j['w'] as num).toDouble(), (j['h'] as num).toDouble()),
    {for (final e in (j['layers'] as Map).entries) e.key as String: parsePathData(e.value as String)},
  );
}

final _cache = <String, Future<Object?>>{};

/// Loads already finished, so widgets can draw them on their first frame.
final _loaded = <String, Object?>{};

Future<T?> _load<T>(String file, T Function(Map<String, dynamic>) parse) async =>
    await _cache.putIfAbsent(file, () async {
      try {
        final data = await rootBundle.load('assets/form/$file.json');
        return _loaded[file] = parse(
          jsonDecode(utf8.decode(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes)))
              as Map<String, dynamic>,
        );
      } catch (_) {
        return _loaded[file] = null; // No art (custom exercise) or a broken file: show nothing.
      }
    }) as T?;

Future<FormArt?> loadFormArt(String exerciseId) => _load(exerciseId, FormArt.fromJson);
Future<MuscleArt?> loadMuscleArt() => _load('muscles', MuscleArt.fromJson);

/// Looping start/end pictogram of an exercise. Renders nothing without art.
class FormPreview extends StatefulWidget {
  final Exercise exercise;
  final double size;

  /// Replaces the default tap (step frames when animations are off).
  final VoidCallback? onTap;

  /// Rests on the start position, so nothing competes with a running rest timer.
  final bool paused;
  const FormPreview(this.exercise, {super.key, this.size = 200, this.onTap, this.paused = false});

  @override
  State<FormPreview> createState() => _FormPreviewState();
}

class _FormPreviewState extends State<FormPreview> with WidgetsBindingObserver {
  FormArt? _art;
  int _frame = 0;
  Timer? _timer;
  bool _still = false;

  /// The app is in the background (screen locked during a rest): no ticking.
  bool _away = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _fetch();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _away = state != AppLifecycleState.resumed;
    _sync();
  }

  @override
  void didUpdateWidget(FormPreview old) {
    super.didUpdateWidget(old);
    if (old.exercise.id != widget.exercise.id) _fetch();
    if (old.paused != widget.paused) {
      _frame = 0;
      _sync();
    }
  }

  void _fetch() {
    final id = widget.exercise.id;
    if (_loaded.containsKey(id)) {
      // Already loaded: draw it now, so the layout doesn't grow a frame later.
      _art = _loaded[id] as FormArt?;
      _frame = 0;
      _sync();
      return;
    }
    loadFormArt(id).then((a) {
      if (!mounted || widget.exercise.id != id) return;
      setState(() {
        _art = a;
        _frame = 0;
      });
      _sync();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // TickerMode is off on covered routes, so a hidden preview stops ticking.
    _still = MediaQuery.disableAnimationsOf(context) || !TickerMode.valuesOf(context).enabled;
    _sync();
  }

  void _sync() {
    final run = !_still && !_away && !widget.paused && (_art?.frames.length ?? 0) > 1;
    if (run && _timer == null) {
      _timer = Timer.periodic(
        const Duration(milliseconds: 700),
        (_) => setState(() => _frame = (_frame + 1) % _art!.frames.length),
      );
    } else if (!run) {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final art = _art;
    if (art == null || art.frames.isEmpty) return const SizedBox.shrink();
    final g = context.gp;
    final n = art.frames.length;
    final tap =
        widget.onTap ??
        (MediaQuery.disableAnimationsOf(context) && n > 1 ? () => setState(() => _frame = (_frame + 1) % n) : null);
    final frame = art.frames[_frame % n];
    return Semantics(
      label:
          'How to do ${widget.exercise.name}: ${n > 2
              ? 'start, middle and end position'
              : n == 2
              ? 'start and end position'
              : 'position'}',
      image: true,
      button: tap != null,
      onTap: tap,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: tap,
        child: SizedBox.square(
          dimension: widget.size,
          child: CustomPaint(painter: _FormPainter(art.size, frame.kit, frame.figure, g.lineStrong, g.ink)),
        ),
      ),
    );
  }
}

class _FormPainter extends CustomPainter {
  final Size art;
  final Path kit, figure;
  final Color kitColor, figureColor;
  _FormPainter(this.art, this.kit, this.figure, this.kitColor, this.figureColor);

  @override
  void paint(Canvas canvas, Size size) {
    final s = (size.width / art.width) < (size.height / art.height) ? size.width / art.width : size.height / art.height;
    canvas
      ..translate((size.width - art.width * s) / 2, (size.height - art.height * s) / 2)
      ..scale(s)
      ..drawPath(kit, Paint()..color = kitColor)
      ..drawPath(figure, Paint()..color = figureColor);
  }

  @override
  bool shouldRepaint(_FormPainter o) =>
      o.kit != kit || o.figure != figure || o.kitColor != kitColor || o.figureColor != figureColor;
}

/// Plain-language muscle names (seed.dart) to muscles.json layer keys.
const muscleLayer = {
  'Front of thighs': 'thighF',
  'Back of thighs': 'thighB',
  'Glutes': 'glutes',
  'Calves': 'calves',
  'Chest': 'chest',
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
  Widget build(BuildContext context) {
    final g = context.gp;
    final layers = [for (final m in muscles) ?muscleLayer[m]];
    final heart = muscles.contains(_heart);
    return Semantics(
      label: muscles.isEmpty ? null : 'Works: ${muscles.join(', ')}',
      image: muscles.isNotEmpty,
      excludeSemantics: true,
      child: SizedBox(
        width: size * _MusclePainter.aspect,
        height: size,
        // No known muscles (custom exercises): an empty body would read as "works nothing".
        child: muscles.isEmpty
            ? null
            : FutureBuilder(
                initialData: _loaded['muscles'] as MuscleArt?,
                future: loadMuscleArt(),
                builder: (context, snap) {
                  final art = snap.data;
                  if (art == null) return const SizedBox.shrink();
                  // Quiet greys darker than the accent in both themes, so worked muscles stand out by lightness.
                  final idle = g.lineStrong;
                  return Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _MusclePainter(
                            art,
                            layers,
                            body: Color.lerp(g.line, g.lineStrong, .5)!,
                            idle: idle,
                            main: g.accent,
                            second: Color.lerp(idle, g.accent, .5)!,
                          ),
                        ),
                      ),
                      if (heart)
                        // Front figure's chest; small enough to sit inside the chest so a worked chest stays visible.
                        Align(
                          alignment: const Alignment(-.5, -.56),
                          // Dark on a worked (yellow) chest, yellow on the grey one: never yellow on yellow.
                          child: Icon(
                            Icons.favorite,
                            size: size * .14,
                            color: layers.contains('chest') ? g.onAccent : g.accent,
                          ),
                        ),
                    ],
                  );
                },
              ),
      ),
    );
  }
}

class _MusclePainter extends CustomPainter {
  // Figure bounds in muscles.json: front x 164–1006, back x 1332–2172, y 52–1699.
  static const _fL = 164.0, _fR = 1006.0, _bL = 1332.0, _bR = 2172.0, _top = 52.0, _bottom = 1699.0, _gap = 60.0;
  static const _w = (_fR - _fL) + _gap + (_bR - _bL);
  static const aspect = _w / (_bottom - _top);

  final MuscleArt art;
  final List<String> worked;
  final Color body, idle, main, second;
  _MusclePainter(
    this.art,
    this.worked, {
    required this.body,
    required this.idle,
    required this.main,
    required this.second,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.height / (_bottom - _top);
    canvas
      ..scale(s)
      ..translate(0, -_top);
    // Draw each figure cropped from its half; the gap between them is squeezed out.
    for (final (lo, hi, dx) in [(_fL, _fR, -_fL), (_bL, _bR, _fR - _fL + _gap - _bL)]) {
      canvas
        ..save()
        ..translate(dx, 0)
        ..clipRect(Rect.fromLTRB(lo - 4, _top - 4, hi + 4, _bottom + 4));
      final b = art.layers['body'];
      if (b != null) canvas.drawPath(b, Paint()..color = body);
      // Idle muscles first, then secondary, main last, so overlaps favour the main one.
      int rank(String k) => k == worked.firstOrNull ? 2 : (worked.contains(k) ? 1 : 0);
      for (final k in art.layers.keys.where((k) => k != 'body').toList()..sort((a, b) => rank(a) - rank(b))) {
        canvas.drawPath(art.layers[k]!, Paint()..color = [idle, second, main][rank(k)]);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_MusclePainter o) =>
      o.art != art ||
      o.worked.join() != worked.join() ||
      o.body != body ||
      o.idle != idle ||
      o.main != main ||
      o.second != second;
}
