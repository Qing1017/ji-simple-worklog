import 'dart:io';

String read(String p) => File(p).readAsStringSync();

void write(String p, String s) => File(p).writeAsStringSync(s);

void main() {
  // ---------- 1) 编辑器：去掉日期行、去掉查重拦截（同月同类同额可重复） ----------
  final String editorPath = 'lib/features/allowance/allowance_editor_sheet.dart';
  String e = read(editorPath);

  e = e.replaceFirst(
    '    _date = utcDay(item?.date ?? widget.initialDate ?? DateTime.now());',
    '    // 补扣不绑定日期：新记录统一记今天，仅作内部排序/聚合用。\n'
    '    _date = utcDay(item?.date ?? DateTime.now());',
  );

  final int dateStart = e.indexOf("            const Text(\n              '日期',");
  final int dateEnd = e.indexOf('            const SizedBox(height: 20),', dateStart);
  if (dateStart < 0 || dateEnd < 0) {
    stderr.writeln('date block not found');
    exit(1);
  }
  int dateStart2 = e.lastIndexOf(
    '            const SizedBox(height: 12),\n',
    dateStart,
  );
  if (dateStart2 < 0) dateStart2 = dateStart;
  e = e.replaceRange(dateStart2, dateEnd, '');

  final int dupStart = e.indexOf('      // 先查后插：');
  final int dupEnd = e.indexOf('      if (widget.adjustment == null) {', dupStart);
  if (dupStart < 0 || dupEnd < 0) {
    stderr.writeln('duplicate block not found');
    exit(1);
  }
  e = e.replaceRange(dupStart, dupEnd, '');
  write(editorPath, e);

  // ---------- 2) 补扣金额改为全局累计 ----------
  final String providersPath = 'lib/providers/worklog_providers.dart';
  String p = read(providersPath);
  p = p.replaceFirst(
    "      final DateTime month = ref.watch(selectedMonthProvider);\n"
    "      // 注意：这里不过滤 is_hidden。\n"
    "      // 「隐藏」只是补扣管理页的视图状态，钱仍然要算进当天与当月总额。\n"
    "      return ref\n"
    "          .watch(appDatabaseProvider)\n"
    "          .watchAdjustmentsBetween(month, nextMonthStart(month));",
    "      // 补扣不绑定日期：全部记录都算进汇总（全局累计），不再按月过滤。\n"
    "      // 「隐藏」只是补扣管理页的视图状态，钱仍然照算。\n"
    "      return ref.watch(appDatabaseProvider).watchAllAdjustments();",
  );
  p = p.replaceFirst(
    "      final DateTime start = monthStart(month);\n"
    "      return ref\n"
    "          .watch(appDatabaseProvider)\n"
    "          .watchAdjustmentsBetween(start, nextMonthStart(start));",
    "      // 补扣全局累计：不随批量页月份变化。\n"
    "      return ref.watch(appDatabaseProvider).watchAllAdjustments();",
  );
  p = p.replaceFirst(
    "      final DateTime start = utcDay(day);\n"
    "      return ref\n"
    "          .watch(appDatabaseProvider)\n"
    "          .watchAdjustmentsBetween(start, start.add(const Duration(days: 1)));",
    "      // 补扣不绑定日期，日历/当日详情不再按天展示补扣。\n"
    "      return Stream<List<AllowanceDeduction>>.value(\n"
    "        const <AllowanceDeduction>[],\n"
    "      );",
  );
  write(providersPath, p);

  // ---------- 3) 统计：补扣也走全局 ----------
  final String statsPath = 'lib/providers/stats_providers.dart';
  String s = read(statsPath);
  s = s.replaceFirst(
    "      final StatsRange range = ref.watch(statsRangeProvider);\n"
    "      // 与首页一致：隐藏只是管理页的视图状态，统计金额必须包含隐藏项。\n"
    "      return ref\n"
    "          .watch(appDatabaseProvider)\n"
    "          .watchAdjustmentsBetween(range.start, range.end);",
    "      // 补扣不绑定日期：全局累计，任何统计区间都包含全部补扣。\n"
    "      return ref.watch(appDatabaseProvider).watchAllAdjustments();",
  );
  write(statsPath, s);

  // ---------- 4) 首页日历：不再把补扣并入某一天 ----------
  final String worklogPath = 'lib/features/worklog/work_log_page.dart';
  String w = read(worklogPath);
  final int loopStart = w.indexOf('    // 补扣按「天」归组');
  final int loopEnd = w.indexOf('    final Map<int, DayLog> logs', loopStart);
  if (loopStart < 0 || loopEnd < 0) {
    stderr.writeln('calendar adjustment loop not found');
    exit(1);
  }
  w = w.replaceRange(
    loopStart,
    loopEnd,
    "    // 补扣不绑定日期：日历只显示工时金额，补扣走全局汇总。\n"
    "    final Map<int, DateTime> dayDates = <int, DateTime>{};\n"
    "    for (final TimeEntry entry in entries) {\n"
    "      dayDates.putIfAbsent(dayKeyOf(entry.date), () => utcDay(entry.date));\n"
    "    }\n",
  );
  w = w.replaceFirst(
    '          adjustments:\n'
    '              adjustmentsByDay[pair.key] ?? const <AllowanceDeduction>[],',
    '          adjustments: const <AllowanceDeduction>[],',
  );
  write(worklogPath, w);

  stdout.writeln('patched editor/providers/stats/worklog');
}
