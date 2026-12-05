import 'dart:io';
void main() {
  final f = File('lib/features/worklog/work_log_page.dart');
  var s = f.readAsStringSync();
  s = s.replaceFirst(
    '        final DateTime adjustDate = _defaultEntryDate();\n        if (mounted) setState(() => _selectedDay = adjustDate);\n        await showAllowanceEditor(',
    '        final DateTime adjustDate = _defaultEntryDate();\n        if (mounted) setState(() => _selectedDay = adjustDate);\n        // 补扣按「月」归属：把补扣页也切到当前日历月，避免看不到刚加的记录。\n        ref.read(allowanceMonthProvider.notifier).state =\n            monthStart(ref.read(selectedMonthProvider));\n        await showAllowanceEditor(',
  );
  f.writeAsStringSync(s);
}
