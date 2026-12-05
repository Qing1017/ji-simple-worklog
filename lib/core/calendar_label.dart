import 'china_holidays.dart';
import 'lunar_x.dart';

/// 日历右上角小字的优先级：
/// 节假日名称 > 调班（班） > 二十四节气 > 农历日。
enum CalendarLabelKind { festival, workday, solarTerm, lunar }

class CalendarCornerLabel {
  const CalendarCornerLabel(this.text, this.kind);

  final String text;
  final CalendarLabelKind kind;

  bool get isHighlighted => kind != CalendarLabelKind.lunar;
}

CalendarCornerLabel calendarCornerLabel(DateTime date, ChinaHoliday? holiday) {
  if (holiday != null) {
    if (holiday.isWorkday) {
      return const CalendarCornerLabel('调班', CalendarLabelKind.workday);
    }
    return CalendarCornerLabel(holiday.name, CalendarLabelKind.festival);
  }
  final String? term = solarTermOf(date);
  if (term != null) {
    return CalendarCornerLabel(term, CalendarLabelKind.solarTerm);
  }
  return CalendarCornerLabel(lunarDayLabel(date), CalendarLabelKind.lunar);
}