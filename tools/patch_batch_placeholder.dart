import 'dart:io';

void main() {
  final File f = File('lib/features/worklog/batch_entry_sheet.dart');
  String s = f.readAsStringSync().replaceAll('\r\n', '\n');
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
  if (!s.contains(oldText)) {
    stderr.writeln('MISS batch');
    exitCode = 1;
    return;
  }
  f.writeAsStringSync(s.replaceFirst(oldText, newText));

  final File pub = File('pubspec.yaml');
  String p = pub.readAsStringSync();
  p = p.replaceFirst(RegExp(r'^version: .*$', multiLine: true), 'version: 1.3.56+103');
  pub.writeAsStringSync(p);
  stdout.writeln('OK batch + version');
}