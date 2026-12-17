import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'glass_performance.dart';
import 'glass_style.dart';
import 'liquid_lens.dart';
import 'system_settings.dart';
import 'nav_bar_controller.dart';
import 'nav_item.dart';

/// A floating "Liquid Glass" bottom tab bar in the style of iOS 26+.
///
///  * Frosted, saturated glass pill floating above the content
///    (use with [Scaffold.extendBody] so content scrolls underneath).
///  * A selection capsule that, while moving or being dragged, lifts into a
///    liquid glass lens that refracts and magnifies what is behind it
///    (fragment shader on Impeller; blurred-glass fallback elsewhere).
///  * Slide a finger along the bar to scrub between tabs.
///  * Minimizes to a circle showing only the selected tab when its
///    [controller] says so — see [LiquidGlassScrollMinimizer].
///  * Adjustable transparency ([appearance], [backgroundOpacity]) that also
///    follows the iOS Reduce Transparency, Increase Contrast and Reduce
///    Motion settings when [respectSystemSettings] is true.
class LiquidGlassNavBar extends StatefulWidget {
  const LiquidGlassNavBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    this.style,
    this.height = 62,
    this.margin = const EdgeInsets.symmetric(horizontal: 20),
    this.iconSize = 25,
    this.labelStyle,
    this.enableDrag = true,
    this.enableHaptics = true,
    this.enableLens = true,
    this.duration = const Duration(milliseconds: 460),
    this.controller,
    this.minimizedSize = 50,
    this.appearance = LiquidGlassAppearance.clear,
    this.backgroundOpacity,
    this.respectSystemSettings = true,
    this.enableEdgeRefraction = true,
    this.minimizeStyle = LiquidGlassMinimizeStyle.hide,
    this.quality = LiquidGlassQuality.adaptive,
  }) : assert(items.length >= 2, 'Provide at least two tabs');

  final List<LiquidGlassNavItem> items;
  final int currentIndex;

  /// Called with the tapped (or drag-released) index.
  final ValueChanged<int> onTap;

  /// Glass styling. Defaults to [LiquidGlassStyle.fromBrightness] of the theme.
  final LiquidGlassStyle? style;

  /// Bar height, excluding [margin] and the safe area.
  final double height;

  /// Outer margin. The bar sits inside the bottom safe area like iOS does.
  final EdgeInsets margin;

  final double iconSize;

  /// Label style; size 10, weight 500 by default.
  final TextStyle? labelStyle;

  /// Allow sliding a finger along the bar to move the selection.
  final bool enableDrag;

  /// Selection haptic tick when the selection changes.
  final bool enableHaptics;

  /// Show the refracting liquid lens while the selection moves.
  final bool enableLens;

  /// Duration of the move between tabs.
  final Duration duration;

  /// Drives the minimized state. Tapping the minimized bar expands it.
  final LiquidGlassNavBarController? controller;

  /// Diameter of the bar when minimized.
  final double minimizedSize;

  /// Clear, tinted or solid glass — like iOS Settings > Display &
  /// Brightness > Liquid Glass. Apps can expose this as their own setting,
  /// since iOS does not let apps read the system choice.
  final LiquidGlassAppearance appearance;

  /// Opacity of the background tint, 0 (fully see-through) to 1 (opaque).
  /// Overrides the alpha of [LiquidGlassStyle.tint].
  final double? backgroundOpacity;

  /// Follow system accessibility settings:
  ///  * Reduce Transparency → [LiquidGlassAppearance.solid]
  ///  * Increase Contrast → more opaque glass with a visible border
  ///  * Reduce Motion → no liquid lens or stretch
  final bool respectSystemSettings;

  /// Bend the backdrop along the bar's rim like real glass (Impeller only).
  final bool enableEdgeRefraction;

  /// What "minimized" looks like: hidden off screen (default) or a circle.
  final LiquidGlassMinimizeStyle minimizeStyle;

  /// How much of the glass effect to render. [LiquidGlassQuality.adaptive]
  /// (default) steps down on devices that drop frames while the bar animates.
  final LiquidGlassQuality quality;

  @override
  State<LiquidGlassNavBar> createState() => _LiquidGlassNavBarState();
}

