import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// How see-through the glass is, mirroring iOS 26.1+
/// Settings > Display & Brightness > Liquid Glass.
enum LiquidGlassAppearance {
  /// More transparent, reveals the content beneath (iOS default).
  clear,

  /// More opaque with stronger contrast.
  tinted,

  /// No transparency at all — used for the system "Reduce Transparency".
  solid,
}

/// Visual configuration of the glass material used by [LiquidGlassNavBar].
@immutable
class LiquidGlassStyle {
  const LiquidGlassStyle({
    required this.tint,
    required this.indicatorColor,
    required this.selectedItemColor,
    required this.unselectedItemColor,
    required this.borderHighlight,
    required this.borderShadow,
    this.blurSigma = 24,
    this.saturation = 1.7,
    this.shadowColor = const Color(0x33000000),
  });

  /// Translucent tint laid over the blurred backdrop.
  final Color tint;

  /// Fill of the floating capsule behind the selected tab.
  final Color indicatorColor;

  /// Icon/label color of the selected tab.
  final Color selectedItemColor;

  /// Icon/label color of unselected tabs.
  final Color unselectedItemColor;

  /// Specular highlight color of the glass rim (top edge).
  final Color borderHighlight;

  /// Darker rim color (bottom edge).
  final Color borderShadow;

  /// Backdrop blur strength.
  final double blurSigma;

  /// Backdrop saturation boost (1 = unchanged). Gives glass its vivid look.
  final double saturation;

  /// Drop shadow under the floating bar.
  final Color shadowColor;

  /// Light glass, matching iOS 26 light mode (App Store style).
  static const LiquidGlassStyle light = LiquidGlassStyle(
    tint: Color(0x4DFFFFFF),
    indicatorColor: Color(0x1A000000),
    selectedItemColor: Color(0xFF0A84FF),
    unselectedItemColor: Color(0xFF1C1C1E),
    blurSigma: 10,
    saturation: 1.8,
    borderHighlight: Color(0xCCFFFFFF),
    borderShadow: Color(0x12000000),
    shadowColor: Color(0x1F000000),
  );

  /// Dark glass, matching iOS 26 dark mode.
  static const LiquidGlassStyle dark = LiquidGlassStyle(
    tint: Color(0x591C1C1E),
    blurSigma: 10,
    saturation: 1.8,
    indicatorColor: Color(0x29FFFFFF),
    selectedItemColor: Color(0xFFFFFFFF),
    unselectedItemColor: Color(0xF2EBEBF5),
    borderHighlight: Color(0x40FFFFFF),
    borderShadow: Color(0x33000000),
    shadowColor: Color(0x59000000),
  );

  /// Picks [light] or [dark] from [brightness].
  static LiquidGlassStyle fromBrightness(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  LiquidGlassStyle copyWith({
    Color? tint,
    Color? indicatorColor,
    Color? selectedItemColor,
    Color? unselectedItemColor,
    Color? borderHighlight,
    Color? borderShadow,
    double? blurSigma,
    double? saturation,
    Color? shadowColor,
  }) {
    return LiquidGlassStyle(
      tint: tint ?? this.tint,
      indicatorColor: indicatorColor ?? this.indicatorColor,
      selectedItemColor: selectedItemColor ?? this.selectedItemColor,
      unselectedItemColor: unselectedItemColor ?? this.unselectedItemColor,
      borderHighlight: borderHighlight ?? this.borderHighlight,
      borderShadow: borderShadow ?? this.borderShadow,
      blurSigma: blurSigma ?? this.blurSigma,
      saturation: saturation ?? this.saturation,
      shadowColor: shadowColor ?? this.shadowColor,
    );
  }

  /// Returns this style with the background tint at [opacity] (0..1).
  LiquidGlassStyle withBackgroundOpacity(double opacity) =>
      copyWith(tint: tint.withValues(alpha: opacity.clamp(0.0, 1.0)));

  /// Adapts this style to an [appearance] and the system "Increase Contrast"
  /// setting.
  LiquidGlassStyle resolve({
    LiquidGlassAppearance appearance = LiquidGlassAppearance.clear,
    bool highContrast = false,
  }) {
    var style = this;
    switch (appearance) {
      case LiquidGlassAppearance.clear:
        break;
      case LiquidGlassAppearance.tinted:
        style = style.copyWith(
          tint: tint.withValues(alpha: math.max(tint.a, 0.9)),
          blurSigma: math.max(blurSigma, 24),
          unselectedItemColor: unselectedItemColor.withValues(alpha: 1),
          indicatorColor: indicatorColor.withValues(
            alpha: math.min(indicatorColor.a * 1.6, 1),
          ),
        );
      case LiquidGlassAppearance.solid:
        style = style.copyWith(
          tint: tint.withValues(alpha: 1),
          unselectedItemColor: unselectedItemColor.withValues(alpha: 1),
          blurSigma: 0,
          saturation: 1,
        );
    }
    if (highContrast) {
      final isDark =
          ThemeData.estimateBrightnessForColor(style.tint) == Brightness.dark;
      final edge = isDark ? const Color(0x99FFFFFF) : const Color(0x73000000);
      style = style.copyWith(
        tint: style.tint.withValues(alpha: math.max(style.tint.a, 0.97)),
        unselectedItemColor: style.unselectedItemColor.withValues(alpha: 1),
        borderHighlight: edge,
        borderShadow: edge,
      );
    }
    return style;
  }

  /// Whether a backdrop filter is needed at all. Without blur or saturation
  /// the tint alone is identical and far cheaper.
  bool get needsBackdrop => blurSigma > 0 || saturation != 1.0;

  /// Blur composed with a saturation boost, applied to the backdrop.
  ui.ImageFilter backdropFilter() {
    final blur = ui.ImageFilter.blur(
      sigmaX: blurSigma,
      sigmaY: blurSigma,
      tileMode: TileMode.clamp,
    );
    if (blurSigma <= 0) {
      return ui.ColorFilter.matrix(_saturationMatrix(saturation));
    }
    if (saturation == 1.0) return blur;
    return ui.ImageFilter.compose(
      outer: blur,
      inner: ui.ColorFilter.matrix(_saturationMatrix(saturation)),
    );
  }

  static List<double> _saturationMatrix(double s) {
    const lr = 0.2126, lg = 0.7152, lb = 0.0722;
    final inv = 1 - s;
    final r = inv * lr, g = inv * lg, b = inv * lb;
    return <double>[
      r + s, g, b, 0, 0, //
      r, g + s, b, 0, 0, //
      r, g, b + s, 0, 0, //
      0, 0, 0, 1, 0, //
    ];
  }
}
