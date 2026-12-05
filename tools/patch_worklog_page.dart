import 'dart:io';

void main() {
  const String path = 'lib/features/worklog/work_log_page.dart';
  final File file = File(path);
  String s = file.readAsStringSync().replaceAll('\r\n', '\n');

  // 1) imports
  s = s.replaceFirst("import '../../core/date_x.dart';",
      "import '../../core/date_x.dart';\nimport '../../core/duration.dart';\n"
      "import '../../core/enums.dart';\nimport '../../core/money.dart';");

  // 2) 当前选中日（未选中时默认今天，且必须与当前月同月）
  s = s.replaceFirst(
      '    final StateController<DateTime> monthController =\n        ref.read(selectedMonthProvider.notifier);',
      '    final StateController<DateTime> monthController =\n'
      '        ref.read(selectedMonthProvider.notifier);\n\n'
      '    // 日历选中日；没选过就默认今天（仅当今天在本月）\n'
      '    final DateTime? effectiveDay = _selectedDay ??\n'
      '        (_sameMonth(DateTime.now(), month) ? utcDay(DateTime.now()) : null);');

  // 3) 日历下面插入：月份导航 + 当日详情
  const String anchor = '''              ],
            ),
            // 打卡按钮：整页层级右下角，悬在自定义玻璃导航栏上方。''';
  const String inserted = '''            const SizedBox(height: 6),
            _MonthNavigator(
              onPrev: () => monthController.state =
                  DateTime.utc(month.year, month.month - 1, 1),
              onNext: () => monthController.state =
                  DateTime.utc(month.year, month.month + 1, 1),
              onToday: () {
                final DateTime now = utcDay(DateTime.now());
                monthController.state = monthStart(now);
                setState(() => _selectedDay = now);
              },
            ),
            const SizedBox(height: 10),
            _DayDetailSection(day: effectiveDay),
              ],
            ),
            // 打卡按钮：整页层级右下角，悬在自定义玻璃导航栏上方。''';
  if (!s.contains(anchor)) {
    stderr.writeln('anchor not found');
    exitCode = 1;
    return;
  }
  s = s.replaceFirst(anchor, inserted);

  // 4) 末尾追加两个组件
  s = '$s\n${_extraCode()}';
  file.writeAsStringSync(s);
  stdout.writeln('patched work_log_page');
}

String _extraCode() => r'''
/// 日历下方：← 上个月 / 今天 / 下个月 →
class _MonthNavigator extends StatelessWidget {
  const _MonthNavigator({
    required this.onPrev,
    required this.onNext,
    required this.onToday,
  });

  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onToday;

  @override
  Widget build(BuildContext context) {
    final Color primary = Theme.of(context).colorScheme.primary;
    final TextStyle grey = const TextStyle(
      fontSize: 13,
      color: AppTheme.subtitleColor,
    );

    return Row(
      children: <Widget>[
        TextButton(
          onPressed: onPrev,
          style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.arrow_back, size: 15,
                  color: AppTheme.subtitleColor),
              const SizedBox(width: 4),
              Text('上个月', style: grey),
            ],
          ),
        ),
        const Spacer(),
        TextButton(
          onPressed: onToday,
          style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
          child: Text(
            '今天',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: primary,
            ),
          ),
        ),
        const Spacer(),
        TextButton(
          onPressed: onNext,
          style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text('下个月', style: grey),
              const SizedBox(width: 4),
              const Icon(Icons.arrow_forward, size: 15,
                  color: AppTheme.subtitleColor),
            ],
          ),
        ),
      ],
    );
  }
}

/// 当日详情：只读当前项目下、选中日的 TimeEntry。
class _DayDetailSection extends ConsumerWidget {
  const _DayDetailSection({required this.day});

  final DateTime? day;

  String _entryLabel(TimeEntry entry, Salary? salary) {
    if (salary == null) {
      return '已删除的薪水 · ${entry.durationMinutes} 分钟';
    }
    final String kind =
        salary.salaryType == SalaryKind.overtime ? '加班 ' : '正班 ';
    final String duration = salary.type.isPiece
        ? '${entry.durationMinutes}件'
        : '${formatHoursShort(entry.durationMinutes)}小时';
    final String rate =
        '(${formatMoney(salary.rate)}${salary.type.rateUnit})';
    return '$kind$duration ${salary.name}$rate';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DateTime? date = day;
    final List<TimeEntry> entries = date == null
        ? const <TimeEntry>[]
        : ref.watch(dayEntriesProvider(date)).valueOrNull ??
            const <TimeEntry>[];
    final Map<int, Salary> salaryMap = ref.watch(salaryMapProvider);
    final Color primary = Theme.of(context).colorScheme.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: <Widget>[
              const Text(
                '当日详情',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.titleColor,
                ),
              ),
              const Spacer(),
              if (date != null)
                Text(
                  '${date.month}月${date.day}日',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.subtitleColor,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (date == null)
          const _DayEmptyHint(text: '在上方日历中选择一天，查看当天打卡记录')
        else if (entries.isEmpty)
          const _DayEmptyHint(text: '今日暂无打卡记录')
        else
          for (final TimeEntry entry in entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GlassCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 13,
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        _entryLabel(entry, salaryMap[entry.salaryId]),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          height: 1.35,
                          color: AppTheme.titleColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      formatYuan(entry.amount),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

class _DayEmptyHint extends StatelessWidget {
  const _DayEmptyHint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(vertical: 22),
      child: Column(
        children: <Widget>[
          Icon(Icons.inbox_outlined, size: 28,
              color: AppTheme.subtitleColor.withValues(alpha: 0.6)),
          const SizedBox(height: 8),
          Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              color: AppTheme.subtitleColor,
            ),
          ),
        ],
      ),
    );
  }
}
''';