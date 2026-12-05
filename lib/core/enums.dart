enum SalaryType { hourly, daily, piece }

extension SalaryTypeX on SalaryType {
  String get label => switch (this) {
    SalaryType.hourly => '时薪',
    SalaryType.daily => '日薪',
    SalaryType.piece => '计件',
  };

  String get rateUnit => switch (this) {
    SalaryType.hourly => '元/时',
    SalaryType.daily => '元/天',
    SalaryType.piece => '元/件',
  };

  /// 计件没有“时长”，只有件数。
  bool get isPiece => this == SalaryType.piece;
}

/// 薪水角色。替代旧的 `is_overtime` 布尔字段。
///
/// - [regular] 正班薪水，是加班倍数计算的基准；
/// - [overtime] 加班薪水，费率可以按倍数从某条正班薪水推导。
enum SalaryKind { regular, overtime }

extension SalaryKindX on SalaryKind {
  String get label => switch (this) {
    SalaryKind.regular => '正班',
    SalaryKind.overtime => '加班',
  };

  bool get isRegular => this == SalaryKind.regular;

  bool get isOvertime => this == SalaryKind.overtime;
}

/// 加班薪水的计价方式，仅对 [SalaryKind.overtime] 有意义。
enum SalaryCalcType { multiplier, fixed }

extension SalaryCalcTypeX on SalaryCalcType {
  String get label => switch (this) {
    SalaryCalcType.multiplier => '按倍数',
    SalaryCalcType.fixed => '固定费用',
  };

  bool get isMultiplier => this == SalaryCalcType.multiplier;
}

enum AdjustmentType { allowance, deduction }

extension AdjustmentTypeX on AdjustmentType {
  String get label => switch (this) {
    AdjustmentType.allowance => '补贴',
    AdjustmentType.deduction => '扣款',
  };

  bool get isAllowance => this == AdjustmentType.allowance;

  /// 参与汇总时的符号。
  double get sign => isAllowance ? 1 : -1;
}
