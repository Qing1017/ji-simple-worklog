/// 金额显示策略：
/// - 费率：去掉多余尾零（23.10 → 23.1）
/// - 金额：固定两位（2406.25、0.00）
/// - 日历小方块：紧凑（69.30 / 246.4 / 1309 / 1.2万）
library;

String _trimZeros(String text) {
  if (!text.contains('.')) return text;
  var end = text.length;
  while (end > 0 && text[end - 1] == '0') {
    end--;
  }
  if (end > 0 && text[end - 1] == '.') end--;
  return text.substring(0, end);
}

/// 去尾零、最多两位小数。用于费率、时长等“参数型”数字。
String formatMoney(num value) => _trimZeros(value.toStringAsFixed(2));

/// 固定两位小数。用于真实金额。
String formatMoneyFixed(num value) => value.toStringAsFixed(2);

/// 带“元”后缀，0 显示为“0元”。
String formatYuan(num value) {
  if (value == 0) return '0元';
  return '${formatMoneyFixed(value)}元';
}

/// 带符号，用于补扣列表（+3660.92 / -120.00）。
String formatSignedMoney(num value) {
  final sign = value > 0 ? '+' : (value < 0 ? '-' : '');
  return '$sign${formatMoneyFixed(value.abs())}';
}

/// 日历方块用的紧凑金额：<100 两位、<1000 一位、其余取整、上万用“万”。
String formatCompactMoney(num value) {
  final abs = value.abs();
  if (abs == 0) return '0';
  if (abs < 100) return formatMoneyFixed(value);
  if (abs < 1000) return value.toStringAsFixed(1);
  if (abs < 10000) return value.round().toString();
  return '${(value / 10000).toStringAsFixed(1)}万';
}

/// 百分比取整，用于环形图标签。
String formatPercent(num value, num total) {
  if (total <= 0) return '0%';
  return '${(value / total * 100).round()}%';
}
