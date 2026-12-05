import 'dart:io';

void main() {
  final File f = File('lib/features/settings/theme_page.dart');
  String s = f.readAsStringSync();
  const String start = '  CalendarBlockColors get _blocks =>';
  const String end = '  void _pickColor() {';
  while ((s.split(start).length - 1) > 1) {
    final int first = s.indexOf(start);
    final int stop = s.indexOf(end, first);
    s = s.substring(0, first) + s.substring(stop);
  }
  f.writeAsStringSync(s);
  stdout.writeln('blocks=${s.split(start).length - 1} size=${s.length}');
}