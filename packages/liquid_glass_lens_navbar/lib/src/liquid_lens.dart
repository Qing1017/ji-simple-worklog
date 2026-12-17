// ignore_for_file: prefer_initializing_formals

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Loads and caches the liquid lens fragment program.
///
/// Resolves to null where shader image filters are unavailable (Skia, web,
/// tests), in which case [LiquidGlassLens] falls back to a blurred capsule.
class LiquidGlassLensShader {
  LiquidGlassLensShader._();

  static Future<ui.FragmentProgram?>? _program;

  static Future<ui.FragmentProgram?> load() {
    return _program ??= () async {
      if (kIsWeb || !ui.ImageFilter.isShaderFilterSupported) return null;
      try {
        return await ui.FragmentProgram.fromAsset(
          'packages/liquid_glass_lens_navbar/shaders/liquid_lens.frag',
        );
      } catch (e) {
        debugPrint(
          'liquid_glass_lens_navbar: liquid lens shader unavailable ($e)',
        );
        return null;
      }
    }();
  }
}

/// A capsule of "liquid glass" that refracts and magnifies whatever is
/// painted behind it.
class LiquidGlassLens extends SingleChildRenderObjectWidget {
  const LiquidGlassLens({
    super.key,
    required this.program,
    required this.strength,
    required this.dark,
    this.chroma = 3,
    this.magnification = 0.12,
    this.rimWidth,
    this.bend,
    this.fallbackFilter,
    super.child,
  });

  final ui.FragmentProgram? program;

  /// 0..1 refraction / magnification strength.
  final double strength;

  final bool dark;

  /// Chromatic aberration at the rim, in logical pixels.
  final double chroma;

  /// Interior zoom at full [strength] (0.12 = 12%). Use 0 for edge-only
  /// refraction, e.g. on a bar.
  final double magnification;

  /// Width of the refracting band along the edge, in logical pixels.
  /// Defaults to half the shortest side (the whole lens bends).
  final double? rimWidth;

  /// How far light bends at the very edge, in logical pixels. Positive
  /// samples inward (lens-like); negative samples from just outside the
  /// edge, which stays artifact-free however wide the band is.
  /// Defaults to 22% of half the shortest side.
  final double? bend;

  /// Backdrop filter used when [program] is null.
  final ui.ImageFilter? fallbackFilter;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderLiquidGlassLens(
        program: program,
        strength: strength,
        dark: dark,
        chroma: chroma,
        magnification: magnification,
        rimWidth: rimWidth,
        bend: bend,
        fallbackFilter: fallbackFilter,
        devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderLiquidGlassLens renderObject,
  ) {
    renderObject
      ..program = program
      ..strength = strength
      ..dark = dark
      ..chroma = chroma
      ..magnification = magnification
      ..rimWidth = rimWidth
      ..bend = bend
      ..fallbackFilter = fallbackFilter
      ..devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
  }
}

class RenderLiquidGlassLens extends RenderProxyBox {
  RenderLiquidGlassLens({
    required ui.FragmentProgram? program,
    required double strength,
    required bool dark,
    required double chroma,
    required double magnification,
    required double? rimWidth,
    required double? bend,
    required ui.ImageFilter? fallbackFilter,
    required double devicePixelRatio,
  }) : _program = program,
       _strength = strength,
       _dark = dark,
       _chroma = chroma,
       _magnification = magnification,
       _rimWidth = rimWidth,
       _bend = bend,
       _fallbackFilter = fallbackFilter,
       _dpr = devicePixelRatio;

  ui.FragmentProgram? _program;
  ui.FragmentShader? _shader;
  set program(ui.FragmentProgram? v) {
    if (v == _program) return;
    _program = v;
    _shader?.dispose();
    _shader = null;
    markNeedsPaint();
  }

  double _strength;
  set strength(double v) {
    if (v == _strength) return;
    _strength = v;
    markNeedsPaint();
  }

  bool _dark;
  set dark(bool v) {
    if (v == _dark) return;
    _dark = v;
    markNeedsPaint();
  }

  double _chroma;
  set chroma(double v) {
    if (v == _chroma) return;
    _chroma = v;
    markNeedsPaint();
  }

  double _magnification;
  set magnification(double v) {
    if (v == _magnification) return;
    _magnification = v;
    markNeedsPaint();
  }

  double? _rimWidth;
  set rimWidth(double? v) {
    if (v == _rimWidth) return;
    _rimWidth = v;
    markNeedsPaint();
  }

  double? _bend;
  set bend(double? v) {
    if (v == _bend) return;
    _bend = v;
    markNeedsPaint();
  }

  ui.ImageFilter? _fallbackFilter;
  set fallbackFilter(ui.ImageFilter? v) {
    if (v == _fallbackFilter) return;
    _fallbackFilter = v;
    markNeedsPaint();
  }

  double _dpr;
  set devicePixelRatio(double v) {
    if (v == _dpr) return;
    _dpr = v;
    markNeedsPaint();
  }

  final LayerHandle<ClipRRectLayer> _clip = LayerHandle<ClipRRectLayer>();
  final LayerHandle<BackdropFilterLayer> _backdrop =
      LayerHandle<BackdropFilterLayer>();

  @override
  bool get alwaysNeedsCompositing => true;

  ui.ImageFilter? _buildFilter() {
    final program = _program;
    if (program == null) return _fallbackFilter;
    final shader = _shader ??= program.fragmentShader();
    // The backdrop texture is laid out in global physical pixels.
    final origin = localToGlobal(Offset.zero) * _dpr;
    final w = size.width * _dpr, h = size.height * _dpr;
    final half = size.shortestSide / 2;
    // Index 0/1 (u_size) are populated by the engine.
    shader
      ..setFloat(2, origin.dx)
      ..setFloat(3, origin.dy)
      ..setFloat(4, w)
      ..setFloat(5, h)
      ..setFloat(6, half * _dpr)
      ..setFloat(7, _strength.clamp(0.0, 1.0))
      ..setFloat(8, _chroma * _dpr)
      ..setFloat(9, _dark ? 1 : 0)
      ..setFloat(10, _magnification)
      ..setFloat(11, (_rimWidth ?? half) * _dpr)
      ..setFloat(12, (_bend ?? half * 0.22) * _dpr);
    return ui.ImageFilter.shader(shader);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final filter = _buildFilter();
    if (filter == null || size.isEmpty) {
      _clip.layer = null;
      _backdrop.layer = null;
      super.paint(context, offset);
      return;
    }
    final bounds = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      bounds,
      Radius.circular(size.shortestSide / 2),
    );
    _clip.layer = context.pushClipRRect(
      needsCompositing,
      offset,
      bounds,
      rrect,
      (context, offset) {
        final layer = (_backdrop.layer ??= BackdropFilterLayer())
          ..filter = filter;
        context.pushLayer(layer, super.paint, offset);
      },
      oldLayer: _clip.layer,
    );
  }

  @override
  void dispose() {
    _clip.layer = null;
    _backdrop.layer = null;
    _shader?.dispose();
    super.dispose();
  }
}
