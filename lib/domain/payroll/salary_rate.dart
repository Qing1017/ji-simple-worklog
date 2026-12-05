import '../../core/enums.dart';
import '../../data/database/app_database.dart';
import 'payroll_calculator.dart';

/// 加班薪水「按倍数」计价时的费率推导。
///
/// 规则：最终费率 = 基础正班薪水的 rate × multiplier。
/// 结果四舍五入到 2 位小数后写入 `Salaries.rate`，
/// 这样打卡时按 `rate` 快照计价，后续基础薪水变化不会影响历史记录。
///
/// 抛 [ArgumentError] 的情形：
/// - [base] 不是正班薪水（避免 1.5 倍再叠 1.5 倍的链条）；
/// - [multiplier] 不是正数。
double deriveMultiplierRate({
  required Salary base,
  required double multiplier,
}) {
  if (base.salaryType != SalaryKind.regular) {
    throw ArgumentError('基础薪水必须是正班薪水，当前为 ${base.salaryType.label}');
  }
  if (multiplier <= 0) {
    throw ArgumentError('倍数必须大于 0，当前为 $multiplier');
  }
  return round2(base.rate * multiplier);
}

/// 保存薪水前的统一入口：算出最终写进 `rate` 的值。
///
/// - 正班薪水：直接用用户填写的费率；
/// - 加班 + 按倍数：用 [base] 的费率 × [multiplier]；
/// - 加班 + 固定费用：用用户填写的费率。
///
/// 返回值已按 2 位小数取整，可直接落库。
double resolveSalaryRate({
  required SalaryKind salaryKind,
  required double fixedRate,
  SalaryCalcType? calcType,
  Salary? base,
  double? multiplier,
}) {
  if (salaryKind.isRegular) {
    return round2(fixedRate);
  }
  if (calcType == SalaryCalcType.multiplier) {
    if (base == null) {
      throw ArgumentError('按倍数计价必须选择一条正班薪水作为基准');
    }
    if (multiplier == null) {
      throw ArgumentError('按倍数计价必须填写倍数');
    }
    return deriveMultiplierRate(base: base, multiplier: multiplier);
  }
  return round2(fixedRate);
}

/// 加班薪水的计价摘要，给 UI 展示用（如「1.5 倍 · 23.1 元/时」）。
String describeSalaryRate(Salary salary, {Salary? base}) {
  if (!salary.salaryType.isOvertime) return '';
  if (salary.calcType == SalaryCalcType.multiplier &&
      salary.multiplier != null) {
    final String baseText = base == null ? '基准薪水已删除' : '基准 ${base.name}';
    return '${formatSalaryMultiplier(salary.multiplier!)} 倍 · $baseText';
  }
  return '固定费用';
}

/// 1.5 → 「1.5」，2.0 → 「2」，避免 UI 出现 2.0 倍。
String formatSalaryMultiplier(double value) {
  if (value == value.roundToDouble()) return value.toStringAsFixed(0);
  return value.toString();
}
