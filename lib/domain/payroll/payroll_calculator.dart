import '../../core/enums.dart';
import '../../data/database/app_database.dart';

/// 日薪按 8 小时折算。
const int standardDailyMinutes = 480;

double round2(num value) => (value * 100).roundToDouble() / 100;

/// 计件时 durationMinutes 存的是“件数”。
double computeAmount({
  required SalaryType type,
  required double rate,
  required int durationMinutes,
}) {
  switch (type) {
    case SalaryType.hourly:
      return round2(durationMinutes / 60 * rate);
    case SalaryType.daily:
      return round2(durationMinutes / standardDailyMinutes * rate);
    case SalaryType.piece:
      return round2(durationMinutes * rate);
  }
}

class PayrollSummary {
  const PayrollSummary({
    required this.regularMinutes,
    required this.overtimeMinutes,
    required this.pieceQuantity,
    required this.workAmount,
    required this.allowanceTotal,
    required this.deductionTotal,
    required this.entryCount,
  });

  final int regularMinutes;
  final int overtimeMinutes;
  final int pieceQuantity;
  final int entryCount;
  final double workAmount;
  final double allowanceTotal;
  final double deductionTotal;

  double get adjustmentTotal => allowanceTotal - deductionTotal;

  double get totalIncome => workAmount + adjustmentTotal;

  double get regularHours => regularMinutes / 60;

  double get overtimeHours => overtimeMinutes / 60;

  double get totalHours => (regularMinutes + overtimeMinutes) / 60;

  bool get isEmpty =>
      entryCount == 0 && allowanceTotal == 0 && deductionTotal == 0;

  static const PayrollSummary empty = PayrollSummary(
    regularMinutes: 0,
    overtimeMinutes: 0,
    pieceQuantity: 0,
    workAmount: 0,
    allowanceTotal: 0,
    deductionTotal: 0,
    entryCount: 0,
  );
}

PayrollSummary summarize({
  required List<TimeEntry> entries,
  required Map<int, Salary> salariesById,
  required List<AllowanceDeduction> adjustments,
}) {
  var regularMinutes = 0;
  var overtimeMinutes = 0;
  var pieceQuantity = 0;
  var workAmount = 0.0;

  for (final TimeEntry entry in entries) {
    final Salary? salary = salariesById[entry.salaryId];
    final bool isOvertime = salary?.isOvertime ?? false;
    final bool isPiece = salary?.type.isPiece ?? false;

    if (isPiece) {
      pieceQuantity += entry.durationMinutes;
    } else if (isOvertime) {
      overtimeMinutes += entry.durationMinutes;
    } else {
      regularMinutes += entry.durationMinutes;
    }
    workAmount += entry.amount;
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

  return PayrollSummary(
    regularMinutes: regularMinutes,
    overtimeMinutes: overtimeMinutes,
    pieceQuantity: pieceQuantity,
    workAmount: round2(workAmount),
    allowanceTotal: round2(allowanceTotal),
    deductionTotal: round2(deductionTotal),
    entryCount: entries.length,
  );
}
