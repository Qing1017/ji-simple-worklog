import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/duration.dart';
import '../../../core/enums.dart';
import '../../../core/money.dart';
import '../../../data/database/app_database.dart';
import '../../../domain/day_item.dart';
import '../../../providers/worklog_providers.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/glass_card.dart';
import '../../../widgets/name_text.dart';
import '../../../widgets/status_tag.dart';
import '../entry_editor_sheet.dart';
import '../../allowance/allowance_editor_sheet.dart';

/// 通用「当日详情」区块：工时 + 补扣混合列表。
///
/// 工时首页与批量设置页（检查模式）共用，保证两处展示口径一致。
class DayDetailSection extends ConsumerWidget {
  const DayDetailSection({super.key, required this.day, this.title = '当日详情'});

  final DateTime? day;
  final String title;

  String _entryLabel(TimeEntry entry, Salary? salary) {
    if (entry.note?.trim() == '休息') return '休息';
    if (salary == null) {
      return '已删除的薪水 · ${entry.durationMinutes} 分钟';
    }
    final String kind =
        salary.salaryType == SalaryKind.overtime ? '加班 ' : '正班 ';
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
    final List<DayItem> items =
        date == null ? const <DayItem>[] : ref.watch(dayDetailProvider(date));
    final Map<int, Salary> salaryMap = ref.watch(salaryMapProvider);
    final Color primary = Theme.of(context).colorScheme.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: <Widget>[
              Text(
                title,
                style: const TextStyle(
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
        else if (items.isEmpty)
          const _DayEmptyHint(text: '该日暂无打卡记录')
        else
          for (final DayItem item in items)
            Padding(
              key: ValueKey<String>(_keyOf(item)),
              padding: const EdgeInsets.only(bottom: 8),
              child: item is DayTimeItem
                  ? _TimeEntryCard(
                      entry: item.entry,
                      label:
                          _entryLabel(item.entry, salaryMap[item.entry.salaryId]),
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

class _DayEmptyHint extends StatelessWidget {
  const _DayEmptyHint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(vertical: 22),
      child: Column(
        children: <Widget>[
          Icon(
            Icons.inbox_outlined,
            size: 28,
            color: AppTheme.subtitleColor.withValues(alpha: 0.6),
          ),
          const SizedBox(height: 8),
          Text(
            text,
            style: const TextStyle(fontSize: 13, color: AppTheme.subtitleColor),
          ),
        ],
      ),
    );
  }
}