import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/date_x.dart';
import '../../core/enums.dart';
import '../../data/database/app_daos.dart';
import '../../data/database/app_database.dart';
import '../../domain/day_log.dart';
import '../../domain/payroll/payroll_calculator.dart';
import '../../providers/calendar_block_colors_provider.dart';
import '../../providers/project_providers.dart';
import '../../providers/worklog_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glass_card.dart';
import '../allowance/allowance_editor_sheet.dart';
import 'batch_entry_sheet.dart';
import 'widgets/day_detail_section.dart';
import 'widgets/month_summary_card.dart';
import 'widgets/work_calendar.dart';
import '../../widgets/app_snack_bar.dart';

/// 批量设置工时（入口：工时首页右上角日历图标）。
///
/// 编辑模式：多选日期 + 快速选择 + 底部操作区（补贴/扣款/休息 + 主按钮）。
/// 检查模式：日历只读、显示每天总收入，点有记录的日期看当天明细。
class BatchClockPage extends ConsumerStatefulWidget {
  const BatchClockPage({super.key});

  @override
  ConsumerState<BatchClockPage> createState() => _BatchClockPageState();
}

class _BatchClockPageState extends ConsumerState<BatchClockPage> {
  late DateTime _month;
  final Set<int> _selectedDayKeys = <int>{};
  bool _checkMode = false;
  DateTime? _checkDay;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _month = monthStart(ref.read(selectedMonthProvider));
  }

  DateTime get _lastDay =>
      nextMonthStart(_month).subtract(const Duration(days: 1));

  /// 当月全部自然日（UTC 零点），用于快速选择。
  List<DateTime> get _daysOfMonth => <DateTime>[
    for (int day = 1; day <= _lastDay.day; day++)
      DateTime.utc(_month.year, _month.month, day),
  ];

  /// 选中日期 → 升序的 DateTime 列表（用于查区间、批量写库）。
  List<DateTime> get _selectedDates {
    final List<DateTime> list = _selectedDayKeys.map(_dateFromKey).toList()
      ..sort((DateTime a, DateTime b) => a.compareTo(b));
    return list;
  }

  DateTime _dateFromKey(int key) =>
      DateTime.utc(key ~/ 10000, (key % 10000) ~/ 100, key % 100);

  void _toast(String message) {
    showAppSnackBar(context, message);
  }

  void _toggleDay(DateTime day) {
    final int key = dayKeyOf(day);
    setState(() {
      if (!_selectedDayKeys.add(key)) {
        _selectedDayKeys.remove(key);
      }
    });
  }

  void _replaceSelection(Iterable<DateTime> days) {
    setState(() {
      _selectedDayKeys
        ..clear()
        ..addAll(days.map(dayKeyOf));
    });
  }

  void _invertSelection() {
    final Set<int> all = _daysOfMonth.map(dayKeyOf).toSet();
    final Set<int> inverted = all.difference(_selectedDayKeys);
    _replaceSelection(inverted.map(_dateFromKey));
  }

  void _selectByWeekday(Set<int> weekdays) {
    _replaceSelection(
      _daysOfMonth.where((DateTime day) => weekdays.contains(day.weekday)),
    );
  }

  /// 切换模式：进检查模式先清空选中，避免旧选择残留。
  void _switchMode(bool checkMode) {
    if (_checkMode == checkMode) return;
    setState(() {
      _checkMode = checkMode;
      if (checkMode) _selectedDayKeys.clear();
    });
  }

  // ───────────────────────── 批量写入 ─────────────────────────

  Future<void> _openBatchForm() async {
    if (_selectedDayKeys.isEmpty) {
      _toast('请先选择日期');
      return;
    }
    final BatchEntryDraft? draft = await showBatchEntrySheet(
      context,
      dayCount: _selectedDayKeys.length,
    );
    if (!mounted || draft == null) return;
    await _writeEntries(draft);
  }

  /// 批量写入前的查重 + 冲突确认 + Drift batch 一次性插入。
  Future<void> _writeEntries(BatchEntryDraft draft) async {
    final Map<int, Salary> salaryMap = ref.read(salaryMapProvider);
    final Salary? regular =
        draft.onlyOvertime ? null : salaryMap[draft.salaryId];
    final Salary? overtime = draft.overtimeSalaryId == null
        ? null
        : salaryMap[draft.overtimeSalaryId];
    if (!draft.onlyOvertime && regular == null) {
      _toast('薪水不存在，请刷新后重试');
      return;
    }
    if (overtime == null && (draft.onlyOvertime || draft.hasOvertime)) {
      _toast('加班薪水不存在，请刷新后重试');
      return;
    }
    if (draft.onlyOvertime && overtime == null) {
      _toast('请选择加班薪水');
      return;
    }

    final List<DateTime> days = _selectedDates;
    if (days.isEmpty) return;
    final DateTime end = days.last.add(const Duration(days: 1));

    setState(() => _saving = true);
    try {
      final AppDatabase db = ref.read(appDatabaseProvider);
      final List<TimeEntry> existing =
          await db.fetchEntriesBetween(days.first, end);
      final Set<int> salaryIds = <int>{
        if (regular != null) regular.id,
        if (overtime != null) overtime.id,
      };
      // 冲突定义：同一天、本批任一条薪水已经有记录
      final Set<int> occupied = existing
          .where((TimeEntry e) => salaryIds.contains(e.salaryId))
          .map((TimeEntry e) => dayKeyOf(e.date))
          .toSet();
      final int conflicts =
          days.where((DateTime d) => occupied.contains(dayKeyOf(d))).length;

      if (conflicts > 0) {
        final bool? go = await showDialog<bool>(
          context: context,
          builder: (BuildContext ctx) => AlertDialog(
            title: const Text('存在重复打卡'),
            content: Text(
              '选中的日期中有 $conflicts 天已存在本批薪水的打卡记录，'
              '是否跳过这些日期继续？',
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('跳过并继续'),
              ),
            ],
          ),
        );
        if (go != true) return;
      }

      final List<DateTime> targets = days
          .where((DateTime d) => !occupied.contains(dayKeyOf(d)))
          .toList();
      if (targets.isEmpty) {
        _toast('选中的日期都已有本批薪水的记录');
        return;
      }

      final int? projectId = ref.read(currentProjectIdProvider);
      final List<TimeEntriesCompanion> rows = <TimeEntriesCompanion>[];
      for (final DateTime day in targets) {
        if (regular != null) {
          rows.add(TimeEntriesCompanion.insert(
            salaryId: regular.id,
            date: day,
            durationMinutes: draft.minutes,
            amount: computeAmount(
              type: regular.type,
              rate: regular.rate,
              durationMinutes: draft.minutes,
            ),
            note: Value<String?>(draft.note),
            projectId: Value<int?>(projectId),
            isSettled: Value<bool>(draft.settled),
          ));
        }
        if (overtime != null && (draft.hasOvertime || draft.onlyOvertime)) {
          rows.add(TimeEntriesCompanion.insert(
            salaryId: overtime.id,
            date: day,
            durationMinutes: draft.overtimeMinutes,
            amount: computeAmount(
              type: overtime.type,
              rate: overtime.rate,
              durationMinutes: draft.overtimeMinutes,
            ),
            note: Value<String?>(draft.note),
            projectId: Value<int?>(projectId),
            isSettled: Value<bool>(draft.settled),
          ));
        }
      }

      await db.batchInsertEntries(rows);
      if (!mounted) return;
      setState(() => _selectedDayKeys.clear());
      _toast(conflicts > 0 ? '批量打卡成功，已跳过 $conflicts 天' : '批量打卡成功');
    } catch (error) {
      if (mounted) _toast('批量打卡失败：$error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _batchRest(String note) async {
    if (_selectedDayKeys.isEmpty) {
      _toast('请先选择日期');
      return;
    }
    final List<Salary> salaries =
        ref.read(salaryListProvider).valueOrNull ?? const <Salary>[];
    if (salaries.isEmpty) {
      _toast('请先添加一条薪水');
      return;
    }
    final Salary salary = salaries.firstWhere(
      (Salary s) => s.isDefault,
      orElse: () => salaries.first,
    );

    final List<DateTime> days = _selectedDates;
    setState(() => _saving = true);
    try {
      final AppDatabase db = ref.read(appDatabaseProvider);
      final List<TimeEntry> existing = await db.fetchEntriesBetween(
        days.first,
        days.last.add(const Duration(days: 1)),
      );
      // 已经有休息/请假记录的日子跳过，避免一天多条
      final Set<int> taken = existing
          .where((TimeEntry e) => e.note == '休息' || e.note == '请假')
          .map((TimeEntry e) => dayKeyOf(e.date))
          .toSet();
      final List<DateTime> targets = days
          .where((DateTime d) => !taken.contains(dayKeyOf(d)))
          .toList();
      final int skipped = days.length - targets.length;

      if (targets.isEmpty) {
        _toast('选中的日期都已有记录');
        return;
      }

      final int? projectId = ref.read(currentProjectIdProvider);
      await db.batchInsertEntries(<TimeEntriesCompanion>[
        for (final DateTime day in targets)
          TimeEntriesCompanion.insert(
            salaryId: salary.id,
            date: day,
            durationMinutes: 0,
            amount: 0,
            note: Value<String?>(note),
            projectId: Value<int?>(projectId),
          ),
      ]);

      if (!mounted) return;
      setState(() => _selectedDayKeys.clear());
      _toast(skipped > 0 ? '已添加$note，跳过 $skipped 天' : '已添加$note');
    } catch (error) {
      if (mounted) _toast('操作失败：$error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openAllowance(AdjustmentType type) async {
    await showAllowanceEditor(context, ref, initialType: type);
  }

  // ───────────────────────── UI ─────────────────────────

  @override
  Widget build(BuildContext context) {
    final List<TimeEntry> entries =
        ref.watch(batchMonthEntriesProvider(_month)).valueOrNull ??
        const <TimeEntry>[];
    final List<AllowanceDeduction> adjustments =
        ref.watch(batchMonthAdjustmentsProvider(_month)).valueOrNull ??
        const <AllowanceDeduction>[];
    final Map<int, Salary> salaryMap = ref.watch(salaryMapProvider);

    final PayrollSummary summary = summarize(
      entries: entries,
      salariesById: salaryMap,
      adjustments: adjustments,
    );

    final Map<int, List<TimeEntry>> grouped = <int, List<TimeEntry>>{};
    for (final TimeEntry entry in entries) {
      grouped.putIfAbsent(dayKeyOf(entry.date), () => <TimeEntry>[]).add(entry);
    }
    final Map<int, DayLog> logs = <int, DayLog>{
      for (final MapEntry<int, List<TimeEntry>> pair in grouped.entries)
        pair.key: DayLog.fromEntries(
          utcDay(pair.value.first.date),
          pair.value,
          salaryMap,
        ),
    };

    final Color primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      backgroundColor: AppTheme.canvas,
      appBar: AppBar(
        title: const Text('批量设置工时'),
        centerTitle: true,
        backgroundColor: AppTheme.canvas,
        surfaceTintColor: Colors.transparent,
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 4, 16, _checkMode ? 24 : 12),
        children: <Widget>[
          Center(
            child: _ModeSwitch(checkMode: _checkMode, onChanged: _switchMode),
          ),
          const SizedBox(height: 12),
          MonthSummaryCard(summary: summary),
          const SizedBox(height: 12),
          GlassCard(
            padding: const EdgeInsets.fromLTRB(6, 8, 6, 2),
            radius: AppTheme.radiusCard,
            child: Column(
              children: <Widget>[
                WorkCalendar(
                  month: _month,
                  logs: logs,
                  timeBlockColor: ref.watch(calendarTimeBlockColorProvider),
                  amountBlockColor: ref.watch(calendarAmountBlockColorProvider),
                  readOnly: _checkMode,
                  highlightToday: !_checkMode,
                  selectedDayKeys: _checkMode
                      ? (_checkDay == null
                            ? const <int>{}
                            : <int>{dayKeyOf(_checkDay!)})
                      : _selectedDayKeys,
                  onDayTap: (DateTime date) {
                    if (_checkMode) {
                      // 检查模式：在日历下方展示当天明细（不弹窗）
                      setState(() => _checkDay = date);
                      return;
                    }
                    _toggleDay(date);
                  },
                ),
                _MonthNav(
                  month: _month,
                  onPrev: () {
                    setState(() {
                      _month = DateTime.utc(_month.year, _month.month - 1, 1);
                    });
                  },
                  onNext: () {
                    setState(() {
                      _month = DateTime.utc(_month.year, _month.month + 1, 1);
                    });
                  },
                ),
              ],
            ),
          ),
          if (_checkMode) ...<Widget>[
            const SizedBox(height: 14),
            DayDetailSection(day: _checkDay),
          ],
        ],
      ),
      bottomNavigationBar: _checkMode
          ? null
          : _BottomPanel(
              primary: primary,
              count: _selectedDayKeys.length,
              saving: _saving,
              quickBar: _QuickSelectBar(
                primary: primary,
                count: _selectedDayKeys.length,
                actions: <_QuickAction>[
                  _QuickAction('全选', () => _replaceSelection(_daysOfMonth)),
                  _QuickAction('反选', _invertSelection),
                  _QuickAction(
                    '仅工作日',
                    () => _selectByWeekday(const <int>{1, 2, 3, 4, 5}),
                  ),
                  _QuickAction(
                    '仅周末',
                    () => _selectByWeekday(const <int>{6, 7}),
                  ),
                  _QuickAction(
                    '清空',
                    () => _replaceSelection(const <DateTime>[]),
                  ),
                ],
              ),
              onAllowance: () => _openAllowance(AdjustmentType.allowance),
              onDeduction: () => _openAllowance(AdjustmentType.deduction),
              onRest: _saving ? null : () => _batchRest('休息'),
              onMain: _saving ? null : _openBatchForm,
            ),
    );
  }
}

