import 'dart:io';

void main() {
  final File f = File('lib/features/worklog/work_log_page.dart');
  var s = f.readAsStringSync();
  s = s.replaceFirst(
    "              onCustomStyle: () {\n"
    "                showAppSnackBar(context, '自定义样式功能开发中');\n"
    "              },\n",
    '',
  );
  s = s.replaceFirst('    required this.onCustomStyle,\n', '');
  s = s.replaceFirst('  final VoidCallback onCustomStyle;\n', '');
  s = s.replaceFirst(
    "          // 自定义样式（开发中）\n"
    "          _HeaderAction(\n"
    "            icon: Icons.palette,\n"
    "            tooltip: '自定义样式',\n"
    "            onTap: onCustomStyle,\n"
    "          ),\n",
    '',
  );
  f.writeAsStringSync(s);
  stdout.writeln('palette action removed');
}
