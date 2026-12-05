import 'dart:io';

void main() {
  final String root = Directory.current.path;

  void patch(String path, String oldText, String newText, {String? desc}) {
    final File file = File(path);
    String content = file.readAsStringSync().replaceAll('\r\n', '\n');
    if (!content.contains(oldText)) {
      stderr.writeln('MISS ${desc ?? path}: ${oldText.substring(0, oldText.length > 60 ? 60 : oldText.length)}');
      exitCode = 1;
      return;
    }
    content = content.replaceFirst(oldText, newText);
    file.writeAsStringSync(content);
    stdout.writeln('OK   ${desc ?? path}');
  }

  // A. setting keys
  patch(
    '$root/lib/core/setting_keys.dart',
    "  static const String webdavLastAutoBackup = 'webdav_last_auto_backup';",
    "  static const String webdavLastAutoBackup = 'webdav_last_auto_backup';\n\n  /// 日历双色块的自定义颜色（Hex）。\n  static const String calendarTimeBlockColor = 'calendar_time_block_color';\n  static const String calendarAmountBlockColor = 'calendar_amount_block_color';",
    desc: 'setting_keys',
  );

  // B1. WorkCalendar params
  patch(
    '$root/lib/features/worklog/widgets/work_calendar.dart',
    '    this.highlightToday = true,\n  });',
    '    this.highlightToday = true,\n    this.timeBlockColor,\n    this.amountBlockColor,\n  });',
    desc: 'calendar ctor',
  );
  patch(
    '$root/lib/features/worklog/widgets/work_calendar.dart',
    '  final bool highlightToday;\n',
    '  final bool highlightToday;\n\n  /// 双色块颜色；为空时工时块用默认蓝、金额块跟随主题主色。\n  final Color? timeBlockColor;\n  final Color? amountBlockColor;\n',
    desc: 'calendar fields',
  );
  patch(
    '$root/lib/features/worklog/widgets/work_calendar.dart',
    '                            primary: primary,\n                            readOnly: readOnly,\n                            onTap: onDayTap,',
    '                            primary: primary,\n                            readOnly: readOnly,\n                            timeBlockColor:\n                                timeBlockColor ?? AppTheme.blockTime,\n                            amountBlockColor: amountBlockColor ?? primary,\n                            onTap: onDayTap,',
    desc: 'calendar cell args',
  );
  patch(
    '$root/lib/features/worklog/widgets/work_calendar.dart',
    '    required this.primary,\n    required this.readOnly,\n    required this.onTap,\n  });',
    '    required this.primary,\n    required this.readOnly,\n    required this.timeBlockColor,\n    required this.amountBlockColor,\n    required this.onTap,\n  });',
    desc: 'cell ctor',
  );
  patch(
    '$root/lib/features/worklog/widgets/work_calendar.dart',
    '  final Color primary;\n  final bool readOnly;\n',
    '  final Color primary;\n  final bool readOnly;\n  final Color timeBlockColor;\n  final Color amountBlockColor;\n',
    desc: 'cell fields',
  );
  patch(
    '$root/lib/features/worklog/widgets/work_calendar.dart',
    '              _Block(text: dayLog.timeLabel, color: AppTheme.blockTime),\n              const SizedBox(height: 1),\n              _Block(text: dayLog.amountLabel, color: primary),',
    '              _Block(text: dayLog.timeLabel, color: timeBlockColor),\n              const SizedBox(height: 1),\n              _Block(text: dayLog.amountLabel, color: amountBlockColor),',
    desc: 'cell block colors',
  );

  // C. call sites
  for (final String page in <String>[
    '$root/lib/features/worklog/work_log_page.dart',
    '$root/lib/features/worklog/batch_clock_page.dart',
  ]) {
    patch(
      page,
      '                  logs: logs,',
      '                  logs: logs,\n                  timeBlockColor: ref.watch(calendarTimeBlockColorProvider),\n                  amountBlockColor: ref.watch(calendarAmountBlockColorProvider),',
      desc: 'call site $page',
    );
    final File f = File(page);
    String c = f.readAsStringSync().replaceAll('\r\n', '\n');
    if (!c.contains('calendar_block_colors_provider.dart')) {
      c = c.replaceFirst(
        "import '../../providers/",
        "import '../../providers/calendar_block_colors_provider.dart';\nimport '../../providers/",
      );
      f.writeAsStringSync(c);
      stdout.writeln('OK   import $page');
    }
  }

  // D. theme page
  const String section = r'''
          const _SectionTitle('日历色块'),
          const SizedBox(height: 8),
          GlassCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: <Widget>[
                _BlockColorRow(
                  label: '工时色块',
                  subtitle: _blocks.timeColor == null
                      ? '默认蓝 · 点击修改'
                      : '${AppTheme.hexOf(_blocks.effectiveTimeColor)} · 点击修改',
                  color: _blocks.effectiveTimeColor,
                  onTap: _pickTimeColor,
                ),
                const Divider(
                  height: 1,
                  thickness: 0.6,
                  color: AppTheme.dividerColor,
                ),
                _BlockColorRow(
                  label: '金额色块',
                  subtitle: _blocks.amountColor == null
                      ? '跟随主题色 · 点击修改'
                      : '${AppTheme.hexOf(_blocks.amountColor!)} · 点击修改',
                  color: _blocks.amountColor ?? current,
                  onTap: _pickAmountColor,
                ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _resetBlockColors,
              child: const Text('恢复默认色块'),
            ),
          ),
          const _SectionTitle('日历背景'),
''';
  patch(
    '$root/lib/features/settings/theme_page.dart',
    "          const _SectionTitle('日历背景'),\n",
    section,
    desc: 'theme page section',
  );
  final File themePage = File('$root/lib/features/settings/theme_page.dart');
  String tp = themePage.readAsStringSync().replaceAll('\r\n', '\n');
  tp = tp.replaceFirst(
    "import '../../providers/calendar_background_provider.dart';",
    "import '../../providers/calendar_background_provider.dart';\nimport '../../providers/calendar_block_colors_provider.dart';",
  );
  tp = tp.replaceFirst(
    '  Future<void> _pickColor() async {',
    r'''  CalendarBlockColors get _blocks =>
      ref.watch(calendarBlockColorsProvider).valueOrNull ??
      const CalendarBlockColors();

  Future<void> _pickTimeColor() async {
    final Color? picked = await pickColor(
      context,
      _blocks.effectiveTimeColor,
      title: '选择工时色块颜色',
    );
    if (picked == null || !mounted) return;
    await ref.read(calendarBlockColorsProvider.notifier).setTimeColor(picked);
  }

  Future<void> _pickAmountColor() async {
    final Color fallback = Theme.of(context).colorScheme.primary;
    final Color? picked = await pickColor(
      context,
      _blocks.amountColor ?? fallback,
      title: '选择金额色块颜色',
    );
    if (picked == null || !mounted) return;
    await ref.read(calendarBlockColorsProvider.notifier).setAmountColor(picked);
  }

  Future<void> _resetBlockColors() async {
    await ref.read(calendarBlockColorsProvider.notifier).reset();
    if (!mounted) return;
    showAppSnackBar(context, '已恢复默认色块颜色');
  }

  Future<void> _pickColor() async {''',
  );
  tp = tp.replaceFirst(
    "import '../../widgets/glass_card.dart';",
    "import '../../widgets/glass_card.dart';",
  );
  if (!tp.contains('class _BlockColorRow')) {
    tp += r'''

class _BlockColorRow extends StatelessWidget {
  const _BlockColorRow({
    required this.label,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: <Widget>[
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.black.withValues(alpha: 0.08)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.titleColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppTheme.subtitleColor,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right,
              size: 20,
              color: AppTheme.subtitleColor,
            ),
          ],
        ),
      ),
    );
  }
}
''';
  }
  themePage.writeAsStringSync(tp);
  stdout.writeln('OK   theme page methods');

  // E. color picker refactor
  File('$root/lib/features/settings/theme_color_picker.dart')
      .writeAsStringSync(r'''import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';

import '../../theme/app_theme.dart';

/// 通用取色弹窗：只负责“选一个颜色”，不写任何存储。
///
/// * 拖动时只刷新弹窗内预览（本地 setState）；
/// * 「确认」返回归一化后的颜色，「取消」/点外部返回 null。
Future<Color?> pickColor(
  BuildContext context,
  Color current, {
  String title = '选择颜色',
}) {
  Color draft = current;
  return showDialog<Color>(
    context: context,
    builder: (BuildContext dialogContext) {
      return StatefulBuilder(
        builder: (BuildContext context, StateSetter setLocalState) {
          return AlertDialog(
            title: Text(title),
            contentPadding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
            content: SingleChildScrollView(
              child: ColorPicker(
                pickerColor: draft,
                onColorChanged: (Color color) {
                  setLocalState(() => draft = color);
                },
                enableAlpha: false,
                displayThumbColor: true,
                portraitOnly: true,
                hexInputBar: true,
                labelTypes: const <ColorLabelType>[],
                pickerAreaHeightPercent: 0.66,
              ),
            ),
            actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () =>
                    Navigator.of(dialogContext).pop(AppTheme.normalizeSeed(draft)),
                child: const Text('确认'),
              ),
            ],
          );
        },
      );
    },
  );
}
''');

  // keep showThemeColorPicker API by adding a thin wrapper in a separate file
  File('$root/lib/features/settings/theme_color_picker_action.dart')
      .writeAsStringSync(r'''import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/app_theme_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_snack_bar.dart';
import 'theme_color_picker.dart';

/// 选主题色并立即持久化（写 Settings，全局 ThemeData 随之重建）。
Future<void> showThemeColorPicker(
  BuildContext context,
  WidgetRef ref,
  Color current,
) async {
  final Color? picked = await pickColor(context, current, title: '选择主题颜色');
  if (picked == null || !context.mounted) return;
  await ref.read(appThemeProvider.notifier).setThemeColor(picked);
  if (!context.mounted) return;
  showAppSnackBar(context, '主题色已更新为 ${AppTheme.hexOf(picked)}');
}
''');
  stdout.writeln('OK   picker');
}