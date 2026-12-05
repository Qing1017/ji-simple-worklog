import 'package:lunar/lunar.dart';

/// 日历格子右上角小字的农历部分。
/// 这里只负责「节气」和「农历日」；节假日/调班由 calendar_label.dart 统一编排优先级。
final Map<int, String> _termCache = <int, String>{};
final Map<int, String> _dayCache = <int, String>{};

int _keyOf(DateTime date) => date.year * 10000 + date.month * 100 + date.day;

/// 当天是否是二十四节气，是则返回节气名（立春 / 雨水 / …），否则 null。
String? solarTermOf(DateTime date) {
  final int key = _keyOf(date);
  if (_termCache.containsKey(key)) {
    final String cached = _termCache[key]!;
    return cached.isEmpty ? null : cached;
  }
  final Lunar lunar = Solar.fromYmd(
    date.year,
    date.month,
    date.day,
  ).getLunar();
  final String term = lunar.getJieQi();
  _termCache[key] = term;
  return term.isEmpty ? null : term;
}

/// 纯农历日：初一显示月份（十月 / 冬月 / 腊月），其余显示中文日。
String lunarDayLabel(DateTime date) {
  final int key = _keyOf(date);
  final String? cached = _dayCache[key];
  if (cached != null) return cached;

  final Lunar lunar = Solar.fromYmd(
    date.year,
    date.month,
    date.day,
  ).getLunar();
  final String label;
  if (lunar.getDayInChinese() == '初一') {
    label = '${lunar.getMonthInChinese()}月';
  } else {
    label = lunar.getDayInChinese();
  }
  _dayCache[key] = label;
  return label;
}

/// 节气优先 → 农历初一显示月份 → 其余显示农历日。
String lunarLabel(DateTime date) => solarTermOf(date) ?? lunarDayLabel(date);