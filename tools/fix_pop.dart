import 'dart:io';

void main() {
  final file = File('lib/features/worklog/entry_editor_sheet.dart');
  var src = file.readAsStringSync();
  src = src.replaceFirst('\r\n', '\n'); // normalize once for safety? keep it simple
  final oldPart = '        amount: amount,\n        note: note,\n      );\n    }\n    if (!mounted) return;\n    Navigator.of(context).pop();\n  }';
  final newPart = '        amount: amount,\n        note: note,\n      );\n    }\n    if (!mounted) return;\n    // 回传最终日期，首页据此同步日历高亮\n    Navigator.of(context).pop(_date);\n  }';
  // 文件是 CRLF，统一成 LF 后再替换，最后仍写 LF（Dart 不受影响）
  src = src.replaceAll('\r\n', '\n');
  if (!src.contains(oldPart)) {
    stderr.writeln('anchor not found');
    exit(1);
  }
  src = src.replaceFirst(oldPart, newPart);
  file.writeAsStringSync(src);
  stdout.writeln('pop updated');
}
