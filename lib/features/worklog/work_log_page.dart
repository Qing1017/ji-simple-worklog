
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/date_x.dart';
import '../../core/duration.dart';
import '../../core/enums.dart';
import '../../core/money.dart';
import '../../providers/calendar_block_colors_provider.dart';
import '../../providers/project_providers.dart';
import '../../data/database/app_daos.dart';
import '../../data/database/app_database.dart';
import '../../domain/day_item.dart';
import '../../domain/day_log.dart';
import '../../domain/payroll/payroll_calculator.dart';
import '../../providers/worklog_providers.dart';
import '../../theme/app_theme.dart';



import '../../widgets/glass_card.dart';
import '../../widgets/name_text.dart';
import '../../widgets/status_tag.dart';
import '../allowance/allowance_editor_sheet.dart';
import '../timer/timer_banner.dart';
import 'batch_clock_page.dart';
import 'entry_editor_sheet.dart';
import 'widgets/month_summary_card.dart';
import 'widgets/month_picker_sheet.dart';
import 'widgets/project_picker_sheet.dart';
import 'widgets/work_calendar.dart';
import '../../widgets/app_snack_bar.dart';

class WorkLogPage extends ConsumerStatefulWidget {
  const WorkLogPage({super.key});

  @override
  ConsumerState<WorkLogPage> createState() => _WorkLogPageState();
}

class _WorkLogPageState extends ConsumerState<WorkLogPage> {
  /// 日历上点选的日期：只做高亮 + 作为 FAB 表单的默认日期，绝不弹窗。
  DateTime? _selectedDay;

