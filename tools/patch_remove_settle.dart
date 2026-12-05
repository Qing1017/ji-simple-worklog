import 'dart:io';

void main() {
  final File stats = File('lib/features/stats/stats_models.dart');
  var s = stats.readAsStringSync();
  s = s.replaceFirst('    var pending = 0.0;\n    var settled = 0.0;\n', '');
  s = s.replaceFirst(
    '      workAmount += entry.amount;\n'
    '      if (entry.isSettled) {\n'
    '        settled += entry.amount;\n'
    '      } else {\n'
    '        pending += entry.amount;\n'
    '      }\n',
    '      workAmount += entry.amount;\n',
  );
  s = s.replaceFirst(
    "      StatMetric('待结算', moneyText(pending)),\n"
    "      StatMetric('已结算', moneyText(settled)),\n",
    '',
  );
  stats.writeAsStringSync(s);

  final File editor = File('lib/features/worklog/entry_editor_sheet.dart');
  var e = editor.readAsStringSync();
  e = e.replaceFirst('  bool _settled = false;\n', '');
  e = e.replaceFirst('    _settled = entry?.isSettled ?? false;\n', '');
  e = e.replaceFirst(
    "        _switchRow(\n"
    "          label: '已结算',\n"
    "          value: _settled,\n"
    "          onChanged: (bool value) => setState(() => _settled = value),\n"
    "        ),\n",
    '',
  );
  e = e.replaceAll('isSettled: _settled,', 'isSettled: false,');
  editor.writeAsStringSync(e);
  stdout.writeln('settlement removed from editor + stats');
}
