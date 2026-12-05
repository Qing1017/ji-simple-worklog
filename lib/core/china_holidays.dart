import 'date_x.dart';

/// 中国法定节假日 / 调休上班日。
///
/// 数据来源：国务院办公厅关于 2025 年、2026 年部分节假日安排的通知
/// （国办发明电〔2024〕7 号、国办发明电〔2025〕7 号）。
///
/// 说明：
/// * 放假期间每一天都会命中，日历上统一显示节日名；
/// * 调休上班日单独标记为「班」，用告警色显示；
/// * 全部内置，飞行模式可用，不依赖网络。
enum ChinaDayKind { holiday, makeUpWorkday }

class ChinaHoliday {
  const ChinaHoliday(this.name, this.kind);

  final String name;
  final ChinaDayKind kind;

  bool get isWorkday => kind == ChinaDayKind.makeUpWorkday;
}

final Map<String, ChinaHoliday> _holidays = <String, ChinaHoliday>{
  ..._span('2025-01-01', '2025-01-01', '元旦'),
  ..._span('2025-01-28', '2025-02-04', '春节'),
  ..._workday(<String>['2025-01-26', '2025-02-08']),
  ..._span('2025-04-04', '2025-04-06', '清明'),
  ..._span('2025-05-01', '2025-05-05', '劳动节'),
  ..._workday(<String>['2025-04-27']),
  ..._span('2025-05-31', '2025-06-02', '端午'),
  ..._span('2025-10-01', '2025-10-08', '国庆'),
  ..._workday(<String>['2025-09-28', '2025-10-11']),
  ..._span('2026-01-01', '2026-01-03', '元旦'),
  ..._workday(<String>['2026-01-04']),
  ..._span('2026-02-15', '2026-02-23', '春节'),
  ..._workday(<String>['2026-02-14', '2026-02-28']),
  ..._span('2026-04-04', '2026-04-06', '清明'),
  ..._span('2026-05-01', '2026-05-05', '劳动节'),
  ..._workday(<String>['2026-05-09']),
  ..._span('2026-06-19', '2026-06-21', '端午'),
  ..._span('2026-09-25', '2026-09-27', '中秋'),
  ..._span('2026-10-01', '2026-10-07', '国庆'),
  ..._workday(<String>['2026-09-20', '2026-10-10']),
};

/// 内置节假日表（2025–2026），作为离线兜底。
Map<String, ChinaHoliday> get builtinChinaHolidays => _holidays;

ChinaHoliday? chinaHolidayOf(DateTime date) => _holidays[ymdOf(date)];

Map<String, ChinaHoliday> _span(String from, String to, String name) {
  final DateTime start = DateTime.parse(from);
  final DateTime end = DateTime.parse(to);
  final Map<String, ChinaHoliday> result = <String, ChinaHoliday>{};
  for (
    DateTime day = DateTime.utc(start.year, start.month, start.day);
    !day.isAfter(DateTime.utc(end.year, end.month, end.day));
    day = DateTime.utc(day.year, day.month, day.day + 1)
  ) {
    result[ymdOf(day)] = ChinaHoliday(name, ChinaDayKind.holiday);
  }
  return result;
}

Map<String, ChinaHoliday> _workday(List<String> days) {
  return <String, ChinaHoliday>{
    for (final String day in days) day: const ChinaHoliday('班', ChinaDayKind.makeUpWorkday),
  };
}