import 'dart:io';

void main() {
  final file = File('lib/features/shell/glass_bottom_nav.dart');
  final src = file.readAsStringSync();
  final snippet = File('tools/orb_snippet.txt').readAsStringSync();

  final start = src.indexOf('/// 完全透明的正圆玻璃球');
  final end = src.indexOf('/// 单个 Tab');
  if (start < 0 || end < 0 || end <= start) {
    stderr.writeln('anchors not found: start=$start end=$end');
    exit(1);
  }
  final out = src.substring(0, start) + snippet + src.substring(end);
  file.writeAsStringSync(out);
  stdout.writeln('ok: removed ${end - start} chars');
}
