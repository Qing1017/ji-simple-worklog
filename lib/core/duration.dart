/// 时长展示：480 → 8，450 → 7.5，90 → 1.5。
String formatHoursShort(int minutes) {
  if (minutes <= 0) return '0';
  final double hours = minutes / 60;
  if (hours == hours.roundToDouble()) return hours.toStringAsFixed(0);
  return hours.toStringAsFixed(1);
}

/// 计时器文本：01:23:45 / 12:34。
String formatClock(int totalSeconds) {
  final int seconds = totalSeconds < 0 ? 0 : totalSeconds;
  final int h = seconds ~/ 3600;
  final int m = (seconds % 3600) ~/ 60;
  final int s = seconds % 60;
  final String mm = m.toString().padLeft(2, '0');
  final String ss = s.toString().padLeft(2, '0');
  if (h > 0) return '${h.toString().padLeft(2, '0')}:$mm:$ss';
  return '$mm:$ss';
}
