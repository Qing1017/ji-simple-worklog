import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/date_x.dart';
import '../../core/duration.dart';
import '../../core/enums.dart';
import '../../core/money.dart';
import '../../data/database/app_database.dart';
import '../../providers/worklog_providers.dart';
import '../../theme/app_theme.dart';
import 'entry_editor_sheet.dart';

Future<void> showDayDetailSheet(
  BuildContext context,
  WidgetRef ref,
  DateTime date,
) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (BuildContext sheetContext) {
      return DayDetailSheet(date: date);
    },
  );
}

class DayDetailSheet extends ConsumerWidget {
  const DayDetailSheet({super.key, required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<TimeEntry> entries =
        ref.watch(monthEntriesProvider).valueOrNull ?? const <TimeEntry>[];
    final Map<int, Salary> salaryMap = ref.watch(salaryMapProvider);
    final List<TimeEntry> dayEntries = entries
        .where((TimeEntry e) => isSameDay(e.date, date))
        .toList();

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Text(
                  '${date.month}月${date.day}日',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.titleColor,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '共 ${dayEntries.length} 条',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.subtitleColor,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    showEntryEditor(context, ref, date: date);
                  },
                  child: const Text('补记'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            if (dayEntries.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(
                  child: Text(
                    '这一天还没有记录',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.subtitleColor,
                    ),
                  ),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: dayEntries.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (BuildContext context, int index) {
                    final TimeEntry entry = dayEntries[index];
                    final Salary? salary = salaryMap[entry.salaryId];
                    final bool isPiece = salary?.type.isPiece ?? false;
                    return Material(
                      color: AppTheme.fieldFill,
                      borderRadius: BorderRadius.circular(
                        AppTheme.radiusButton,
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(
                          AppTheme.radiusButton,
                        ),
                        onTap: () {
                          Navigator.of(context).pop();
                          showEntryEditor(context, ref, entry: entry);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Row(
                                      children: <Widget>[
                                        Flexible(
                                          child: Text(
                                            salary?.name ?? '已删除',
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              color: AppTheme.titleColor,
                                            ),
                                          ),
                                        ),
                                        if (salary?.isOvertime ??
                                            false) ...<Widget>[
                                          const SizedBox(width: 6),
                                          Text(
                                            '加班',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: Theme.of(
                                                context,
                                              ).colorScheme.primary,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      isPiece
                                          ? '${entry.durationMinutes} 件'
                                          : '${formatHoursShort(entry.durationMinutes)} 小时',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.subtitleColor,
                                      ),
                                    ),
                                    if ((entry.note ?? '')
                                        .isNotEmpty) ...<Widget>[
                                      const SizedBox(height: 2),
                                      Text(
                                        entry.note!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppTheme.subtitleColor,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              Text(
                                formatYuan(entry.amount),
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
