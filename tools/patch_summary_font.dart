import 'dart:io';

void main() {
  final File f = File('lib/features/worklog/widgets/month_summary_card.dart');
  var s = f.readAsStringSync();
  // 统一字号常量，四处指标共用，避免以后再出现“某格偏大”。
  s = s.replaceFirst(
    'class MonthSummaryCard extends StatelessWidget {\n'
    '  const MonthSummaryCard({super.key, required this.summary});\n'
    '\n'
    '  final PayrollSummary summary;\n',
    'class MonthSummaryCard extends StatelessWidget {\n'
    '  const MonthSummaryCard({super.key, required this.summary});\n'
    '\n'
    '  final PayrollSummary summary;\n'
    '\n'
    '  /// 四个指标共用同一套字号，改一处即全局生效。\n'
    '  static const double _labelSize = 11.5;\n'
    '  static const double _numberSize = 20;\n'
    '  static const double _unitSize = 11.5;\n',
  );
  s = s.replaceFirst(
    '                fontSize: 12,\n'
    '                height: 1.2,\n'
    '                color: Colors.white.withValues(alpha: 0.82),\n',
    '                fontSize: MonthSummaryCard._labelSize,\n'
    '                height: 1.2,\n'
    '                fontWeight: FontWeight.w400,\n'
    '                color: Colors.white.withValues(alpha: 0.82),\n',
  );
  s = s.replaceFirst(
    '            const SizedBox(height: 6),\n',
    '            const SizedBox(height: 5),\n',
  );
  s = s.replaceFirst(
    '                    style: const TextStyle(\n'
    '                      fontSize: 22,\n'
    '                      height: 1.0,\n'
    '                      letterSpacing: -0.9,\n'
    '                      fontWeight: FontWeight.w700,\n'
    '                      color: Colors.white,\n'
    '                    ),\n',
    '                    style: const TextStyle(\n'
    '                      fontSize: MonthSummaryCard._numberSize,\n'
    '                      height: 1.0,\n'
    '                      letterSpacing: -0.5,\n'
    '                      fontWeight: FontWeight.w700,\n'
    '                      color: Colors.white,\n'
    '                    ),\n',
  );
  s = s.replaceFirst(
    '                    style: TextStyle(\n'
    '                      fontSize: 12,\n'
    '                      height: 1.0,\n'
    '                      fontWeight: FontWeight.w400,\n'
    '                      color: Colors.white.withValues(alpha: 0.80),\n'
    '                    ),\n',
    '                    style: TextStyle(\n'
    '                      fontSize: MonthSummaryCard._unitSize,\n'
    '                      height: 1.0,\n'
    '                      fontWeight: FontWeight.w400,\n'
    '                      color: Colors.white.withValues(alpha: 0.80),\n'
    '                    ),\n',
  );
  f.writeAsStringSync(s);
  stdout.writeln('summary card fonts unified');
}
