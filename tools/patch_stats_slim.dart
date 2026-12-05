import 'dart:io';

void main() {
  final File f = File('lib/features/stats/stats_page.dart');
  var s = f.readAsStringSync();

  // 1) 去掉图表 import
  s = s.replaceFirst("import 'widgets/donut_chart.dart';\n", '');
  s = s.replaceFirst("import 'widgets/trend_chart.dart';\n", '');

  // 2) 删除四个图表板块
  final String startMarker = "            const SizedBox(height: 18),\n"
      "            const _SectionTitle('薪水分布'),";
  final int start = s.indexOf(startMarker);
  final int end = s.indexOf(
    'GlassCard(child: TrendChart(points: data.trend, isIncome: false)),',
  );
  if (start < 0 || end < 0) {
    throw StateError('chart section markers not found');
  }
  final int endLine =
      s.indexOf('\n', end + 'GlassCard(child: TrendChart(points: data.trend, isIncome: false)),'.length);
  s = s.replaceRange(start, endLine + 1, '');
  f.writeAsStringSync(s);
  stdout.writeln('stats charts removed');
}