class _BottomPanel extends StatelessWidget {
  const _BottomPanel({
    required this.primary,
    required this.count,
    required this.saving,
    required this.quickBar,
    required this.onAllowance,
    required this.onDeduction,
    required this.onRest,
    required this.onMain,
  });

  final Color primary;
  final int count;
  final bool saving;
  final Widget quickBar;
  final VoidCallback onAllowance;
  final VoidCallback onDeduction;
  final VoidCallback? onRest;
  final VoidCallback? onMain;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(
            top: BorderSide(color: Colors.black.withValues(alpha: 0.05)),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            quickBar,
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: _SmallAction(
                    label: '补贴',
                    icon: Icons.add_circle_outline,
                    onTap: onAllowance,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SmallAction(
                    label: '扣款',
                    icon: Icons.remove_circle_outline,
                    onTap: onDeduction,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SmallAction(
                    label: '休息',
                    icon: Icons.bedtime_outlined,
                    onTap: onRest,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: onMain,
                style: FilledButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusButton),
                  ),
                ),
                child: saving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        '设置选中日期的工时',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SmallAction extends StatelessWidget {
  const _SmallAction({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Color primary = Theme.of(context).colorScheme.primary;
    return Material(
      color: AppTheme.fieldFill,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(
                icon,
                size: 16,
                color: onTap == null ? AppTheme.subtitleColor : primary,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(fontSize: 13, color: AppTheme.titleColor),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.checkMode, required this.onChanged});

  final bool checkMode;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final Color primary = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppTheme.fieldFill,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _ModeButton(
            label: '编辑模式',
            selected: !checkMode,
            primary: primary,
            onTap: () => onChanged(false),
          ),
          _ModeButton(
            label: '检查模式',
            selected: checkMode,
            primary: primary,
            onTap: () => onChanged(true),
          ),
        ],
      ),
    );
  }
}

