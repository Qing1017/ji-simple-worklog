import 'dart:io';

void main() {
  final File f = File('lib/features/worklog/work_log_page.dart');
  String s = f.readAsStringSync();

  // 1) 删除 FAB 菜单枚举
  s = s.replaceFirst(
    "/// FAB 菜单的三个动作。\nenum _FabAction { clock, adjust, rest }\n\n",
    '',
  );

  // 2) 删除 _isMenuOpen 字段
  s = s.replaceFirst(
    "  /// FAB 是否处于“×”状态（卡片弹窗打开期间）。\n  bool _isMenuOpen = false;\n\n",
    '',
  );

  // 3) 用 _openClockForm 替换 FAB 菜单的三个方法
  final int mStart = s.indexOf('  /// 点 FAB：在「菜单展开 / 收起」之间切换（FAB 图标随之转成 ×）。');
  final int mEnd = s.indexOf('  /// 顶部年月标题点击：弹「只选年月」的滚轮弹窗。');
  if (mStart < 0 || mEnd < 0) {
    stderr.writeln('menu methods not found');
    exit(1);
  }
  const String openClock = '''  /// 快捷打卡：直接打开这一天的手动录入表单；保存后回写选中态。
  Future<void> _openClockForm(DateTime date) async {
    final DateTime? saved = await showEntryEditor(context, ref, date: date);
    if (saved != null && mounted) setState(() => _selectedDay = saved);
  }

''';
  s = s.replaceRange(mStart, mEnd, openClock);

  // 4) 用普通 ListView 替换 Stack + FAB，并在当日详情下加入快捷打卡区
  final int bStart = s.indexOf('    // 悬浮导航 LiquidNavBar：高 64、距安全区底 14；按钮再留 24 的间隙。');
  final int bEnd = s.indexOf('class _MonthBar extends StatelessWidget {');
  if (bStart < 0 || bEnd < 0) {
    stderr.writeln('build body not found');
    exit(1);
  }
  const String body = '''    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 134),
          children: <Widget>[
            _MonthBar(
              month: month,
              onTitleTap: _pickMonth,
              onBatchSettings: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const BatchClockPage(),
                  ),
                );
              },
              onPickProject: () => showProjectPickerSheet(context),
              onCustomStyle: () {
                showAppSnackBar(context, '自定义样式功能开发中');
              },
            ),
            if (timer != null) ...<Widget>[
              TimerBanner(
                timer: timer,
                salaryName: salaryMap[timer.salaryId]?.name ?? '已删除',
              ),
              const SizedBox(height: 12),
            ],
            MonthSummaryCard(summary: summary),
            const SizedBox(height: 12),
            _SwipeCalendar(
              month: month,
              onShift: (int delta) {
                monthController.state = DateTime.utc(
                  month.year,
                  month.month + delta,
                  1,
                );
              },
              child: GlassCard(
                padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
                child: WorkCalendar(
                  month: month,
                  logs: logs,
                  selectedDayKeys:
                      _selectedDay != null && _sameMonth(_selectedDay!, month)
                      ? <int>{dayKeyOf(_selectedDay!)}
                      : const <int>{},
                  onDayTap: (DateTime date) {
                    // 只更新选中态与高亮，绝不在这里弹任何窗
                    setState(() => _selectedDay = date);
                  },
                ),
              ),
            ),
            const SizedBox(height: 6),
            _MonthNavigator(
              onPrev: () => monthController.state = DateTime.utc(
                month.year,
                month.month - 1,
                1,
              ),
              onNext: () => monthController.state = DateTime.utc(
                month.year,
                month.month + 1,
                1,
              ),
              onToday: () {
                final DateTime now = utcDay(DateTime.now());
                monthController.state = monthStart(now);
                setState(() => _selectedDay = now);
              },
            ),
            const SizedBox(height: 10),
            _DayDetailSection(day: effectiveDay),
            const SizedBox(height: 18),
            _QuickClockSection(
              day: effectiveDay ?? _defaultEntryDate(),
              onClock: () =>
                  _openClockForm(effectiveDay ?? _defaultEntryDate()),
              onLearnMore: () =>
                  _toast('点下方按钮，直接为这一天补一条工时记录'),
            ),
          ],
        ),
      ),
    );
  }
}

''';
  s = s.replaceRange(bStart, bEnd, body);

  // 5) 删除 _AddEntryFab / _FabMenu / _FabMenuText 三个类
  final int cStart = s.indexOf('/// 右下角主操作：动态主色 + 白色加号 + 细白边，保证背景图下也清晰。');
  if (cStart < 0) {
    stderr.writeln('fab class not found');
    exit(1);
  }
  final int cEnd = s.indexOf('/// 日历横向滑动切月：只做手势 + 过渡动画，', cStart);
  if (cEnd < 0) {
    stderr.writeln('swipe calendar anchor not found');
    exit(1);
  }
  s = s.replaceRange(cStart, cEnd, '');

  final int fStart = s.indexOf('class _FabMenu extends StatelessWidget {');
  if (fStart >= 0) {
    s = s.substring(0, fStart);
  }

  // 6) 追加 _QuickClockSection
  s = s.trimRight() + r'''

/// 当日详情下方的快捷打卡区：日期 + 全宽打卡按钮。
class _QuickClockSection extends StatelessWidget {
  const _QuickClockSection({
    required this.day,
    required this.onClock,
    required this.onLearnMore,
  });

  final DateTime day;
  final VoidCallback onClock;
  final VoidCallback onLearnMore;

  static const List<String> _weekdays = <String>[
    '周一',
    '周二',
    '周三',
    '周四',
    '周五',
    '周六',
    '周日',
  ];

  @override
  Widget build(BuildContext context) {
    final Color primary = Theme.of(context).colorScheme.primary;
    final String dateText =
        '${day.month}月${day.day}日 ${_weekdays[day.weekday - 1]}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Text(
              '快捷打卡 +',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: AppTheme.titleColor,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                dateText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: primary,
                ),
              ),
            ),
            GestureDetector(
              onTap: onLearnMore,
              behavior: HitTestBehavior.opaque,
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  '了解快捷打卡？',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppTheme.subtitleColor,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 54,
          child: FilledButton(
            onPressed: onClock,
            style: FilledButton.styleFrom(
              backgroundColor: primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: Text(
              '${ymdOf(day)}工时打卡',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
''';
  f.writeAsStringSync(s);
  stdout.writeln('quick clock section installed');
}
