import 'dart:io';

void main() {
  final File f = File('lib/features/worklog/work_log_page.dart');
  var s = f.readAsStringSync();
  s = s.replaceFirst(
    '                child: WorkCalendar(\n'
    '                  month: month,\n'
    '                  logs: logs,\n',
    '                child: WorkCalendar(\n'
    '                  month: month,\n'
    '                  logs: logs,\n'
    '                  // 一旦用户点选了某一天，就取消“今天”的自动高亮，\n'
    '                  // 保证任何时刻日历上只有一个高亮格子。\n'
    '                  highlightToday: !(_selectedDay != null &&\n'
    '                      _sameMonth(_selectedDay!, month)),\n',
  );
  f.writeAsStringSync(s);
  stdout.writeln('home calendar highlight patched');
}