class _LiquidGlassNavBarState extends State<LiquidGlassNavBar>
    with TickerProviderStateMixin {
  late final AnimationController _move;
  late final AnimationController _lift;
  late final AnimationController _mini;
  late final CurvedAnimation _miniCurve;
  LiquidGlassNavBarController? _ownController;
  ui.FragmentProgram? _program;

  LiquidGlassNavBarController get _controller =>
      widget.controller ?? (_ownController ??= LiquidGlassNavBarController());

  // Indicator position in tab-index units (0 .. items.length - 1).
  late double _from;
  late double _to;
  bool _dragging = false;
  double _dragPos = 0;

  @override
  void initState() {
    super.initState();
    _from = _to = widget.currentIndex.toDouble();
    _move = AnimationController(vsync: this, duration: widget.duration)
      ..value = 1;
    _lift = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 320),
    );
    _mini = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
      reverseDuration: const Duration(milliseconds: 520),
      value: _controller.isMinimized ? 1 : 0,
    );
    _miniCurve = CurvedAnimation(
      parent: _mini,
      curve: Curves.easeInOutCubic,
      // Springy overshoot when expanding back.
      reverseCurve: Curves.easeOutBack.flipped,
    );
    _controller.addListener(_onMinimizedChanged);
    if (widget.enableLens || widget.enableEdgeRefraction) {
      LiquidGlassLensShader.load().then((p) {
        if (mounted && p != null) setState(() => _program = p);
      });
    }
  }

  @override
  void didUpdateWidget(LiquidGlassNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _move.duration = widget.duration;
    if (widget.controller != oldWidget.controller) {
      (oldWidget.controller ?? _ownController)?.removeListener(
        _onMinimizedChanged,
      );
      _controller.addListener(_onMinimizedChanged);
      _onMinimizedChanged();
    }
    if (widget.currentIndex != oldWidget.currentIndex &&
        !_dragging &&
        widget.currentIndex != _to.round()) {
      _animateTo(widget.currentIndex.toDouble());
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onMinimizedChanged);
    _ownController?.dispose();
    _miniCurve.dispose();
    _mini.dispose();
    _move.dispose();
    _lift.dispose();
    super.dispose();
  }

  void _onMinimizedChanged() {
    if (_controller.isMinimized) {
      _lift.reverse();
      _mini.forward();
    } else {
      _mini.reverse();
    }
  }

  bool get _isMinimizedNow => _mini.value > 0.5 || _controller.isMinimized;

  void _animateTo(double target) {
    _from = _position;
    _to = target;
    _move.forward(from: 0);
  }

  double get _moveT => _move.value.clamp(0.0, 1.0);

  double get _position => _dragging
      ? _dragPos
      : ui.lerpDouble(_from, _to, Curves.easeOutCubic.transform(_moveT))!;

  /// 0..1 — how "lifted" (lens-like) the capsule is right now.
  double get _liftAmount {
    final travel = (_to - _from).abs() > 0.01
        ? math.sin(_moveT * math.pi)
        : 0.0;
    return math.max(Curves.easeOut.transform(_lift.value), travel);
  }

  /// Horizontal stretch while travelling (in tab widths).
  double get _stretch {
    if (_dragging) return 0;
    final distance = (_to - _from).abs();
    if (distance < 0.01) return 0;
    return math.sin(_moveT * math.pi) * math.min(distance, 1.5) * 0.24;
  }

  void _haptic() {
    if (widget.enableHaptics) HapticFeedback.selectionClick();
  }

  void _select(int index) {
    if (index != _to.round() || _dragging) _haptic();
    if (index != widget.currentIndex) widget.onTap(index);
    _animateTo(index.toDouble());
  }

  double _tabWidth(double barWidth) => barWidth / widget.items.length;

  int _indexAt(double dx, double barWidth) =>
      (dx / _tabWidth(barWidth)).floor().clamp(0, widget.items.length - 1);

  // ---- gestures -----------------------------------------------------------

  void _onDragStart(DragStartDetails d, double barWidth) {
    if (!widget.enableDrag) return;
    _move.stop();
    _from = _to = _position;
    setState(() {
      _dragging = true;
      // Grab the capsule under the finger, iOS style.
      _dragPos = (d.localPosition.dx / _tabWidth(barWidth) - 0.5).clamp(
        0.0,
        widget.items.length - 1.0,
      );
    });
    _lift.forward();
  }

  void _onDragUpdate(DragUpdateDetails d, double barWidth) {
    if (!_dragging) return;
    final next = (_dragPos + d.delta.dx / _tabWidth(barWidth)).clamp(
      0.0,
      widget.items.length - 1.0,
    );
    if (next.round() != _dragPos.round()) _haptic();
    setState(() => _dragPos = next);
  }

  void _onDragEnd(DragEndDetails d, double barWidth) {
    if (!_dragging) return;
    final projected =
        _dragPos + d.velocity.pixelsPerSecond.dx / _tabWidth(barWidth) * 0.08;
    final target = projected.round().clamp(0, widget.items.length - 1);
    final from = _dragPos;
    setState(() => _dragging = false);
    _from = from;
    if (target != widget.currentIndex) widget.onTap(target);
    _to = target.toDouble();
    _move.forward(from: 0);
    _lift.reverse();
  }

  void _onDragCancel() {
    if (!_dragging) return;
    _onDragEnd(DragEndDetails(), 1);
  }

  // ---- build --------------------------------------------------------------

  LiquidGlassStyle _resolveStyle(
    BuildContext context,
    bool reduceTransparency,
    LiquidGlassQuality quality,
  ) {
    var style =
        widget.style ??
        LiquidGlassStyle.fromBrightness(Theme.of(context).brightness);
    if (widget.backgroundOpacity != null) {
      style = style.withBackgroundOpacity(widget.backgroundOpacity!);
    }
    if (quality == LiquidGlassQuality.low) {
      // No backdrop at all: compensate for the missing blur with a denser
      // fill so content behind stays out of the way of the labels.
      style = style.copyWith(
        blurSigma: 0,
        saturation: 1,
        tint: style.tint.withValues(alpha: math.max(style.tint.a, 0.9)),
      );
    }
    final system = widget.respectSystemSettings;
    return style.resolve(
      appearance: system && reduceTransparency
          ? LiquidGlassAppearance.solid
          : widget.appearance,
      highContrast: system && MediaQuery.highContrastOf(context),
    );
  }

  bool _reduceMotion(BuildContext context) =>
      widget.respectSystemSettings && MediaQuery.disableAnimationsOf(context);

  /// Gap between the bar and the screen bottom.
  ///
  /// iOS floats the bar inside the home-indicator safe area, overlapping it.
  /// Android's gesture handle sits in the middle of its (smaller) inset, so
  /// the bar has to clear the whole inset there.
  double _bottomGap(BuildContext context) {
    final inset = MediaQuery.paddingOf(context).bottom;
    return switch (Theme.of(context).platform) {
      TargetPlatform.iOS || TargetPlatform.macOS => math.max(8.0, inset - 14),
      _ => inset + 8,
    };
  }

  bool _lensAllowed = true;
  bool _edgeAllowed = true;
  bool _shaderAllowed = true;

  @override
  Widget build(BuildContext context) {
    if (widget.quality != LiquidGlassQuality.adaptive) {
      return _buildWithSystem(context, widget.quality);
    }
    return ValueListenableBuilder<LiquidGlassQuality>(
      valueListenable: LiquidGlassPerformance.instance.level,
      builder: (context, quality, _) => _buildWithSystem(context, quality),
    );
  }

  Widget _buildWithSystem(BuildContext context, LiquidGlassQuality quality) {
    if (widget.respectSystemSettings) {
      return ValueListenableBuilder<bool>(
        valueListenable: LiquidGlassSystemSettings.reduceTransparency,
        builder: (context, reduce, _) => _buildRoot(context, reduce, quality),
      );
    }
    return _buildRoot(context, false, quality);
  }

  Widget _buildRoot(
    BuildContext context,
    bool reduceTransparency,
    LiquidGlassQuality quality,
  ) {
    final style = _resolveStyle(context, reduceTransparency, quality);
    _shaderAllowed = quality == LiquidGlassQuality.high;
    _edgeAllowed =
        _shaderAllowed &&
        widget.enableEdgeRefraction &&
        style.blurSigma > 0 &&
        !(widget.respectSystemSettings && reduceTransparency);
    _lensAllowed =
        widget.enableLens &&
        !_reduceMotion(context) &&
        (style.blurSigma > 0 || quality == LiquidGlassQuality.low) &&
        !(widget.respectSystemSettings && reduceTransparency);
    final bottom = widget.margin.bottom + _bottomGap(context);

    return Padding(
      padding: widget.margin.copyWith(bottom: bottom),
      child: SizedBox(
        height: widget.height,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final fullWidth = constraints.maxWidth;
            return AnimatedBuilder(
              animation: Listenable.merge([_move, _lift, _mini]),
              builder: (context, _) {
                if (widget.quality == LiquidGlassQuality.adaptive &&
                    (_move.isAnimating ||
                        _lift.isAnimating ||
                        _mini.isAnimating)) {
                  LiquidGlassPerformance.instance.noteActivity();
                }
                final m = _miniCurve.value;
                if (widget.minimizeStyle == LiquidGlassMinimizeStyle.hide) {
                  // Fully hidden: paint nothing, so its backdrop filters
                  // cost nothing either.
                  if (m >= 1 && _controller.isMinimized) {
                    return const SizedBox.expand();
                  }
                  // Slide fully below the screen edge, shadow included.
                  final travel = widget.height + bottom + 32;
                  return Transform.translate(
                    offset: Offset(0, m * travel),
                    child: IgnorePointer(
                      ignoring: _controller.isMinimized,
                      child: _buildGestures(
                        fullWidth,
                        _buildBar(style, fullWidth, widget.height, 0),
                      ),
                    ),
                  );
                }
                final barW = ui.lerpDouble(fullWidth, widget.minimizedSize, m)!;
                final barH = ui.lerpDouble(
                  widget.height,
                  widget.minimizedSize,
                  m,
                )!;
                return Align(
                  alignment: Alignment.bottomLeft,
                  child: SizedBox(
                    width: barW,
                    height: barH,
                    child: _isMinimizedNow
                        ? _buildMinimizedGestures(
                            _buildBar(style, fullWidth, barH, m),
                          )
                        : _buildGestures(
                            fullWidth,
                            _buildBar(style, fullWidth, barH, m),
                          ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildMinimizedGestures(Widget child) {
    return Semantics(
      button: true,
      label: widget.items[widget.currentIndex].label,
      onTapHint: 'Expand tab bar',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          _haptic();
          _controller.expand();
        },
        child: child,
      ),
    );
  }

  Widget _buildGestures(double barWidth, Widget child) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down,
      onTapDown: (_) => _lift.forward(),
      onTapCancel: () => _lift.reverse(),
      onTapUp: (d) {
        _lift.reverse();
        _select(_indexAt(d.localPosition.dx, barWidth));
      },
      onHorizontalDragStart: (d) => _onDragStart(d, barWidth),
      onHorizontalDragUpdate: (d) => _onDragUpdate(d, barWidth),
      onHorizontalDragEnd: (d) => _onDragEnd(d, barWidth),
      onHorizontalDragCancel: _onDragCancel,
      child: child,
    );
  }

  /// [m] is the minimize progress: 0 = full bar, 1 = circle.
  Widget _buildBar(
    LiquidGlassStyle style,
    double barWidth,
    double barH,
    double m,
  ) {
    final tabWidth = _tabWidth(barWidth);
    final pos = _position;
    final lift = m > 0.01 || !_lensAllowed ? 0.0 : _liftAmount;
    final stretch = _lensAllowed ? _stretch : 0.0;
    final h = widget.height;
    final radius = BorderRadius.circular(barH / 2);
    final fullOpacity = (1 - m * 1.8).clamp(0.0, 1.0);
    final miniOpacity = ((m - 0.35) / 0.65).clamp(0.0, 1.0);

    // Resting capsule: a compact pill centered in the selected tab slot.
    // Keeps clear breathing room around the icon/label instead of nearly
    // filling the bar height and bleeding into neighbouring tab slots.
    const horizontalInset = 3.0;
    const verticalInset = 7.0;
    final restW = math.min(tabWidth * 0.78, barWidth - horizontalInset * 2);
    final restH = math.max(0.0, h - verticalInset * 2);
    final cx = (pos + 0.5) * tabWidth;
    final restLeft = (cx - restW / 2).clamp(
      horizontalInset,
      barWidth - horizontalInset - restW,
    );

    // Lifted lens: grows beyond the bar and stretches while travelling.
    final lensW = restW * (1 + 0.22 * lift) + stretch * tabWidth;
    final lensH = restH * (1 + 0.14 * lift);
    final lensRect = Rect.fromCenter(
      center: Offset(restLeft + restW / 2, h / 2),
      width: lensW,
      height: lensH,
    );

    final dark =
        style == LiquidGlassStyle.dark ||
        ThemeData.estimateBrightnessForColor(style.tint) == Brightness.dark;
    final selected = widget.items[widget.currentIndex];
    final rimWidth = math.min(18.0, barH / 2);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // The glass bar itself.
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: [
                BoxShadow(
                  color: style.shadowColor,
                  blurRadius: 22,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: style.needsBackdrop
                  ? BackdropFilter(
                      filter: style.backdropFilter(),
                      child: ColoredBox(
                        color: style.tint,
                        child: const SizedBox.expand(),
                      ),
                    )
                  : ColoredBox(
                      color: style.tint,
                      child: const SizedBox.expand(),
                    ),
            ),
          ),
        ),
        // Refraction band along the rim. It must sit outside the bar's own
        // BackdropFilter so its backdrop is in screen coordinates.
        if (_edgeAllowed && _program != null)
          Positioned.fill(
            child: IgnorePointer(
              child: LiquidGlassLens(
                program: _program,
                strength: 1,
                dark: dark,
                // Dispersion shows up more against dark content.
                chroma: dark ? 2.5 : 1.5,
                magnification: 0,
                rimWidth: rimWidth,
                // Kept under ~0.4× the band width so the inward bend stays
                // monotonic; more would fold edges into repeating stripes.
                bend: rimWidth * 0.38,
              ),
            ),
          ),
        // Tabs and selection capsule sit above the refraction band: the
        // glass bends what is behind it, not its own content.
        Positioned.fill(
          child: ClipRRect(
            borderRadius: radius,
            child: Stack(
              children: [
                if (fullOpacity > 0)
                  // Laid out at full size so it is clipped, not
                  // squashed, while the bar shrinks.
                  OverflowBox(
                    alignment: Alignment.bottomLeft,
                    minWidth: barWidth,
                    maxWidth: barWidth,
                    minHeight: h,
                    maxHeight: h,
                    child: Opacity(
                      opacity: fullOpacity,
                      child: Stack(
                        children: [
                          // Resting selection capsule (fades as it lifts).
                          Positioned(
                            left: restLeft,
                            top: verticalInset,
                            width: restW,
                            height: restH,
                            child: Opacity(
                              opacity: (1 - lift * 1.6).clamp(0.0, 1.0),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: style.indicatorColor,
                                  borderRadius: BorderRadius.circular(
                                    restH / 2,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Row(
                            children: [
                              for (var i = 0; i < widget.items.length; i++)
                                Expanded(child: _buildTab(i, pos, lift, style)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                if (miniOpacity > 0)
                  Center(
                    child: Opacity(
                      opacity: miniOpacity,
                      child: Transform.scale(
                        scale: 0.7 + 0.3 * miniOpacity,
                        child: Icon(
                          selected.selectedIcon ?? selected.icon,
                          size: widget.iconSize,
                          color: style.selectedItemColor,
                        ),
                      ),
                    ),
                  ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _GlassRimPainter(
                        radius: barH / 2,
                        highlight: style.borderHighlight,
                        shadow: style.borderShadow,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        // The liquid lens, painted over the bar so it refracts the icons too.
        if (lift > 0.01)
          Positioned.fromRect(
            rect: lensRect,
            child: IgnorePointer(
              child: LiquidGlassLens(
                program: _shaderAllowed ? _program : null,
                strength: lift,
                dark: dark,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(lensH / 2),
                    // Without shader filters (Skia, web) the lens is a bright
                    // glass capsule; blurring would smear the icons under it.
                    color: !_shaderAllowed || _program == null
                        ? Color.fromRGBO(
                            255,
                            255,
                            255,
                            (dark ? 0.14 : 0.4) * lift,
                          )
                        : null,
                    border: Border.all(
                      color: style.borderHighlight.withValues(
                        alpha: style.borderHighlight.a * lift,
                      ),
                      width: 1,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildTab(int index, double pos, double lift, LiquidGlassStyle style) {
    final item = widget.items[index];
    // 1 when the indicator is on this tab, fading to 0 one tab away.
    final selectedness = (1 - (pos - index).abs()).clamp(0.0, 1.0);
    final color = Color.lerp(
      style.unselectedItemColor,
      style.selectedItemColor,
      selectedness,
    )!;
    final labelStyle =
        (widget.labelStyle ??
                const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.1,
                ))
            .copyWith(color: color);

    return Semantics(
      selected: selectedness > 0.5,
      button: true,
      label: item.label,
      excludeSemantics: true,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(item.iconFor(selectedness), size: widget.iconSize, color: color),
          const SizedBox(height: 2),
          Text(
            item.label,
            style: labelStyle,
            maxLines: 1,
            overflow: TextOverflow.clip,
          ),
        ],
      ),
    );
  }
}

/// Thin specular rim around the bar: bright on top, faintly dark below.
class _GlassRimPainter extends CustomPainter {
  _GlassRimPainter({
    required this.radius,
    required this.highlight,
    required this.shadow,
  });

  final double radius;
  final Color highlight;
  final Color shadow;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(0.5),
      Radius.circular(radius),
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = ui.Gradient.linear(
        Offset(size.width / 2, 0),
        Offset(size.width / 2, size.height),
        [highlight, shadow],
      );
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(_GlassRimPainter old) =>
      old.radius != radius ||
      old.highlight != highlight ||
      old.shadow != shadow;
}
