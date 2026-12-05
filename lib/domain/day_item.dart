import '../data/database/app_database.dart';

/// 当日详情里的混合条目：工时记录或补贴/扣款。
///
/// 两张表的主键会重复（工时 1 / 补扣 1），所以列表 Key 必须带类型前缀。
sealed class DayItem {
  const DayItem();
}

final class DayTimeItem extends DayItem {
  const DayTimeItem(this.entry);

  final TimeEntry entry;
}

final class DayAdjustmentItem extends DayItem {
  const DayAdjustmentItem(this.adjustment);

  final AllowanceDeduction adjustment;
}
