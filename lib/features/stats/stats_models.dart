import 'dart:math' as math;

import '../../core/date_x.dart';
import '../../core/duration.dart';
import '../../core/enums.dart';
import '../../core/money.dart';
import '../../data/database/app_database.dart';
import '../../domain/payroll/payroll_calculator.dart';

enum StatsPeriod { month, year, custom }

class StatsRange {
  const StatsRange({
    required this.period,
    required this.start,
    required this.end,
  });

  final StatsPeriod period;

  /// 含
  final DateTime start;

  /// 不含
  final DateTime end;

  int get dayCount => end.difference(start).inDays;
}

String rangeLabel(StatsRange range) {
  switch (range.period) {
    case StatsPeriod.month:
      return monthLabel(range.start);
    case StatsPeriod.year:
      return '${range.start.year}年';
    case StatsPeriod.custom:
      final DateTime last = range.end.subtract(const Duration(days: 1));
      return '${dateLabel(range.start)} - ${dateLabel(last)}';
  }
}

class StatMetric {
  const StatMetric(this.label, this.value);

  final String label;
  final String value;
}

class DonutSlice {
  const DonutSlice({required this.name, required this.value});

  final String name;
  final double value;
}

class TrendPoint {
  const TrendPoint({
    required this.label,
    required this.income,
    required this.hours,
  });

  final String label;
  final double income;
  final double hours;
}

class StatsData {
  const StatsData({
    required this.range,
    required this.metrics,
    required this.amountSlices,
    required this.hourSlices,
    required this.trend,
  });

  final StatsRange range;
  final List<StatMetric> metrics;
  final List<DonutSlice> amountSlices;
  final List<DonutSlice> hourSlices;
  final List<TrendPoint> trend;

  bool get isEmpty => metrics.every((m) => m.value == '无');

