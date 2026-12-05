import 'dart:io';

String read(String p) => File(p).readAsStringSync();
void write(String p, String s) => File(p).writeAsStringSync(s);

void main() {
  final String path = 'lib/features/allowance/allowance_page.dart';
  String s = read(path);

  s = s.replaceFirst(
    "import '../../core/enums.dart';",
    "import '../../core/date_x.dart';\nimport '../../core/enums.dart';",
  );
  s = s.replaceFirst(
    "import 'allowance_editor_sheet.dart';",
    "import '../worklog/widgets/month_picker_sheet.dart';\nimport 'allowance_editor_sheet.dart';",
  );

  s = s.replaceFirst(
    "    final bool showHidden = ref.watch(allowanceShowHiddenProvider);\n"
    "    final Color primary = Theme.of(context).colorScheme.primary;",
    "    final bool showHidden = ref.watch(allowanceShowHiddenProvider);\n"
    "    final DateTime allowanceMonth = ref.watch(allowanceMonthProvider);\n"
    "    final Color primary = Theme.of(context).colorScheme.primary;",
  );

  s = s.replaceFirst(
    "      body: CustomScrollView(\n        slivers: <Widget>[\n",
    "      body: CustomScrollView(\n        slivers: <Widget>[\n"
    "          SliverPadding(\n"
    "            padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),\n"
    "            sliver: SliverToBoxAdapter(\n"
    "              child: _AllowanceMonthBar(\n"
    "                month: allowanceMonth,\n"
    "                onPrev: () => _shiftMonth(ref, allowanceMonth, -1),\n"
    "                onNext: () => _shiftMonth(ref, allowanceMonth, 1),\n"
    "                onPick: () async {\n"
    "                  final DateTime? picked = await showMonthPickerSheet(\n"
    "                    context,\n"
    "                    initialMonth: allowanceMonth,\n"
    "                  );\n"
    "                  if (picked != null) {\n"
    "                    ref.read(allowanceMonthProvider.notifier).state =\n"
    "                        monthStart(picked);\n"
    "                  }\n"
    "                },\n"
    "              ),\n"
    "            ),\n"
    "          ),\n",
  );

  s = s.replaceFirst(
    "                onTap: () => showAllowanceEditor(context, ref),",
    "                onTap: () => showAllowanceEditor(\n"
    "                  context,\n"
    "                  ref,\n"
    "                  initialMonth: allowanceMonth,\n"
    "                ),",
  );

  // 快捷打卡：落在“补扣页当前浏览的月份”，而不是今天
  s = s.replaceFirst(
    "      await db.insertAdjustment(\n"
    "        name: group.name,\n"
    "        type: group.type,\n"
    "        amount: group.amount,\n"
    "        date: DateTime.utc(\n"
    "          DateTime.now().year,\n"
    "          DateTime.now().month,\n"
    "          DateTime.now().day,\n"
    "        ),\n"
    "      );",
    "      final DateTime month = ref.read(allowanceMonthProvider);\n"
    "      await db.insertAdjustment(\n"
    "        name: group.name,\n"
    "        type: group.type,\n"
    "        amount: group.amount,\n"
    "        date: utcDay(monthStart(month)),\n"
    "      );",
  );

  s +=
      "\n\nvoid _shiftMonth(WidgetRef ref, DateTime month, int delta) {\n"
      "  ref.read(allowanceMonthProvider.notifier).state =\n"
      "      DateTime.utc(month.year, month.month + delta, 1);\n"
      "}\n"
      "\n"
      "class _AllowanceMonthBar extends StatelessWidget {\n"
      "  const _AllowanceMonthBar({\n"
      "    required this.month,\n"
      "    required this.onPrev,\n"
      "    required this.onNext,\n"
      "    required this.onPick,\n"
      "  });\n"
      "\n"
      "  final DateTime month;\n"
      "  final VoidCallback onPrev;\n"
      "  final VoidCallback onNext;\n"
      "  final VoidCallback onPick;\n"
      "\n"
      "  @override\n"
      "  Widget build(BuildContext context) {\n"
      "    final Color primary = Theme.of(context).colorScheme.primary;\n"
      "    return Row(\n"
      "      children: <Widget>[\n"
      "        IconButton(\n"
      "          tooltip: '上个月',\n"
      "          visualDensity: VisualDensity.compact,\n"
      "          onPressed: onPrev,\n"
      "          icon: const Icon(Icons.chevron_left,\n"
      "              size: 22, color: AppTheme.subtitleColor),\n"
      "        ),\n"
      "        Expanded(\n"
      "          child: GestureDetector(\n"
      "            behavior: HitTestBehavior.opaque,\n"
      "            onTap: onPick,\n"
      "            child: Center(\n"
      "              child: Text(\n"
      "                monthLabel(month),\n"
      "                style: TextStyle(\n"
      "                  fontSize: 16,\n"
      "                  fontWeight: FontWeight.w600,\n"
      "                  color: primary,\n"
      "                ),\n"
      "              ),\n"
      "            ),\n"
      "          ),\n"
      "        ),\n"
      "        IconButton(\n"
      "          tooltip: '下个月',\n"
      "          visualDensity: VisualDensity.compact,\n"
      "          onPressed: onNext,\n"
      "          icon: const Icon(Icons.chevron_right,\n"
      "              size: 22, color: AppTheme.subtitleColor),\n"
      "        ),\n"
      "      ],\n"
      "    );\n"
      "  }\n"
      "}\n";

  write(path, s);
  stdout.writeln('allowance page month bar added');
}
