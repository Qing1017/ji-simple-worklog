import 'dart:io';

void patch(String path, String oldText, String newText, String desc) {
  final File f = File(path);
  String s = f.readAsStringSync().replaceAll('\r\n', '\n');
  if (!s.contains(oldText)) {
    stderr.writeln('MISS $desc');
    exitCode = 1;
    return;
  }
  s = s.replaceFirst(oldText, newText);
  f.writeAsStringSync(s);
  stdout.writeln('OK $desc');
}

void main() {
  const String root = '.';

  // 1) 暴露内置表 + 新增设置 key
  patch(
    '$root/lib/core/china_holidays.dart',
    'ChinaHoliday? chinaHolidayOf(DateTime date) => _holidays[ymdOf(date)];',
    '/// 内置节假日表（2025–2026），作为离线兜底。\nMap<String, ChinaHoliday> get builtinChinaHolidays => _holidays;\n\nChinaHoliday? chinaHolidayOf(DateTime date) => _holidays[ymdOf(date)];',
    'builtin getter',
  );
  patch(
    '$root/lib/core/setting_keys.dart',
    "  static const String calendarAmountBlockColor = 'calendar_amount_block_color';",
    "  static const String calendarAmountBlockColor = 'calendar_amount_block_color';\n\n  /// 节假日数据缓存（JSON）与最近更新时间（ISO8601）。\n  static const String holidayData = 'holiday_data';\n  static const String holidayUpdatedAt = 'holiday_updated_at';",
    'holiday keys',
  );

  // 2) WorkCalendar 改为 ConsumerWidget 并注入节日表
  const String cal = '$root/lib/features/worklog/widgets/work_calendar.dart';
  patch(
    cal,
    "import 'package:flutter/material.dart';",
    "import 'package:flutter/material.dart';\nimport 'package:flutter_riverpod/flutter_riverpod.dart';",
    'cal riverpod import',
  );
  patch(
    cal,
    "import '../../../domain/day_log.dart';",
    "import '../../../domain/day_log.dart';\nimport '../../../providers/holiday_providers.dart';",
    'cal provider import',
  );
  patch(cal, 'class WorkCalendar extends StatelessWidget {',
      'class WorkCalendar extends ConsumerWidget {', 'cal class');
  patch(
    cal,
    '  Widget build(BuildContext context) {\n    final DateTime first = monthStart(month);',
    '  Widget build(BuildContext context, WidgetRef ref) {\n    final Map<String, ChinaHoliday> holidays = ref.watch(holidayMapProvider);\n    final DateTime first = monthStart(month);',
    'cal build',
  );
  patch(
    cal,
    '                            amountBlockColor: amountBlockColor ?? primary,\n                            onTap: onDayTap,',
    '                            amountBlockColor: amountBlockColor ?? primary,\n                            holidays: holidays,\n                            onTap: onDayTap,',
    'cal cell call',
  );
  patch(
    cal,
    '    required this.amountBlockColor,\n    required this.onTap,\n  });',
    '    required this.amountBlockColor,\n    required this.holidays,\n    required this.onTap,\n  });',
    'cell ctor holidays',
  );
  patch(
    cal,
    '  final Color amountBlockColor;\n  final ValueChanged<DateTime> onTap;',
    '  final Color amountBlockColor;\n  final Map<String, ChinaHoliday> holidays;\n  final ValueChanged<DateTime> onTap;',
    'cell field holidays',
  );
  patch(
    cal,
    '    final ChinaHoliday? holiday = chinaHolidayOf(date);',
    '    final ChinaHoliday? holiday = holidays[ymdOf(date)];',
    'cell lookup',
  );

  // 3) 启动时刷新
  patch(
    '$root/lib/features/shell/home_shell.dart',
    "import '../../providers/nav_provider.dart';",
    "import '../../providers/holiday_providers.dart';\nimport '../../providers/nav_provider.dart';",
    'shell import',
  );
  patch(
    '$root/lib/features/shell/home_shell.dart',
    '      AutoBackup.runIfDue(ref.read(appDatabaseProvider));\n    });',
    '      AutoBackup.runIfDue(ref.read(appDatabaseProvider));\n      ref.read(holidayDataProvider.notifier).ensureFresh();\n    });',
    'shell init refresh',
  );
  patch(
    '$root/lib/features/shell/home_shell.dart',
    '      AutoBackup.runIfDue(ref.read(appDatabaseProvider));\n    }\n  }',
    '      AutoBackup.runIfDue(ref.read(appDatabaseProvider));\n      ref.read(holidayDataProvider.notifier).ensureFresh();\n    }\n  }',
    'shell resume refresh',
  );

  // 4) 设置页「节假日数据」行
  patch(
    '$root/lib/features/settings/settings_page.dart',
    "import '../../providers/app_theme_provider.dart';",
    "import '../../providers/app_theme_provider.dart';\nimport '../../providers/holiday_providers.dart';",
    'settings import',
  );
  patch(
    '$root/lib/features/settings/settings_page.dart',
    "import '../../widgets/glass_card.dart';",
    "import '../../widgets/app_snack_bar.dart';\nimport '../../widgets/glass_card.dart';",
    'settings snackbar import',
  );
  patch(
    '$root/lib/features/settings/settings_page.dart',
    "          const SizedBox(height: 18),\n          const _SectionTitle('关于'),",
    '''          const SizedBox(height: 8),
          GlassCard(
            padding: EdgeInsets.zero,
            onTap: () async {
              final bool ok = await ref
                  .read(holidayDataProvider.notifier)
                  .refreshNow();
              if (!context.mounted) return;
              showAppSnackBar(
                context,
                ok ? '节假日数据已更新' : '更新失败，已保留本地数据',
              );
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              child: Row(
                children: <Widget>[
                  const Icon(
                    Icons.event_available_outlined,
                    size: 20,
                    color: AppTheme.subtitleColor,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          '节假日数据',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.titleColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _holidaySubtitle(ref.watch(holidayDataProvider)),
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
          ),
          const SizedBox(height: 18),
          const _SectionTitle('关于'),''',
    'settings holiday row',
  );
  patch(
    '$root/lib/features/settings/settings_page.dart',
    'class _SectionTitle extends StatelessWidget {',
    "String _holidaySubtitle(AsyncValue<HolidaySnapshot> value) {\n"
    "  final DateTime? updatedAt = value.valueOrNull?.updatedAt;\n"
    "  if (updatedAt == null) return '内置数据 · 点击检查更新';\n"
    "  final String day = updatedAt.toIso8601String().substring(0, 10);\n"
    "  return '更新于 \$day · 点击检查更新';\n"
    "}\n\n"
    'class _SectionTitle extends StatelessWidget {',
    'settings subtitle helper',
  );
}