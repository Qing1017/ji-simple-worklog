import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/china_holidays.dart';
import '../../../core/date_x.dart';
import '../../../core/calendar_label.dart';
import '../../../domain/day_log.dart';
import '../../../providers/holiday_providers.dart';
import '../../../theme/app_theme.dart';

/// 高度定制的月历：周一开头、六行固定高度、今天高亮、双色方块。
///
/// 传入 [selectedDayKeys] 即进入多选模式（批量设置工时用），
/// 选中格用主色描边 + 浅主色底，与“今天”的样式区分开。
class WorkCalendar extends ConsumerWidget {
  const WorkCalendar({
    super.key,
    required this.month,
    required this.logs,
    required this.onDayTap,
    this.selectedDayKeys = const <int>{},
    this.readOnly = false,
    this.hideOutsideDays = true,
    this.highlightToday = true,
    this.timeBlockColor,
    this.amountBlockColor,
  });

  final DateTime month;
  final Map<int, DayLog> logs;
  final ValueChanged<DateTime> onDayTap;
  final Set<int> selectedDayKeys;

  /// 检查模式：不可多选，格子直接显示当天总收入（大字）。
  final bool readOnly;

  /// 只显示当月：上/下月的日期格子留白，不渲染灰色数字，也不可点击。
  final bool hideOutsideDays;

  /// 是否自动高亮“今天”。批量设置页的检查模式只看用户点选的那天，传 false。
  final bool highlightToday;

  /// 双色块颜色；为空时工时块用默认蓝、金额块跟随主题主色。
  final Color? timeBlockColor;
  final Color? amountBlockColor;

  static const double rowHeight = 66;

  static const List<String> _weekdays = <String>[
    '一',
    '二',
    '三',
    '四',
    '五',
    '六',
    '日',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Map<String, ChinaHoliday> holidays = ref.watch(holidayMapProvider);
    final DateTime first = monthStart(month);
    final int leading = first.weekday - 1; // 周一 = 0
    final List<DateTime> cells = <DateTime>[
      for (var i = 0; i < 42; i++) first.add(Duration(days: i - leading)),
    ];
    final DateTime today = utcDay(DateTime.now());
    final Color primary = Theme.of(context).colorScheme.primary;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox(
          height: 24,
          child: Row(
            children: <Widget>[
              for (final String label in _weekdays)
                Expanded(
                  child: Center(
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.subtitleColor,
                        shadows: <Shadow>[
                          Shadow(color: Color(0xE6FFFFFF), blurRadius: 4),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        for (var row = 0; row < 6; row++)
          Row(
            children: <Widget>[
              for (var col = 0; col < 7; col++)
                Expanded(
                  child: SizedBox(
                    height: rowHeight,
                    child:
                        (hideOutsideDays &&
                            cells[row * 7 + col].month != month.month)
                        ? const SizedBox.shrink()
                        : _DayCell(
                            date: cells[row * 7 + col],
                            inMonth: true,
                            isToday:
                                highlightToday &&
                                isSameDay(cells[row * 7 + col], today),
                            selected: selectedDayKeys.contains(
                              dayKeyOf(cells[row * 7 + col]),
                            ),
                            log: logs[dayKeyOf(cells[row * 7 + col])],
                            primary: primary,
                            readOnly: readOnly,
                            timeBlockColor:
                                timeBlockColor ?? AppTheme.blockTime,
                            amountBlockColor: amountBlockColor ?? primary,
                            holidays: holidays,
                            onTap: onDayTap,
                          ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

Widget _cornerText(CalendarCornerLabel label, Color primary) {
  final Color color = switch (label.kind) {
    CalendarLabelKind.festival || CalendarLabelKind.workday => AppTheme.danger,
    CalendarLabelKind.solarTerm => primary,
    CalendarLabelKind.lunar => AppTheme.subtitleColor,
  };
  return Text(
    label.text,
    maxLines: 1,
    overflow: TextOverflow.clip,
    style: TextStyle(
      fontSize: 9,
      height: 1.2,
      fontWeight: label.isHighlighted ? FontWeight.w600 : FontWeight.w400,
      color: color,
      shadows: const <Shadow>[
        Shadow(color: Color(0xE6FFFFFF), blurRadius: 3),
      ],
    ),
  );
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.inMonth,
    required this.isToday,
    required this.selected,
    required this.log,
    required this.primary,
    required this.readOnly,
    required this.timeBlockColor,
    required this.amountBlockColor,
    required this.holidays,
    required this.onTap,
  });

  final DateTime date;
  final bool inMonth;
  final bool isToday;
  final bool selected;
  final DayLog? log;
  final Color primary;
  final bool readOnly;
  final Color timeBlockColor;
  final Color amountBlockColor;
  final Map<String, ChinaHoliday> holidays;
  final ValueChanged<DateTime> onTap;

  @override
  Widget build(BuildContext context) {
    final DayLog? dayLog = log != null && !log!.isEmpty ? log : null;
    final bool hasData = dayLog != null;
    final ChinaHoliday? holiday = holidays[ymdOf(date)];

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onTap(date),
      child: Container(
        margin: const EdgeInsets.all(1.5),
        padding: const EdgeInsets.fromLTRB(3, 3, 3, 4),
        decoration: BoxDecoration(
          color: selected
              ? primary.withValues(alpha: 0.18)
              : (isToday ? primary.withValues(alpha: 0.12) : null),
          borderRadius: BorderRadius.circular(6),
          border: selected
              ? Border.all(color: primary, width: 1.4)
              : (isToday ? Border.all(color: primary, width: 1.2) : null),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '${date.day}',
                  style: TextStyle(
                    fontSize: 15,
                    height: 1,
                    fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                    color: inMonth
                        ? AppTheme.titleColor
                        : AppTheme.subtitleColor.withValues(alpha: 0.5),
                    shadows: const <Shadow>[
                      Shadow(color: Color(0xF2FFFFFF), blurRadius: 5),
                    ],
                  ),
                ),
                const Spacer(),
                if (isToday)
                  Text(
                    '今天',
                    style: TextStyle(
                      fontSize: 9,
                      height: 1.2,
                      color: primary,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                else if (inMonth)
                  _cornerText(calendarCornerLabel(date, holiday), primary),
              ],
            ),
            const SizedBox(height: 3),
            if (readOnly)
              // 检查模式：不显示双色块，直接把当天总收入用大字放在格子中央。
              Expanded(
                child: Center(
                  child: (dayLog?.isRest ?? false)
                      ? Text(
                          '休息',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: primary,
                          ),
                        )
                      : hasData
                      ? FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '¥${dayLog.amountLabel}',
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.1,
                              fontWeight: FontWeight.w700,
                              color: primary,
                              fontFeatures: const <FontFeature>[
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              )
            else if ((dayLog?.isRest ?? false))
              Container(
                height: 39,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '休息',
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 10,
                    height: 1.1,
                    fontWeight: FontWeight.w700,
                    color: primary,
                  ),
                ),
              )
            else if (hasData) ...<Widget>[
              _Block(text: dayLog.timeLabel, color: timeBlockColor),
              const SizedBox(height: 1),
              _Block(text: dayLog.amountLabel, color: amountBlockColor),
            ],
          ],
        ),
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (text.isEmpty) return const SizedBox.shrink();
    return Container(
      height: 19,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.clip,
        style: const TextStyle(
          fontSize: 9.5,
          height: 1.1,
          color: Colors.white,
          fontWeight: FontWeight.w500,
          fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
