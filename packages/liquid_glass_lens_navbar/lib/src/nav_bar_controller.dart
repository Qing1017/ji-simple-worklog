import 'package:flutter/widgets.dart';

/// How a [LiquidGlassNavBar] gets out of the way when minimized.
enum LiquidGlassMinimizeStyle {
  /// Slides the whole bar down off screen.
  hide,

  /// Shrinks into a circle in the corner showing the selected tab
  /// (iOS 26 `tabBarMinimizeBehavior`). Tapping it expands the bar.
  circle,
}

/// Controls the minimized state of a [LiquidGlassNavBar].
///
/// Pass the same controller to the bar and to a [LiquidGlassScrollMinimizer]
/// wrapping the scrollable body to get iOS 26 "minimize on scroll down".
class LiquidGlassNavBarController extends ChangeNotifier {
  LiquidGlassNavBarController({bool minimized = false})
    // ignore: prefer_initializing_formals
    : _minimized = minimized;

  bool _minimized;

  bool get isMinimized => _minimized;

  set isMinimized(bool value) {
    if (value == _minimized) return;
    _minimized = value;
    notifyListeners();
  }

  void minimize() => isMinimized = true;

  void expand() => isMinimized = false;
}

/// Minimizes the tab bar when [child] scrolls down and expands it again when
/// it scrolls up or reaches the top.
class LiquidGlassScrollMinimizer extends StatefulWidget {
  const LiquidGlassScrollMinimizer({
    super.key,
    required this.controller,
    required this.child,
    this.threshold = 24,
  });

  final LiquidGlassNavBarController controller;

  /// Scroll distance in one direction needed before the bar toggles.
  final double threshold;

  final Widget child;

  @override
  State<LiquidGlassScrollMinimizer> createState() =>
      _LiquidGlassScrollMinimizerState();
}

class _LiquidGlassScrollMinimizerState
    extends State<LiquidGlassScrollMinimizer> {
  double _accumulated = 0;
  bool _changing = false;
  // Set when something else (e.g. a tap on the bar) expands it: momentum
  // from an earlier fling must not minimize it again until the next drag.
  bool _waitForDrag = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(LiquidGlassScrollMinimizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    if (_changing) return;
    _accumulated = 0;
    _waitForDrag = !widget.controller.isMinimized;
  }

  void _set(bool minimized) {
    _changing = true;
    widget.controller.isMinimized = minimized;
    _changing = false;
  }

  bool _onNotification(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    if (n is ScrollStartNotification && n.dragDetails != null) {
      _waitForDrag = false;
    }
    if (n is! ScrollUpdateNotification) return false;

    final delta = n.scrollDelta ?? 0;
    if (n.metrics.pixels <= n.metrics.minScrollExtent) {
      _accumulated = 0;
      _set(false);
      return false;
    }
    if (_waitForDrag) return false;
    // Ignore overscroll bounce at the bottom.
    if (n.metrics.pixels >= n.metrics.maxScrollExtent && delta < 0) {
      return false;
    }
    if (delta.sign != _accumulated.sign) _accumulated = 0;
    _accumulated += delta;
    if (_accumulated > widget.threshold) {
      _set(true);
    } else if (_accumulated < -widget.threshold) {
      _set(false);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: _onNotification,
      child: widget.child,
    );
  }
}
