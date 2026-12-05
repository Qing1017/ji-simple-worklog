import 'dart:io';

const String oldText = '''    final TextEditingController controller = TextEditingController(
      text: initial < 0
          ? ''
          : (initial == initial.roundToDouble()
                ? initial.round().toString()
                : initial.toStringAsFixed(1)),
    );''';

const String newText = '''    // 0 时留空，只显示占位提示；直接点“确定”仍按 0 处理，不再预填一个 0。
    final TextEditingController controller = TextEditingController(
      text: initial <= 0
          ? ''
          : (initial == initial.roundToDouble()
                ? initial.round().toString()
                : initial.toStringAsFixed(1)),
    );''';

void main() {
  for (final String path in <String>[
    'lib/features/worklog/entry_editor_sheet.dart',
    'lib/features/worklog/batch_entry_sheet.dart',
  ]) {
    final File f = File(path);
    String s = f.readAsStringSync().replaceAll('\r\n', '\n');
    if (!s.contains(oldText)) {
      stderr.writeln('MISS $path');
      exitCode = 1;
      continue;
    }
    s = s.replaceFirst(oldText, newText);
    f.writeAsStringSync(s);
    stdout.writeln('OK $path');
  }
}