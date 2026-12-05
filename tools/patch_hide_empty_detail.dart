import 'dart:io';

void main() {
  final File file = File('lib/features/worklog/work_log_page.dart');
  String text = file.readAsStringSync();

  const String from = "    final DateTime? date = day;\n"
      "    final List<DayItem> items = date == null\n"
      "        ? const <DayItem>[]\n"
      "        : ref.watch(dayDetailProvider(date));\n";
  const String to = "    final DateTime? date = day;\n"
      "    // 没有选中的日期，或当天没有任何记录时，整块隐藏。\n"
      "    if (date == null) return const SizedBox.shrink();\n"
      "    final List<DayItem> items = ref.watch(dayDetailProvider(date));\n"
      "    if (items.isEmpty) return const SizedBox.shrink();\n";
  if (!text.contains(from)) throw StateError('build header not found');
  text = text.replaceFirst(from, to);

  const String branchFrom = "        if (date == null)\n"
      "          const _DayEmptyHint(text: '在上方日历中选择一天，查看当天打卡记录')\n"
      "        else if (items.isEmpty)\n"
      "          const _DayEmptyHint(text: '今日暂无打卡记录')\n"
      "        else\n"
      "          for (final DayItem item in items)\n";
  const String branchTo = "        for (final DayItem item in items)\n";
  if (!text.contains(branchFrom)) throw StateError('empty branch not found');
  text = text.replaceFirst(branchFrom, branchTo);

  // 删除已不再使用的空态组件。
  final RegExp hintClass = RegExp(
    r"\nclass _DayEmptyHint extends StatelessWidget \{[\s\S]*?\n\}\n",
  );
  if (hintClass.hasMatch(text)) {
    text = text.replaceFirst(hintClass, '\n');
  }

  file.writeAsStringSync(text);
  stdout.writeln('patched work_log_page.dart');
}