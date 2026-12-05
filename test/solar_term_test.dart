import 'package:flutter_test/flutter_test.dart';
import 'package:ji_simple_worklog/core/calendar_label.dart';
import 'package:ji_simple_worklog/core/china_holidays.dart';
import 'package:ji_simple_worklog/core/lunar_x.dart';

void main() {
  test('二十四节气识别', () {
    expect(solarTermOf(DateTime(2026, 2, 4)), '立春');
    expect(solarTermOf(DateTime(2026, 11, 7)), '立冬');
    expect(solarTermOf(DateTime(2026, 12, 7)), '大雪');
    expect(solarTermOf(DateTime(2026, 3, 5)), '惊蛰');
    expect(solarTermOf(DateTime(2025, 12, 21)), '冬至');
    expect(solarTermOf(DateTime(2026, 11, 8)), isNull);
  });

  test('右上角优先级：节假日/调班 > 节气 > 农历', () {
    expect(calendarCornerLabel(DateTime(2026, 2, 17), chinaHolidayOf(DateTime(2026, 2, 17))).text, '春节');
    expect(calendarCornerLabel(DateTime(2026, 2, 14), chinaHolidayOf(DateTime(2026, 2, 14))).text, '调班');
    expect(calendarCornerLabel(DateTime(2026, 11, 7), null).text, '立冬');
    expect(calendarCornerLabel(DateTime(2026, 11, 8), null).kind, CalendarLabelKind.lunar);
  });
}
