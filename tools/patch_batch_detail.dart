import 'dart:io';

void main() {
  final File f = File('lib/features/worklog/batch_clock_page.dart');
  var s = f.readAsStringSync();

  // 1) state field
  s = s.replaceFirst(
    '  bool _checkMode = false;\n',
    '  bool _checkMode = false;\n  DateTime? _checkDay;\n',
  );

  // 2) check-mode tap: inline select instead of dialog
  s = s.replaceFirst(
    '                  onDayTap: (DateTime date) {\n'
    '                    if (_checkMode) {\n'
    '                      // 检查模式：只有当天有记录才弹明细\n'
    '                      final DayLog? log = logs[dayKeyOf(date)];\n'
    '                      if (log != null && !log.isEmpty) {\n'
    '                        showDayDetailSheet(context, ref, date);\n'
    '                      }\n'
    '                      return;\n'
    '                    }\n',
    '                  onDayTap: (DateTime date) {\n'
    '                    if (_checkMode) {\n'
    '                      // 检查模式：在日历下方展示当天明细（不弹窗）\n'
    '                      setState(() => _checkDay = date);\n'
    '                      return;\n'
    '                    }\n',
  );

  // 3) inline detail below calendar hint
  s = s.replaceFirst(
    "          if (_checkMode) ...<Widget>[\n"
    "            const SizedBox(height: 10),\n"
    "            Text(\n"
    "              '检查模式：点击有记录的日期查看当天明细',\n"
    "              textAlign: TextAlign.center,\n"
    "              style: TextStyle(fontSize: 12, color: AppTheme.subtitleColor),\n"
    "            ),\n"
    "          ],\n",
    "          if (_checkMode) ...<Widget>[\n"
    "            const SizedBox(height: 14),\n"
    "            DayDetailSection(day: _checkDay),\n"
    "          ],\n",
  );

  // 4) clear selected check day when month changes
  s = s.replaceAll(
    'setState(() {\n'
    '                        _month = DateTime.utc(_month.year, _month.month - 1, 1);\n'
    '                      });',
    'setState(() {\n'
    '                        _month = DateTime.utc(_month.year, _month.month - 1, 1);\n'
    '                        _checkDay = null;\n'
    '                      });',
  );
  s = s.replaceAll(
    'setState(() {\n'
    '                        _month = DateTime.utc(_month.year, _month.month + 1, 1);\n'
    '                      });',
    'setState(() {\n'
    '                        _month = DateTime.utc(_month.year, _month.month + 1, 1);\n'
    '                        _checkDay = null;\n'
    '                      });',
  );

  // 5) clear when switching modes
  s = s.replaceFirst(
    '    if (_checkMode == checkMode) return;\n',
    '    if (_checkMode == checkMode) return;\n',
  );

  // 6) import
  s = s.replaceFirst(
    "import '../widgets/glass_card.dart';",
    "import '../widgets/glass_card.dart';\nimport 'widgets/day_detail_section.dart';",
  );

  f.writeAsStringSync(s);
  stdout.writeln('batch check-mode detail inlined');
}
