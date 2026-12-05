import '../core/enums.dart';
import '../core/duration.dart';
import '../core/money.dart';
import '../data/database/app_database.dart';

/// 日历上一天的聚合结果。
class DayLog {
  const DayLog({
    required this.date,
    required this.entries,
    required this.amount,
    required this.minutes,
    required this.pieceQuantity,
    required this.hasOvertime,
    this.adjustmentAmount = 0,
  });

  final DateTime date;
  final List<TimeEntry> entries;
  final double amount;
  final int minutes;
  final int pieceQuantity;
  final bool hasOvertime;

  /// 当天的补扣净额（补贴 - 扣款）。
  ///
  /// 注意：已隐藏的补扣同样计入。隐藏只是补扣管理页的视图状态，
  /// 首页汇总与日历格子的钱必须照算。
  final double adjustmentAmount;

  bool get isEmpty => entries.isEmpty && adjustmentAmount == 0;
  /// 当天是否只有「休息」记录（休息不显示时长/金额，只在日历上标注）。
  bool get isRest =>
      entries.isNotEmpty &&
      adjustmentAmount == 0 &&
      entries.every((TimeEntry e) => e.note?.trim() == '休息');

  /// 上方蓝色方块文字：计时类显示 8h，纯计件显示 120件。
  String get timeLabel {
    if (minutes > 0) return '${formatHoursShort(minutes)}h';
    if (pieceQuantity > 0) return '$pieceQuantity件';
    // 0 时长也是合法打卡：给一个 0h 方块，避免日历格高度塌陷
    if (entries.isNotEmpty) return '0h';
    return '';
  }

  /// 下方主色方块文字：紧凑金额（工时收入 + 当天补贴 - 当天扣款）。
  String get amountLabel => isEmpty ? '' : formatCompactMoney(amount);

  factory DayLog.fromEntries(
    DateTime date,
    List<TimeEntry> entries,
    Map<int, Salary> salariesById, {
    List<AllowanceDeduction> adjustments = const <AllowanceDeduction>[],
  }) {
    var amount = 0.0;
    var minutes = 0;
    var piece = 0;
    var overtime = false;
    var adjustment = 0.0;

    for (final AllowanceDeduction item in adjustments) {
      adjustment += item.type.isAllowance ? item.amount : -item.amount;
    }

    for (final TimeEntry entry in entries) {
      final Salary? salary = salariesById[entry.salaryId];
      amount += entry.amount;
      if (salary?.type.isPiece ?? false) {
        piece += entry.durationMinutes;
      } else {
        minutes += entry.durationMinutes;
        if (salary?.isOvertime ?? false) overtime = true;
      }
    }

    return DayLog(
      date: date,
      entries: entries,
      amount: amount + adjustment,
      minutes: minutes,
      pieceQuantity: piece,
      hasOvertime: overtime,
      adjustmentAmount: adjustment,
    );
  }
}
