import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// How long the spot just tapped stays dead after the tap opened or closed a screen.
const _deadSpotDuration = Duration(milliseconds: 400);

/// Tells [DoubleTapGuard] that a screen, sheet or dialog opened or closed.
class ScreenChanges extends NavigatorObserver {
  VoidCallback? _onChange;

  @override
  void didPush(Route<Object?> route, Route<Object?>? previousRoute) => _onChange?.call();

  @override
  void didPop(Route<Object?> route, Route<Object?>? previousRoute) => _onChange?.call();
}

/// Ignores the second half of a double tap when the first half opened or closed a screen: it would land on whatever
/// is there now, such as the scrim that closes a sheet just opened, or the tab bar under a closed editor.
/// A button that moves others when tapped calls [ignoreSecondTap] itself.
class DoubleTapGuard extends StatefulWidget {
  final ScreenChanges screenChanges;
  final Widget child;

  const DoubleTapGuard({super.key, required this.screenChanges, required this.child});

  static void ignoreSecondTap(BuildContext context) =>
      context.findAncestorStateOfType<_DoubleTapGuardState>()?._ignoreLastSpot();

  @override
  State<DoubleTapGuard> createState() => _DoubleTapGuardState();
}

class _DoubleTapGuardState extends State<DoubleTapGuard> {
  Offset? _lastTap;
  Offset? _deadSpot;
  Timer? _revive;

  @override
  void initState() {
    super.initState();
    widget.screenChanges._onChange = _ignoreLastSpot;
  }

  @override
  void dispose() {
    widget.screenChanges._onChange = null;
    _revive?.cancel();
    super.dispose();
  }

  void _ignoreLastSpot() {
    _deadSpot = _lastTap;
    _revive?.cancel();
    _revive = Timer(_deadSpotDuration, () => _deadSpot = null);
  }

  bool _isIgnored(Offset position) {
    final deadSpot = _deadSpot;
    return deadSpot != null && (position - deadSpot).distance < kDoubleTapSlop;
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (event) => _lastTap = event.position,
    child: _TapFilter(isIgnored: _isIgnored, child: widget.child),
  );
}

typedef _IsIgnored = bool Function(Offset position);

class _TapFilter extends SingleChildRenderObjectWidget {
  final _IsIgnored isIgnored;

  const _TapFilter({required this.isIgnored, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTapFilter(isIgnored);
}

class _RenderTapFilter extends RenderProxyBox {
  final _IsIgnored _isIgnored;

  _RenderTapFilter(this._isIgnored);

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      !_isIgnored(position) && super.hitTest(result, position: position);
}
