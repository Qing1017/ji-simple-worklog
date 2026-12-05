import 'dart:io';
String read(String p) => File(p).readAsStringSync();
void write(String p, String s) => File(p).writeAsStringSync(s);

void main() {
  // 1) 当日补扣查询恢复：按天区间，含隐藏项
  final String pp = 'lib/providers/worklog_providers.dart';
  String p = read(pp);
  p = p.replaceFirst(
    "      // 补扣不绑定日期，日历/当日详情不再按天展示补扣。\n"
    "      return Stream<List<AllowanceDeduction>>.value(\n"
    "        const <AllowanceDeduction>[],\n"
    "      );",
    "      final DateTime start = utcDay(day);\n"
    "      // 含隐藏项：当日详情只做弱化展示，不参与过滤。\n"
    "      return ref\n"
    "          .watch(appDatabaseProvider)\n"
    "          .watchAdjustmentsBetween(start, start.add(const Duration(days: 1)));",
  );
  write(pp, p);

  // 2) 编辑器：当月新增落到“今天”，跨月新增落到目标月 1 号
  final String ep = 'lib/features/allowance/allowance_editor_sheet.dart';
  String e = read(ep);
  e = e.replaceFirst(
    "    // 补扣只按「月」归属：编辑保留原月份；新增落到目标月份 1 号。\n"
    "    final DateTime fallbackMonth =\n"
    "        widget.initialMonth ?? ref.read(allowanceMonthProvider);\n"
    "    _date = utcDay(item?.date ?? monthStart(fallbackMonth));",
    "    // 补扣按「月」归属：编辑保留原日期；新增若目标月是本月就记今天\n"
    "    // （这样“当日打卡详情”能按天查到），否则记目标月 1 号。\n"
    "    final DateTime fallbackMonth =\n"
    "        monthStart(widget.initialMonth ?? ref.read(allowanceMonthProvider));\n"
    "    final DateTime now = DateTime.now();\n"
    "    final bool inCurrentMonth =\n"
    "        fallbackMonth.year == now.year && fallbackMonth.month == now.month;\n"
    "    _date = utcDay(\n"
    "      item?.date ?? (inCurrentMonth ? now : fallbackMonth),\n"
    "    );",
  );
  write(ep, e);

  // 3) 补扣页快捷 +：同样规则
  final String ap = 'lib/features/allowance/allowance_page.dart';
  String a = read(ap);
  a = a.replaceFirst(
    "      final DateTime month = ref.read(allowanceMonthProvider);\n"
    "      await db.insertAdjustment(\n"
    "        name: group.name,\n"
    "        type: group.type,\n"
    "        amount: group.amount,\n"
    "        date: utcDay(monthStart(month)),\n"
    "      );",
    "      final DateTime month = monthStart(ref.read(allowanceMonthProvider));\n"
    "      final DateTime now = DateTime.now();\n"
    "      final bool inCurrentMonth =\n"
    "          month.year == now.year && month.month == now.month;\n"
    "      await db.insertAdjustment(\n"
    "        name: group.name,\n"
    "        type: group.type,\n"
    "        amount: group.amount,\n"
    "        date: utcDay(inCurrentMonth ? now : month),\n"
    "      );",
  );
  write(ap, a);
  stdout.writeln('day adjustments restored');
}