class _ModeButton extends StatelessWidget {
  const _ModeButton({
    required this.label,
    required this.selected,
    required this.primary,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? primary : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppTheme.subtitleColor,
          ),
        ),
      ),
    );
  }
}

class _MonthNav extends StatelessWidget {
  const _MonthNav({
    required this.month,
    required this.onPrev,
    required this.onNext,
  });

  final DateTime month;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final Color primary = Theme.of(context).colorScheme.primary;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        TextButton.icon(
          onPressed: onPrev,
          icon: Icon(Icons.chevron_left, size: 18, color: primary),
          label: Text('上个月', style: TextStyle(color: primary, fontSize: 13)),
        ),
        Text(
          monthLabel(month),
          style: TextStyle(fontSize: 13, color: AppTheme.subtitleColor),
        ),
        TextButton.icon(
          onPressed: onNext,
          icon: Icon(Icons.chevron_right, size: 18, color: primary),
          label: Text('下个月', style: TextStyle(color: primary, fontSize: 13)),
          iconAlignment: IconAlignment.end,
        ),
      ],
    );
  }
}

class _QuickAction {
  const _QuickAction(this.label, this.onTap);

  final String label;
  final VoidCallback onTap;
}

class _QuickSelectBar extends StatelessWidget {
  const _QuickSelectBar({
    required this.primary,
    required this.count,
    required this.actions,
  });

  final Color primary;
  final int count;
  final List<_QuickAction> actions;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Text(
              '快速选择',
              style: TextStyle(fontSize: 12, color: AppTheme.subtitleColor),
            ),
            const Spacer(),
            if (count > 0)
              Text(
                '已选 $count 天',
                style: TextStyle(fontSize: 12, color: primary),
              ),
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 30,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: actions.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (BuildContext ctx, int index) {
              final _QuickAction action = actions[index];
              return Material(
                color: AppTheme.fieldFill,
                borderRadius: BorderRadius.circular(8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: action.onTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Center(
                      child: Text(
                        action.label,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.titleColor,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
