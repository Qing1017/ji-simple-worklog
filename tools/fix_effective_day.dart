import 'dart:io';
void main() {
  const String p = 'lib/features/worklog/work_log_page.dart';
  final File f = File(p);
  String s = f.readAsStringSync().replaceAll('\r\n', '\n');
  const String old = '''    final DateTime? effectiveDay = _selectedDay ??
        (_sameMonth(DateTime.now(), month) ? utcDay(DateTime.now()) : null);''';
  const String neu = '''    final DateTime? effectiveDay =
        (_selectedDay != null && _sameMonth(_selectedDay!, month))
            ? _selectedDay
            : (_sameMonth(DateTime.now(), month)
                ? utcDay(DateTime.now())
                : null);''';
  if (!s.contains(old)) { stderr.writeln('not found'); exitCode = 1; return; }
  s = s.replaceFirst(old, neu);
  f.writeAsStringSync(s);
  stdout.writeln('ok');
}
