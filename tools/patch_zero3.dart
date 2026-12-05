import 'dart:io';

void main() {
  final File file = File('lib/features/worklog/batch_entry_sheet.dart');
  String content = file.readAsStringSync().replaceAll('\r\n', '\n');
  const String blocker = '''    if (minutes <= 0) {
      _toast(salary.type.isPiece ? '请填写件数' : '请填写时长');
      return;
    }
''';
  if (!content.contains(blocker)) {
    stderr.writeln('anchor not found');
    exit(1);
  }
  // 批量打卡同样允许 0：空输入/清空即视为 0 时长（或 0 件）
  content = content.replaceFirst(blocker, '');
  file.writeAsStringSync(content);
  stdout.writeln('patched batch zero guard');
}