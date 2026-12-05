import 'package:flutter_test/flutter_test.dart';
import 'package:ji_simple_worklog/core/lunar_x.dart';

void main() {
  test('任意年份都能算出 24 个节气', () {
    for (final int year in <int>[2026, 2027, 2028, 2030, 2035, 2050]) {
      final List<String> found = <String>[];
      for (int m = 1; m <= 12; m++) {
        for (int d = 1; d <= 31; d++) {
          final DateTime date = DateTime(year, m, d);
          if (date.month != m) continue;
          final String? term = solarTermOf(date);
          if (term != null) found.add('$m-$d $term');
        }
      }
      expect(found.length, 24, reason: '$year 年节气数量');
      // ignore: avoid_print
      print('$year: ${found.take(4).join(" | ")} … ${found.last}');
    }
  });
}
