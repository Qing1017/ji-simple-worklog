import 'dart:io';

void main() {
  final File file =
      File('lib/features/worklog/entry_editor_sheet.dart');
  String content = file.readAsStringSync().replaceAll('\r\n', '\n');
  var changed = 0;

  // 1) 空输入点「确定」视为 0（原来返回 null，表现成“点了没反应”）
  const String oldParsed = '''                        final double? parsed = double.tryParse(
                          controller.text.trim(),
                        );
                        Navigator.of(ctx).pop(parsed);''';
  const String newParsed = '''                        final String raw = controller.text.trim();
                        final double? parsed =
                            raw.isEmpty ? 0 : double.tryParse(raw);
                        Navigator.of(ctx).pop(parsed);''';
  if (content.contains(oldParsed)) {
    content = content.replaceFirst(oldParsed, newParsed);
    changed++;
  } else {
    stderr.writeln('anchor 1 not found');
  }

  // 2) 0 也要回显成 0，而不是把输入框清空
  const String oldInit = 'text: initial <= 0';
  const String newInit = 'text: initial < 0';
  if (content.contains(oldInit)) {
    content = content.replaceFirst(oldInit, newInit);
    changed++;
  } else {
    stderr.writeln('anchor 2 not found');
  }

  // 3) 时间模式：起止时间相同 = 0 分钟，不再补成 24 小时
  const String oldDiff = 'if (finish <= begin) finish += 24 * 60;';
  const String newDiff = 'if (finish < begin) finish += 24 * 60;';
  if (content.contains(oldDiff)) {
    content = content.replaceFirst(oldDiff, newDiff);
    changed++;
  } else {
    stderr.writeln('anchor 3 not found');
  }

  file.writeAsStringSync(content);
  stdout.writeln('patched $changed/3');
}