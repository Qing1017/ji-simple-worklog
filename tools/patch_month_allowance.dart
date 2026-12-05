import 'dart:io';

String read(String p) => File(p).readAsStringSync();
void write(String p, String s) => File(p).writeAsStringSync(s);

void main() {
  // ---------- 1) providers：补扣回到「按月」，新增补扣页月份状态 ----------
  final String pp = 'lib/providers/worklog_providers.dart';
  String p = read(pp);
  p = p.replaceFirst(
    "final StreamProvider<List<AllowanceDeduction>> monthAdjustmentsProvider =\n"
    "    StreamProvider<List<AllowanceDeduction>>((Ref ref) {\n"
    "      // 补扣不绑定日期：全部记录都算进汇总（全局累计），不再按月过滤。\n"
    "      // 「隐藏」只是补扣管理页的视图状态，钱仍然照算。\n"
    "      return ref.watch(appDatabaseProvider).watchAllAdjustments();\n"
    "    });",
    "/// 首页汇总用：当前月份的补扣（隐藏项照算）。\n"
    "final StreamProvider<List<AllowanceDeduction>> monthAdjustmentsProvider =\n"
    "    StreamProvider<List<AllowanceDeduction>>((Ref ref) {\n"
    "      final DateTime month = ref.watch(selectedMonthProvider);\n"
    "      return ref\n"
    "          .watch(appDatabaseProvider)\n"
    "          .watchAdjustmentsBetween(month, nextMonthStart(month));\n"
    "    });\n"
    "\n"
    "/// 补扣管理页当前浏览的月份（独立于首页日历）。\n"
    "final StateProvider<DateTime> allowanceMonthProvider = StateProvider<\n"
    "    DateTime>((Ref ref) => monthStart(DateTime.now()));",
  );
  p = p.replaceFirst(
    "/// 补扣页列表：全局视图，不跟随月份；默认只给未隐藏的，\n"
    "/// 开关打开后连隐藏的一起给。按日期倒序，最新在最上面。\n"
    "final StreamProvider<List<AllowanceDeduction>> allowanceListProvider =\n"
    "    StreamProvider<List<AllowanceDeduction>>((Ref ref) {\n"
    "      final bool includeHidden = ref.watch(allowanceShowHiddenProvider);\n"
    "      final AppDatabase db = ref.watch(appDatabaseProvider);\n"
    "      if (includeHidden) {\n"
    "        return db.watchAllAdjustments();\n"
    "      }\n"
    "      return db.watchVisibleAdjustments();\n"
    "    });",
    "/// 补扣页列表：跟随补扣页自己的月份；默认只给未隐藏的，\n"
    "/// 开关打开后连隐藏的一起给。按日期倒序，最新在最上面。\n"
    "final StreamProvider<List<AllowanceDeduction>> allowanceListProvider =\n"
    "    StreamProvider<List<AllowanceDeduction>>((Ref ref) {\n"
    "      final bool includeHidden = ref.watch(allowanceShowHiddenProvider);\n"
    "      final DateTime month = ref.watch(allowanceMonthProvider);\n"
    "      final DateTime start = monthStart(month);\n"
    "      final AppDatabase db = ref.watch(appDatabaseProvider);\n"
    "      if (includeHidden) {\n"
    "        return db.watchAdjustmentsBetween(start, nextMonthStart(start));\n"
    "      }\n"
    "      return db.watchVisibleAdjustmentsBetween(start, nextMonthStart(start));\n"
    "    });",
  );
  p = p.replaceFirst(
    "      // 补扣全局累计：不随批量页月份变化。\n"
    "      return ref.watch(appDatabaseProvider).watchAllAdjustments();",
    "      return ref\n"
    "          .watch(appDatabaseProvider)\n"
    "          .watchAdjustmentsBetween(start, nextMonthStart(start));",
  );
  write(pp, p);

  // ---------- 2) 统计：补扣也跟着统计区间 ----------
  final String sp = 'lib/providers/stats_providers.dart';
  String s = read(sp);
  s = s.replaceFirst(
    "      // 补扣不绑定日期：全局累计，任何统计区间都包含全部补扣。\n"
    "      return ref.watch(appDatabaseProvider).watchAllAdjustments();",
    "      final StatsRange range = ref.watch(statsRangeProvider);\n"
    "      return ref\n"
    "          .watch(appDatabaseProvider)\n"
    "          .watchAdjustmentsBetween(range.start, range.end);",
  );
  write(sp, s);

  // ---------- 3) 编辑器：只传月份，落库为当月 1 号 ----------
  final String ep = 'lib/features/allowance/allowance_editor_sheet.dart';
  String e = read(ep);
  e = e.replaceFirst(
    '  AdjustmentType? initialType,\n  DateTime? initialDate,\n}) {',
    '  AdjustmentType? initialType,\n  DateTime? initialMonth,\n}) {',
  );
  e = e.replaceFirst(
    '          initialType: initialType,\n          initialDate: initialDate,',
    '          initialType: initialType,\n          initialMonth: initialMonth,',
  );
  e = e.replaceFirst(
    '    this.initialType,\n    this.initialDate,\n  });',
    '    this.initialType,\n    this.initialMonth,\n  });',
  );
  e = e.replaceFirst(
    '  /// 新增时的默认日期（来自工时首页日历当前选中的那一天）。\n'
    '  final DateTime? initialDate;',
    '  /// 新增时归属的月份（补扣页当前浏览月 / 首页日历月），统一落在该月 1 号。\n'
    '  final DateTime? initialMonth;',
  );
  e = e.replaceFirst(
    '    // 日期只保留「年月日」（UTC 零点）：编辑用原日期，新增用日历选中日，兜底今天。\n'
    '    // 这样同一天不会因为时分秒不同而查不出来。\n'
    '    // 补扣不绑定日期：新记录统一记今天，仅作内部排序/聚合用。\n'
    '    _date = utcDay(item?.date ?? DateTime.now());',
    '    // 补扣只按「月」归属：编辑保留原月份；新增落到目标月份 1 号。\n'
    '    final DateTime fallbackMonth =\n'
    '        widget.initialMonth ?? ref.read(allowanceMonthProvider);\n'
    '    _date = utcDay(item?.date ?? monthStart(fallbackMonth));',
  );
  write(ep, e);

  // ---------- 4) 首页 FAB 补扣：传当前日历月份 ----------
  final String wp = 'lib/features/worklog/work_log_page.dart';
  String w = read(wp);
  w = w.replaceFirst(
    '        await showAllowanceEditor(\n'
    '          context,\n'
    '          ref,\n'
    '          initialDate: adjustDate,\n'
    '        );',
    '        await showAllowanceEditor(\n'
    '          context,\n'
    '          ref,\n'
    '          initialMonth: ref.read(selectedMonthProvider),\n'
    '        );',
  );
  write(wp, w);

  stdout.writeln('providers/stats/editor/worklog patched');
}
