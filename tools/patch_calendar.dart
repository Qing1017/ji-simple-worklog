import 'dart:io';

void main() {
  const String path = 'lib/features/worklog/widgets/work_calendar.dart';
  final File file = File(path);
  String s = file.readAsStringSync();

  s = s.replaceFirst('    this.readOnly = false,\n  });',
      '    this.readOnly = false,\n    this.hideOutsideDays = true,\n  });');

  s = s.replaceFirst(
      '  /// 检查模式：不可多选，格子直接显示当天总收入（大字）。\n  final bool readOnly;',
      '  /// 检查模式：不可多选，格子直接显示当天总收入（大字）。\n'
      '  final bool readOnly;\n\n'
      '  /// 只显示当月：上/下月的日期格子留白，不渲染灰色数字，也不可点击。\n'
      '  final bool hideOutsideDays;');

  const String oldCell = '''                    child: _DayCell(
                      date: cells[row * 7 + col],
                      inMonth: cells[row * 7 + col].month == month.month,
                      isToday: isSameDay(cells[row * 7 + col], today),
                      selected: !readOnly &&
                          selectedDayKeys.contains(dayKeyOf(cells[row * 7 + col])),
                      log: logs[dayKeyOf(cells[row * 7 + col])],
                      primary: primary,
                      readOnly: readOnly,
                      onTap: onDayTap,
                    ),''';
  const String newCell = '''                    child: (hideOutsideDays &&
                            cells[row * 7 + col].month != month.month)
                        ? const SizedBox.shrink()
                        : _DayCell(
                            date: cells[row * 7 + col],
                            inMonth: true,
                            isToday: isSameDay(cells[row * 7 + col], today),
                            selected: !readOnly &&
                                selectedDayKeys.contains(
                                    dayKeyOf(cells[row * 7 + col])),
                            log: logs[dayKeyOf(cells[row * 7 + col])],
                            primary: primary,
                            readOnly: readOnly,
                            onTap: onDayTap,
                          ),''';

  if (!s.contains(oldCell)) {
    stderr.writeln('cell block not found');
    exitCode = 1;
    return;
  }
  s = s.replaceFirst(oldCell, newCell);
  file.writeAsStringSync(s);
  stdout.writeln('patched');
}