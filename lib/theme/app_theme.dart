import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 全局设计令牌。Widget 里只允许引用这里的常量或 colorScheme，
/// 不允许写死品牌色。
abstract final class AppTheme {
  static const Color defaultSeed = Color(0xFF12B886);

  static const Color canvas = Color(0xFFF5F6F8);
  static const Color cardSurface = Colors.white;
  static const Color titleColor = Color(0xFF1F2933);
  static const Color subtitleColor = Color(0xFF9AA0A6);
  static const Color dividerColor = Color(0xFFEDEFF2);
  static const Color fieldFill = Color(0xFFF3F4F6);

  /// 日历上方时长块的固定蓝，避免与主题色混淆。
  static const Color blockTime = Color(0xFF2E9BD6);

  /// 扣款、删除等语义色。
  static const Color danger = Color(0xFFE5484D);

  static const double radiusCard = 12;
  static const double radiusButton = 12;
  static const double radiusChip = 10;

  /// 浅色主色上的深色前景（按钮文字、图标）。
  static const Color onPrimaryDark = Color(0xFF111827);

  /// 用户从调色盘选出的原始颜色 → 可用主题色。
  ///
  /// 防「纯白隐身」：饱和度低于 20% 抬到 20%，亮度收进 30%–86%。
  /// 纯白/纯黑/灰色会被拉回一个有彩度、可辨识的色相，避免主色按钮、
  /// 高亮数字、图表线与浅灰背景融为一体。
  static Color normalizeSeed(Color seed) {
    final HSLColor hsl = HSLColor.fromColor(seed);
    final double saturation = hsl.saturation < 0.20 ? 0.20 : hsl.saturation;
    final double lightness = hsl.lightness.clamp(0.30, 0.86).toDouble();
    return hsl.withSaturation(saturation).withLightness(lightness).toColor();
  }

  /// 主色上的前景色：亮底用深色字，暗底用白字（对比度兜底）。
  static Color onPrimaryFor(Color primary) {
    return primary.computeLuminance() > 0.55 ? onPrimaryDark : Colors.white;
  }

  /// 颜色 → `#RRGGBB`（持久化用）。
  static String hexOf(Color color) {
    final int rgb = color.toARGB32() & 0xFFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  /// 兼容两种历史格式：`#RRGGBB` 与旧版的 ARGB 十进制字符串。
  static Color? parseColor(String? raw) {
    if (raw == null) return null;
    final String value = raw.trim();
    if (value.isEmpty) return null;
    if (value.startsWith('#')) {
      final int? rgb = int.tryParse(value.substring(1), radix: 16);
      return rgb == null ? null : Color(0xFF000000 | (rgb & 0xFFFFFF));
    }
    final int? argb = int.tryParse(value);
    return argb == null ? null : Color(argb);
  }

  /// 图表多段配色：主色 + 同族变体，最多 6 段。
  static List<Color> chartPalette(Color primary, int count) {
    final hsl = HSLColor.fromColor(primary);
    return <Color>[
      for (var i = 0; i < count; i++)
        if (i == 0)
          primary
        else
          hsl
              .withHue((hsl.hue + i * 34) % 360)
              .withSaturation(
                (hsl.saturation * 0.92).clamp(0.35, 1.0).toDouble(),
              )
              .withLightness(
                (hsl.lightness + (i.isOdd ? 0.08 : -0.05))
                    .clamp(0.32, 0.72)
                    .toDouble(),
              )
              .toColor(),
    ];
  }

  static ThemeData light(Color seed) {
    final Color base = normalizeSeed(seed);
    final ColorScheme seeded = ColorScheme.fromSeed(
      seedColor: base,
      brightness: Brightness.light,
    );
    // 直接把用户选的颜色当 primary，避免 fromSeed 擅自调深/调浅；
    // 前景色按亮度自动选择，杜绝白底白字。
    final ColorScheme scheme = seeded.copyWith(
      primary: base,
      onPrimary: onPrimaryFor(base),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.transparent,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        // 内容滚到标题下时不染一层灰，避免状态栏区域出现「割裂」色带。
        scrolledUnderElevation: 0,
        // AppBar 背景透明时，Flutter 默认按“深色背景”推断状态栏图标为白色，
        // 在本 App 的浅灰画布上等于看不见。这里固定为深色图标 + 透明栏。
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
          systemStatusBarContrastEnforced: false,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness: Brightness.dark,
          systemNavigationBarContrastEnforced: false,
        ),
        centerTitle: true,
        foregroundColor: titleColor,
        titleTextStyle: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: titleColor,
        ),
      ),
      cardTheme: CardThemeData(
        color: cardSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusCard),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: dividerColor,
        thickness: 0.6,
        space: 0.6,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusButton),
          ),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          textStyle: const TextStyle(fontSize: 13),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: fieldFill,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusButton),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusButton),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusButton),
          borderSide: BorderSide(color: scheme.primary, width: 1.2),
        ),
        hintStyle: const TextStyle(fontSize: 14, color: subtitleColor),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusButton),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: Colors.white,
        elevation: 2,
        shape: const CircleBorder(),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          textStyle: WidgetStatePropertyAll(
            const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radiusButton),
            ),
          ),
        ),
      ),
    );
  }
}