  static StatsData build({
    required StatsRange range,
    required List<TimeEntry> entries,
    required List<AllowanceDeduction> adjustments,
    required Map<int, Salary> salariesById,
  }) {
    var regularMinutes = 0;
    var overtimeMinutes = 0;
    var pieceQuantity = 0;

    var regularAmount = 0.0;
    var overtimeAmount = 0.0;
    var workAmount = 0.0;

    final Set<int> attendanceDays = <int>{};
    final Set<int> regularDays = <int>{};
    final Set<int> overtimeDays = <int>{};

    final Map<int, int> minutesBySalary = <int, int>{};
    final Map<int, double> amountBySalary = <int, double>{};


    for (final TimeEntry entry in entries) {
      // 0 时长记录（如「休息」打卡）不参与工时/天数/收入统计：
      // 既避免平均时薪一类计算除零，也避免把没干活的一天算成出勤。
      if (entry.durationMinutes == 0) continue;
      final Salary? salary = salariesById[entry.salaryId];
      final bool isOvertime = salary?.isOvertime ?? false;
      final bool isPiece = salary?.type.isPiece ?? false;

      attendanceDays.add(dayKeyOf(entry.date));
      if (isOvertime) {
        overtimeDays.add(dayKeyOf(entry.date));
      } else {
        regularDays.add(dayKeyOf(entry.date));
      }

      if (isPiece) {
        pieceQuantity += entry.durationMinutes;
      } else if (isOvertime) {
        overtimeMinutes += entry.durationMinutes;
        overtimeAmount += entry.amount;
      } else {
        regularMinutes += entry.durationMinutes;
        regularAmount += entry.amount;
      }

      workAmount += entry.amount;

      final int salaryId = entry.salaryId;
      amountBySalary[salaryId] = (amountBySalary[salaryId] ?? 0) + entry.amount;
      if (!isPiece) {
        minutesBySalary[salaryId] =
            (minutesBySalary[salaryId] ?? 0) + entry.durationMinutes;
      }
    }

    var allowanceTotal = 0.0;
    var deductionTotal = 0.0;
    for (final AllowanceDeduction item in adjustments) {
      if (item.type.isAllowance) {
        allowanceTotal += item.amount;
      } else {
        deductionTotal += item.amount;
      }
    }

    final double totalIncome = workAmount + allowanceTotal - deductionTotal;

    String hoursText(int minutes) =>
        minutes == 0 ? '无' : '${formatHoursShort(minutes)}h';
    String moneyText(double value) => value == 0 ? '无' : formatYuan(value);
    String daysText(int count) => count == 0 ? '无' : '$count天';

    final List<StatMetric> metrics = <StatMetric>[
      StatMetric('正班工时', hoursText(regularMinutes)),
      StatMetric('加班工时', hoursText(overtimeMinutes)),
      StatMetric('总工时', hoursText(regularMinutes + overtimeMinutes)),
      StatMetric('正班收入', moneyText(regularAmount)),
      StatMetric('加班收入', moneyText(overtimeAmount)),
      StatMetric('时薪收入', moneyText(workAmount)),
      StatMetric('正班天数', daysText(regularDays.length)),
      StatMetric('加班天数', daysText(overtimeDays.length)),
      StatMetric('出勤天数', daysText(attendanceDays.length)),
      StatMetric('补贴金额', moneyText(allowanceTotal)),
      StatMetric('扣款金额', moneyText(deductionTotal)),
      StatMetric('总收入', moneyText(totalIncome)),
      StatMetric('计件数量', pieceQuantity == 0 ? '无' : '$pieceQuantity件'),
    ];

    String salaryName(int id) {
      final Salary? salary = salariesById[id];
      if (salary == null) return '已删除';
      return salary.name;
    }

    List<DonutSlice> toSlices(Map<int, num> raw) {
      final List<DonutSlice> all =
          raw.entries
              .where((e) => e.value > 0)
              .map(
                (e) => DonutSlice(
                  name: salaryName(e.key),
                  value: e.value.toDouble(),
                ),
              )
              .toList()
            ..sort((a, b) => b.value.compareTo(a.value));

      if (all.length <= 5) return all;

      final double rest = all
          .skip(5)
          .fold<double>(0, (sum, item) => sum + item.value);
      return <DonutSlice>[...all.take(5), DonutSlice(name: '其他', value: rest)];
    }

    return StatsData(
      range: range,
      metrics: metrics,
      amountSlices: toSlices(amountBySalary),
      // 这里存的是分钟，环形图按「小时」展示，必须先换算，否则会显示成几千小时。
      hourSlices: toSlices(<int, num>{
        for (final MapEntry<int, int> e in minutesBySalary.entries)
          e.key: e.value / 60,
      }),
      trend: _buildTrend(range, entries),
    );
  }

  static List<TrendPoint> _buildTrend(
    StatsRange range,
    List<TimeEntry> entries,
  ) {
    final bool yearly = range.period == StatsPeriod.year;
    final int count = yearly ? 12 : range.dayCount.clamp(1, 366);

    final List<DateTime> starts = <DateTime>[];
    for (var i = 0; i < count; i++) {
      starts.add(
        yearly
            ? DateTime.utc(range.start.year, i + 1, 1)
            : range.start.add(Duration(days: i)),
      );
    }

    final List<double> income = List<double>.filled(count, 0);
    final List<double> hours = List<double>.filled(count, 0);

    for (final TimeEntry entry in entries) {
      final int index = yearly
          ? entry.date.month - 1
          : entry.date.difference(range.start).inDays;
      if (index < 0 || index >= count) continue;
      income[index] += entry.amount;
      hours[index] += entry.durationMinutes / 60;
    }

    return <TrendPoint>[
      for (var i = 0; i < count; i++)
        TrendPoint(
          label: yearly ? '${i + 1}月' : '${starts[i].day}',
          income: round2(income[i]),
          hours: round2(hours[i]),
        ),
    ];
  }
}

double niceStep(double rawMax, List<double> steps) {
  final double target = math.max(rawMax, 1) / 6;
  for (final double candidate in steps) {
    if (candidate >= target) return candidate;
  }
  return steps.last;
}
