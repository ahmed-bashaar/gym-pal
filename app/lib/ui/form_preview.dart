import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import 'form_art.dart';
import 'theme.dart';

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
  static const _frameDuration = Duration(milliseconds: 700);

  FormArt? _art;
  int _frameIndex = 0;
  Timer? _frameTimer;

  /// Animations are off, or another route covers this one.
  bool _isMotionOff = false;

  /// The app is in the background (screen locked during a rest): no ticking.
  bool _isInBackground = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _showArt();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // TickerMode is off on covered routes, so a hidden preview stops ticking.
    _isMotionOff = MediaQuery.disableAnimationsOf(context) || !TickerMode.valuesOf(context).enabled;
    _startOrStopTimer();
  }

  @override
  void didUpdateWidget(FormPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.exercise.id != widget.exercise.id) _showArt();
    if (oldWidget.paused != widget.paused) {
      _frameIndex = 0;
      _startOrStopTimer();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isInBackground = state != AppLifecycleState.resumed;
    _startOrStopTimer();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _frameTimer?.cancel();
    super.dispose();
  }

  Future<void> _showArt() async {
    final exerciseId = widget.exercise.id;
    if (isFormArtLoaded(exerciseId)) {
      // Already loaded: draw it now, so the layout doesn't grow a frame later.
      _art = loadedFormArt(exerciseId);
      _frameIndex = 0;
      _startOrStopTimer();
      return;
    }

    final art = await loadFormArt(exerciseId);
    if (!mounted || widget.exercise.id != exerciseId) return;
    setState(() {
      _art = art;
      _frameIndex = 0;
    });
    _startOrStopTimer();
  }

  void _startOrStopTimer() {
    final hasSeveralFrames = (_art?.frames.length ?? 0) > 1;
    final shouldRun = hasSeveralFrames && !_isMotionOff && !_isInBackground && !widget.paused;
    if (!shouldRun) {
      _frameTimer?.cancel();
      _frameTimer = null;
    } else {
      _frameTimer ??= Timer.periodic(_frameDuration, (_) => _showNextFrame());
    }
  }

  void _showNextFrame() => setState(() => _frameIndex = (_frameIndex + 1) % _art!.frames.length);

  @override
  Widget build(BuildContext context) {
    final art = _art;
    if (art == null || art.frames.isEmpty) return const SizedBox.shrink();

    final frameCount = art.frames.length;
    final canStepFrames = MediaQuery.disableAnimationsOf(context) && frameCount > 1;
    final onTap = widget.onTap ?? (canStepFrames ? _showNextFrame : null);
    return Semantics(
      label: 'How to do ${widget.exercise.name}: ${_positionsLabel(frameCount)}',
      image: true,
      button: onTap != null,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox.square(
          dimension: widget.size,
          child: CustomPaint(
            painter: _FormPainter(
              art.size,
              art.frames[_frameIndex % frameCount],
              kitColor: context.gp.lineStrong,
              figureColor: context.gp.ink,
            ),
          ),
        ),
      ),
    );
  }
}

String _positionsLabel(int frameCount) => switch (frameCount) {
  1 => 'position',
  2 => 'start and end position',
  _ => 'start, middle and end position',
};

/// Draws [frame] centred and as large as fits.
class _FormPainter extends CustomPainter {
  final Size artSize;
  final FormFrame frame;
  final Color kitColor, figureColor;

  _FormPainter(this.artSize, this.frame, {required this.kitColor, required this.figureColor});

  @override
  void paint(Canvas canvas, Size size) {
    final scale = min(size.width / artSize.width, size.height / artSize.height);
    canvas
      ..translate((size.width - artSize.width * scale) / 2, (size.height - artSize.height * scale) / 2)
      ..scale(scale)
      ..drawPath(frame.kit, Paint()..color = kitColor)
      ..drawPath(frame.figure, Paint()..color = figureColor);
  }

  @override
  bool shouldRepaint(_FormPainter old) =>
      old.frame != frame || old.kitColor != kitColor || old.figureColor != figureColor;
}