  bool _sameMonth(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month;

  /// FAB 弹窗默认日期，优先级：
  /// 1. 日历上点选的那天（且属于当前展示月份）；
  /// 2. 当前展示月份就是本月 → 今天；
  /// 3. 浏览的是其它月份 → 该月 1 号（避免“看着 9 月却带出 11 月”还得手动改）。
  DateTime _defaultEntryDate() {
    final DateTime month = ref.read(selectedMonthProvider);
    final DateTime? picked = _selectedDay;
    if (picked != null && _sameMonth(picked, month)) return picked;
    final DateTime now = DateTime.now();
    if (_sameMonth(now, month)) return now;
    return DateTime.utc(month.year, month.month, 1);
  }

  void _toast(String message) {
    showAppSnackBar(context, message);
  }

  /// 快捷打卡：直接打开这一天的手动录入表单；保存后回写选中态。
  Future<void> _openClockForm(DateTime date) async {
    final DateTime? saved = await showEntryEditor(context, ref, date: date);
    if (saved != null && mounted) setState(() => _selectedDay = saved);
  }

  /// 顶部年月标题点击：弹「只选年月」的滚轮弹窗。
  ///
  /// - 打开时定位到当前展示的月份，取消返回 null 不动任何状态；
  /// - 只选年月不选日：该月含今天 → 选今天，否则选 1 号；
  /// - 选中后同时更新 selectedMonthProvider 与 _selectedDay，
  ///   汇总卡、日历、当日详情全部跟着重建。
  Future<void> _pickMonth() async {
    final DateTime month = ref.read(selectedMonthProvider);
    final DateTime? picked = await showMonthPickerSheet(
      context,
      initialMonth: month,
    );

    // 取消 / 点空白关闭：返回 null，绝不能改日历状态
    if (picked == null || !mounted) return;

    final DateTime now = DateTime.now();
    final DateTime day = (picked.year == now.year && picked.month == now.month)
        ? DateTime(now.year, now.month, now.day)
        : DateTime(picked.year, picked.month, 1);

    setState(() => _selectedDay = day);
    // 切月 → monthEntriesProvider / 汇总卡 / 日历重建
    ref.read(selectedMonthProvider.notifier).state = monthStart(day);
  }

  @override
  Widget build(BuildContext context) {
    final DateTime month = ref.watch(selectedMonthProvider);
    final List<TimeEntry> entries =
        ref.watch(monthEntriesProvider).valueOrNull ?? const <TimeEntry>[];
    final List<AllowanceDeduction> adjustments =
        ref.watch(monthAdjustmentsProvider).valueOrNull ??
        const <AllowanceDeduction>[];
    final Map<int, Salary> salaryMap = ref.watch(salaryMapProvider);
    final RunningTimer? timer = ref.watch(runningTimerProvider).valueOrNull;

    final PayrollSummary summary = summarize(
      entries: entries,
      salariesById: salaryMap,
      adjustments: adjustments,
    );

    final Map<int, List<TimeEntry>> grouped = <int, List<TimeEntry>>{};
    for (final TimeEntry entry in entries) {
      grouped.putIfAbsent(dayKeyOf(entry.date), () => <TimeEntry>[]).add(entry);
    }
    // 补扣不绑定日期：日历只显示工时金额，补扣走全局汇总。
    final Map<int, DateTime> dayDates = <int, DateTime>{};
    for (final TimeEntry entry in entries) {
      dayDates.putIfAbsent(dayKeyOf(entry.date), () => utcDay(entry.date));
    }
    final Map<int, DayLog> logs = <int, DayLog>{
      for (final MapEntry<int, DateTime> pair in dayDates.entries)
        pair.key: DayLog.fromEntries(
          pair.value,
          grouped[pair.key] ?? const <TimeEntry>[],
          salaryMap,
          adjustments: const <AllowanceDeduction>[],
        ),
    };

    final StateController<DateTime> monthController = ref.read(
      selectedMonthProvider.notifier,
    );

    // 日历选中日；没选过就默认今天（仅当今天在本月）
    final DateTime? effectiveDay =
        (_selectedDay != null && _sameMonth(_selectedDay!, month))
        ? _selectedDay
        : (_sameMonth(DateTime.now(), month) ? utcDay(DateTime.now()) : null);

    final double topInset = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: Colors.transparent,
      // 不用 SafeArea 裁掉顶部：列表通过 padding 让首屏从状态栏下方开始，
      // 滚动时内容会从状态栏后面自然穿过，而不是在状态栏底边被硬切一刀。
      body: Stack(
        children: <Widget>[
          ListView(
            padding: EdgeInsets.fromLTRB(16, topInset + 8, 16, 134),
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
                  timeBlockColor: ref.watch(calendarTimeBlockColorProvider),
                  amountBlockColor: ref.watch(calendarAmountBlockColorProvider),
                  // 一旦用户点选了某一天，就取消“今天”的自动高亮，
                  // 保证任何时刻日历上只有一个高亮格子。
                  highlightToday: !(_selectedDay != null &&
                      _sameMonth(_selectedDay!, month)),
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
            ),
          ],
          ),
          // 状态栏区域只加一层很淡的画布色渐隐（35% → 0），
          // 既能把滚动到状态栏后的深色卡片压淡一点、保证图标可读，
          // 又不会像纯色遮罩那样出现明显的色块边界。
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Container(
                height: topInset + 6,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      AppTheme.canvas.withValues(alpha: 0.35),
                      AppTheme.canvas.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthBar extends StatelessWidget {
  const _MonthBar({
    required this.month,
    required this.onTitleTap,
    required this.onBatchSettings,
    required this.onPickProject,
  });

  final DateTime month;
  final VoidCallback onTitleTap;
  final VoidCallback onBatchSettings;
  final VoidCallback onPickProject;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: Row(
        children: <Widget>[
          InkWell(
            onTap: onTitleTap,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    monthLabel(month),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.titleColor,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(
                    Icons.keyboard_arrow_down,
                    size: 18,
                    color: AppTheme.subtitleColor,
                  ),
                ],
              ),
            ),
          ),
          const Spacer(),
          // 批量设置工时
          _HeaderAction(
            icon: Icons.calendar_month,
            tooltip: '批量设置工时',
            onTap: onBatchSettings,
          ),
          // 选择记工时项目
          _HeaderAction(
            icon: Icons.folder_open,
            tooltip: '选择记工时项目',
            onTap: onPickProject,
          ),
        ],
      ),
    );
  }
}

class _HeaderAction extends StatelessWidget {
  const _HeaderAction({required this.icon, required this.onTap, this.tooltip});

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final Widget child = InkResponse(
      onTap: onTap,
      radius: 20,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
        child: Icon(icon, size: 21, color: AppTheme.titleColor),
      ),
    );
    return tooltip == null ? child : Tooltip(message: tooltip!, child: child);
  }
}

/// 日历横向滑动切月：只做手势 + 过渡动画，
/// 月份状态仍写回 selectedMonthProvider，汇总卡与标题自动联动。
class _SwipeCalendar extends StatefulWidget {
  const _SwipeCalendar({
    required this.month,
    required this.child,
    required this.onShift,
  });

  final DateTime month;
  final Widget child;
  final ValueChanged<int> onShift;

  @override
  State<_SwipeCalendar> createState() => _SwipeCalendarState();
}

class _SwipeCalendarState extends State<_SwipeCalendar> {
  int _direction = 1;

