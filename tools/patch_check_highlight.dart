import 'dart:io';

void main() {
  final File cal = File('lib/features/worklog/widgets/work_calendar.dart');
  var c = cal.readAsStringSync();
  c = c.replaceFirst(
    '    this.readOnly = false,\n    this.hideOutsideDays = true,\n',
    '    this.readOnly = false,\n    this.hideOutsideDays = true,\n    this.highlightToday = true,\n',
  );
  c = c.replaceFirst(
    '  /// 只显示当月：上/下月的日期格子留白，不渲染灰色数字，也不可点击。\n  final bool hideOutsideDays;\n',
    '  /// 只显示当月：上/下月的日期格子留白，不渲染灰色数字，也不可点击。\n  final bool hideOutsideDays;\n\n  /// 是否自动高亮“今天”。批量设置页的检查模式只看用户点选的那天，传 false。\n  final bool highlightToday;\n',
  );
  c = c.replaceFirst(
    '                            isToday: isSameDay(cells[row * 7 + col], today),\n',
    '                            isToday:\n                                highlightToday &&\n                                isSameDay(cells[row * 7 + col], today),\n',
  );
  c = c.replaceFirst(
    '                            selected:\n'
    '                                !readOnly &&\n'
    '                                selectedDayKeys.contains(\n'
    '                                  dayKeyOf(cells[row * 7 + col]),\n'
    '                                ),\n',
    '                            selected: selectedDayKeys.contains(\n'
    '                              dayKeyOf(cells[row * 7 + col]),\n'
    '                            ),\n',
  );
  cal.writeAsStringSync(c);

  final File batch = File('lib/features/worklog/batch_clock_page.dart');
  var b = batch.readAsStringSync();
  b = b.replaceFirst(
    '                  readOnly: _checkMode,\n'
    '                  selectedDayKeys: _selectedDayKeys,\n',
    '                  readOnly: _checkMode,\n'
    '                  highlightToday: !_checkMode,\n'
    '                  selectedDayKeys: _checkMode\n'
    '                      ? (_checkDay == null\n'
    '                            ? const <int>{}\n'
    '                            : <int>{dayKeyOf(_checkDay!)})\n'
    '                      : _selectedDayKeys,\n',
  );
  batch.writeAsStringSync(b);
  stdout.writeln('check-mode highlight patched');
}
