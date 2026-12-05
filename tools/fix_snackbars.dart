import 'dart:io';

String importFor(String path) {
  final String rel = path.replaceAll('\\', '/');
  final int idx = rel.indexOf('/lib/');
  final String inner = rel.substring(idx + 5); // 去掉 /lib/
  final int depth = '/'.allMatches(inner).length; // 目录层级数
  return '${'../' * depth}widgets/app_snack_bar.dart';
}

void main() {
  final RegExp bodyVar = RegExp(
    r"ScaffoldMessenger\.of\(\s*context,?\s*\)\s*(?:\.\.hideCurrentSnackBar\(\)\s*)?(?:\.\.|\.)showSnackBar\(\s*(?:const\s+)?SnackBar\(\s*content:\s*Text\(\s*([A-Za-z_][A-Za-z0-9_]*)\s*\)\s*,?\s*\)\s*,?\s*\)\s*;",
    multiLine: true,
  );
  final RegExp literal = RegExp(
    r"ScaffoldMessenger\.of\(\s*context,?\s*\)\s*(?:\.\.hideCurrentSnackBar\(\)\s*)?(?:\.\.|\.)showSnackBar\(\s*(?:const\s+)?SnackBar\(\s*content:\s*Text\(\s*'([^'$]*)'\s*\)\s*,?\s*\)\s*,?\s*\)\s*;",
    multiLine: true,
  );
  final RegExp lastImport = RegExp(r"^import .*;$", multiLine: true);

  int changedFiles = 0;
  for (final FileSystemEntity entity in Directory('lib').listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    String text = entity.readAsStringSync();
    final String original = text;

    text = text.replaceAllMapped(bodyVar, (Match m) => 'showAppSnackBar(context, ${m[1]});');
    text = text.replaceAllMapped(
      literal,
      (Match m) => "showAppSnackBar(context, '${m[1]}');",
    );

    if (text == original) continue;

    if (!text.contains('widgets/app_snack_bar.dart')) {
      final Iterable<RegExpMatch> matches = lastImport.allMatches(text);
      if (matches.isNotEmpty) {
        final RegExpMatch last = matches.last;
        final String imp = "import '${importFor(entity.path)}';";
        text = text.replaceRange(last.end, last.end, '\n$imp');
      }
    }
    entity.writeAsStringSync(text);
    changedFiles++;
    stdout.writeln('patched ${entity.path}');
  }
  stdout.writeln('done: $changedFiles files');

  // 仍然残留的原生调用，列出来人工处理
  for (final FileSystemEntity entity in Directory('lib').listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    final List<String> lines = entity.readAsLinesSync();
    for (int i = 0; i < lines.length; i++) {
      if (lines[i].contains('showSnackBar')) {
        stdout.writeln('LEFT ${entity.path}:${i + 1}: ${lines[i].trim()}');
      }
    }
  }
}