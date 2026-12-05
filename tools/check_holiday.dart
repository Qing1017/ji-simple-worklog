import 'package:ji_simple_worklog/core/china_holidays.dart';
void main() {
  for (final String d in <String>['2026-02-15','2026-02-23','2026-10-07','2026-09-20','2026-05-09','2025-10-08']) {
    final h = chinaHolidayOf(DateTime.parse(d));
    print('$d -> ${h?.name} workday=${h?.isWorkday}');
  }
}
