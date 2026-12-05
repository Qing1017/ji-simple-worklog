import 'dart:io';

void main() {
  _patchProvider();
  _patchCard();
  _patchCalendar();
  _patchThemePage();
  stdout.writeln('patched');
}

void _replace(String path, String from, String to) {
  final File file = File(path);
  String text = file.readAsStringSync();
  if (!text.contains(from)) {
    throw StateError('pattern not found in $path:\n$from');
  }
  text = text.replaceFirst(from, to);
  file.writeAsStringSync(text);
  stdout.writeln('  ok: $path');
}

void _patchProvider() {
  _replace(
    'lib/providers/calendar_background_provider.dart',
    'const CalendarBackgroundState({this.imagePath, this.opacity = 0.45});',
    'const CalendarBackgroundState({this.imagePath, this.opacity = 0.55});',
  );
  _replace(
    'lib/providers/calendar_background_provider.dart',
    "(double.tryParse(rawOpacity ?? '') ?? 0.45)",
    "(double.tryParse(rawOpacity ?? '') ?? 0.55)",
  );
  _replace(
    'lib/providers/calendar_background_provider.dart',
    'ref.watch(calendarBackgroundProvider).valueOrNull?.opacity ?? 0.45;',
    'ref.watch(calendarBackgroundProvider).valueOrNull?.opacity ?? 0.55;',
  );
}

void _patchCard() {
  _replace(
    'lib/features/worklog/work_log_page.dart',
    '    // 图片越清晰白蒙层越淡，但最低保留 56% 白，深色日期文字对比度始终足够。\n'
        '    final double scrim = 0.90 - 0.34 * value;',
    '    // 强度 0 时几乎纯白（0.86），强度 1 时只留 16% 白，图片清晰可见；\n'
        '    // 日期文字另有白色描边（shadow）兜底，图像再花也不会糊住数字。\n'
        '    final double scrim = (0.86 - 0.70 * value).clamp(0.10, 0.86).toDouble();',
  );
  _replace(
    'lib/features/worklog/work_log_page.dart',
    'imageFilter: ui.ImageFilter.blur(sigmaX: 7, sigmaY: 7),',
    'imageFilter: ui.ImageFilter.blur(sigmaX: 4.5, sigmaY: 4.5),',
  );
}

void _patchCalendar() {
  _replace(
    'lib/features/worklog/widgets/work_calendar.dart',
    "                      style: const TextStyle(\n"
        "                        fontSize: 12,\n"
        "                        color: AppTheme.subtitleColor,\n"
        "                      ),",
    "                      style: const TextStyle(\n"
        "                        fontSize: 12,\n"
        "                        color: AppTheme.subtitleColor,\n"
        "                        shadows: <Shadow>[\n"
        "                          Shadow(color: Color(0xE6FFFFFF), blurRadius: 4),\n"
        "                        ],\n"
        "                      ),",
  );
  _replace(
    'lib/features/worklog/widgets/work_calendar.dart',
    "                    color: inMonth\n"
        "                        ? AppTheme.titleColor\n"
        "                        : AppTheme.subtitleColor.withValues(alpha: 0.5),",
    "                    color: inMonth\n"
        "                        ? AppTheme.titleColor\n"
        "                        : AppTheme.subtitleColor.withValues(alpha: 0.5),\n"
        "                    shadows: const <Shadow>[\n"
        "                      Shadow(color: Color(0xF2FFFFFF), blurRadius: 5),\n"
        "                    ],",
  );
  _replace(
    'lib/features/worklog/widgets/work_calendar.dart',
    "                    style: const TextStyle(\n"
        "                      fontSize: 9,\n"
        "                      height: 1.2,\n"
        "                      color: AppTheme.subtitleColor,\n"
        "                    ),",
    "                    style: const TextStyle(\n"
        "                      fontSize: 9,\n"
        "                      height: 1.2,\n"
        "                      color: AppTheme.subtitleColor,\n"
        "                      shadows: <Shadow>[\n"
        "                        Shadow(color: Color(0xE6FFFFFF), blurRadius: 3),\n"
        "                      ],\n"
        "                    ),",
  );
}

void _patchThemePage() {
  final String path = 'lib/features/settings/theme_page.dart';
  _replace(
    path,
    "import 'theme_color_picker.dart';",
    "import 'crop_background_page.dart';\nimport 'theme_color_picker.dart';",
  );
  _replace(
    path,
    "      if (picked == null) return;\n"
        "      await ref\n"
        "          .read(calendarBackgroundProvider.notifier)\n"
        "          .setImage(File(picked.path));",
    "      if (picked == null || !mounted) return;\n"
        "      final double aspect = _cardAspect(context);\n"
        "      final String? cropped = await Navigator.of(context).push<String>(\n"
        "        MaterialPageRoute<String>(\n"
        "          builder: (BuildContext routeContext) => CropBackgroundPage(\n"
        "            source: File(picked.path),\n"
        "            aspectRatio: aspect,\n"
        "          ),\n"
        "        ),\n"
        "      );\n"
        "      if (cropped == null || cropped.isEmpty || !mounted) return;\n"
        "      await ref\n"
        "          .read(calendarBackgroundProvider.notifier)\n"
        "          .setImage(File(cropped));",
  );
  _replace(
    path,
    "  void _pickColor() {",
    "  /// 工时首页日历卡片的宽高比（宽 = 屏宽 - 32，高 = 表头 24 + 6 行 × 66 + 上下内边距）。\n"
        "  static double _cardAspect(BuildContext context) {\n"
        "    final double width = MediaQuery.sizeOf(context).width - 32;\n"
        "    const double height = 24 + 6 * 66 + 14;\n"
        "    return (width / height).clamp(0.4, 2.4).toDouble();\n"
        "  }\n\n"
        "  void _pickColor() {",
  );
  _replace(path, "                          '图片透明度',", "                          '背景图强度',");
  _replace(
    path,
    "                    '数值越高背景图越清晰；文字区域始终带白底保护，任何图片都不会和日历内容冲突。',",
    "                    '数值越高背景图越清晰（默认 55%）；日期与农历文字自带白色描边，配深色或花色图片也不会糊字。',",
  );
}