  void _handleDragEnd(DragEndDetails details) {
    final double velocity = details.primaryVelocity ?? 0;
    if (velocity.abs() < 150) return;
    _direction = velocity > 0 ? -1 : 1;
    widget.onShift(_direction);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: _handleDragEnd,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (Widget child, Animation<double> animation) {
          final Animation<Offset> slide = Tween<Offset>(
            begin: Offset(0.06 * _direction, 0),
            end: Offset.zero,
          ).animate(animation);
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(position: slide, child: child),
          );
        },
        child: KeyedSubtree(
          key: ValueKey<String>('${widget.month.year}-${widget.month.month}'),
          child: widget.child,
        ),
      ),
    );
  }
}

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
              const Icon(
                Icons.arrow_back,
                size: 15,
                color: AppTheme.subtitleColor,
              ),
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
              const Icon(
                Icons.arrow_forward,
                size: 15,
                color: AppTheme.subtitleColor,
              ),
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
    if (entry.note?.trim() == '休息') return '休息';
    if (salary == null) {
      return '已删除的薪水 · ${entry.durationMinutes} 分钟';
    }
    final String kind = salary.salaryType == SalaryKind.overtime
        ? '加班 '
        : '正班 ';
    final String duration = salary.type.isPiece
        ? '${entry.durationMinutes}件'
        : '${formatHoursShort(entry.durationMinutes)}小时';
    final String rate = '(${formatMoney(salary.rate)}${salary.type.rateUnit})';
    return '$kind$duration ${salary.name}$rate';
  }

  /// 工时与补扣来自两张表，主键会重复，Key 必须带类型前缀。
  String _keyOf(DayItem item) {
    return item is DayTimeItem
        ? 'time_${item.entry.id}'
        : 'allowance_${(item as DayAdjustmentItem).adjustment.id}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DateTime? date = day;
    // 没有选中的日期，或当天没有任何记录时，整块隐藏。
    if (date == null) return const SizedBox.shrink();
    final List<DayItem> items = ref.watch(dayDetailProvider(date));
    if (items.isEmpty) return const SizedBox.shrink();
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
        for (final DayItem item in items)
            Padding(
              key: ValueKey<String>(_keyOf(item)),
              padding: const EdgeInsets.only(bottom: 8),
              child: item is DayTimeItem
                  ? _TimeEntryCard(
                      entry: item.entry,
                      label: _entryLabel(
                        item.entry,
                        salaryMap[item.entry.salaryId],
                      ),
                      primary: primary,
                    )
                  : _AdjustmentCard(
                      adjustment: (item as DayAdjustmentItem).adjustment,
                      primary: primary,
                    ),
            ),
      ],
    );
  }
}

class _TimeEntryCard extends ConsumerWidget {
  const _TimeEntryCard({
    required this.entry,
    required this.label,
    required this.primary,
  });

  final TimeEntry entry;
  final String label;
  final Color primary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      // 点工时 → 复用打卡表单的编辑态
      onTap: () =>
          showEntryEditor(context, ref, date: entry.date, entry: entry),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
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
            entry.note?.trim() == '休息'
                ? '—'
                : formatYuan(entry.amount),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: entry.note?.trim() == '休息'
                  ? AppTheme.subtitleColor
                  : primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _AdjustmentCard extends ConsumerWidget {
  const _AdjustmentCard({required this.adjustment, required this.primary});

  final AllowanceDeduction adjustment;
  final Color primary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool isAllowance = adjustment.type.isAllowance;
    final Color color = isAllowance ? primary : AppTheme.danger;
    final String amount =
        '${isAllowance ? '+' : '-'}${formatYuan(adjustment.amount)}';

    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      // 点补扣 → 补扣编辑表单（改名称 / 改金额 / 删除）
      onTap: () => showAllowanceEditor(context, ref, adjustment: adjustment),
      child: Row(
        children: <Widget>[
          StatusTag(label: adjustment.type.label, color: color, filled: true),
          const SizedBox(width: 8),
          Expanded(
            child: NameText(
              adjustment.name,
              fontSize: 13.5,
              fontWeight: FontWeight.w400,
              color: adjustment.isHidden
                  ? AppTheme.subtitleColor
                  : AppTheme.titleColor,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            amount,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// 当日详情下方的快捷打卡区：日期 + 全宽打卡按钮。
class _QuickClockSection extends StatelessWidget {
  const _QuickClockSection({
    required this.day,
    required this.onClock,
  });

  final DateTime day;
  final VoidCallback onClock;

  @override
  Widget build(BuildContext context) {
    final Color primary = Theme.of(context).colorScheme.primary;

    return SizedBox(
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
    );
  }
}


