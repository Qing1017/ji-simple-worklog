import 'dart:io';

void main() {
  final File f = File('lib/features/worklog/work_log_page.dart');
  var s = f.readAsStringSync();

  // 1) 去掉标题行参数与调用处
  s = s.replaceFirst('    required this.onLearnMore,\n', '');
  s = s.replaceFirst('  final VoidCallback onLearnMore;\n', '');
  s = s.replaceFirst(
    "              onLearnMore: () =>\n"
    "                  _toast('点下方按钮，直接为这一天补一条工时记录'),\n",
    '',
  );

  // 2) 删除星期常量
  s = s.replaceFirst(
    '  static const List<String> _weekdays = <String>[\n'
    "    '周一',\n"
    "    '周二',\n"
    "    '周三',\n"
    "    '周四',\n"
    "    '周五',\n"
    "    '周六',\n"
    "    '周日',\n"
    '  ];\n'
    '\n',
    '',
  );

  // 3) 删除「快捷打卡 + / 日期 / 了解快捷打卡？」整行
  final int start = s.indexOf('    final String dateText =');
  final int end = s.indexOf('        const SizedBox(height: 12),');
  if (start > 0 && end > start) {
    s = s.replaceRange(
      start,
      end + '        const SizedBox(height: 12),\n'.length,
      '',
    );
  }

  f.writeAsStringSync(s);
  stdout.writeln('quick clock hint removed');
}
