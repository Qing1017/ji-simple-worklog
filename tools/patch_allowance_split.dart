import 'dart:io';

void main() {
  final File f = File('lib/features/allowance/allowance_page.dart');
  String s = f.readAsStringSync();

  // 1) 在 Scaffold 前构造按类型分组的行
  const String anchor = '    final List<_AllowanceGroup> groups = _groupAdjustments(items);';
  if (!s.contains(anchor)) {
    stderr.writeln('groups anchor missing');
    exit(1);
  }
  const String rowsCode = r'''    final List<_AllowanceGroup> groups = _groupAdjustments(items);

    // 补贴 / 扣款二次分化：各成一段，段头显示笔数与合计。
    final List<Widget> rows = <Widget>[];
    void addSection(
      String label,
      List<_AllowanceGroup> list,
      Color color,
    ) {
      if (list.isEmpty) return;
      final double total = list.fold<double>(
        0,
        (double sum, _AllowanceGroup g) => sum + g.amount * g.items.length,
      );
      rows.add(
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 8),
          child: Row(
            children: <Widget>[
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.titleColor,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '${list.length} 项',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.subtitleColor,
                ),
              ),
              const Spacer(),
              Text(
                '${label == '补贴' ? '+' : '-'}${formatYuan(total)}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      );
      for (final _AllowanceGroup group in list) {
        rows.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _AdjustmentGroupCard(group: group),
          ),
        );
      }
    }

    addSection(
      '补贴',
      groups.where((g) => g.type == AdjustmentType.allowance).toList(),
      primary,
    );
    addSection(
      '扣款',
      groups.where((g) => g.type == AdjustmentType.deduction).toList(),
      AppTheme.danger,
    );
''';
  s = s.replaceFirst(anchor + '\n', rowsCode);

  // 2) SliverList.builder -> 固定 rows
  final int lStart = s.indexOf('              sliver: SliverList.builder(');
  final int lEnd = s.indexOf('            ),\n          SliverPadding(', lStart);
  if (lStart < 0 || lEnd < 0) {
    stderr.writeln('sliverlist block missing');
    exit(1);
  }
  const String sliver = '''              sliver: SliverList(
                delegate: SliverChildListDelegate(rows),
              ),
''';
  s = s.replaceRange(lStart, lEnd + '            ),\n'.length, sliver);

  // 3) 单个「添加」改成「添加补贴 / 添加扣款」
  final int aStart = s.indexOf('            sliver: SliverToBoxAdapter(\n              child: GlassCard(\n                onTap: () => showAllowanceEditor(');
  final int aEnd = s.indexOf('          ),\n        ],\n      ),\n    );\n  }\n}', aStart);
  if (aStart < 0 || aEnd < 0) {
    stderr.writeln('add button block missing');
    exit(1);
  }
  const String addButtons = r'''            sliver: SliverToBoxAdapter(
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: GlassCard(
                      onTap: () => showAllowanceEditor(
                        context,
                        ref,
                        initialType: AdjustmentType.allowance,
                        initialMonth: allowanceMonth,
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      child: Center(
                        child: Text(
                          '添加补贴',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GlassCard(
                      onTap: () => showAllowanceEditor(
                        context,
                        ref,
                        initialType: AdjustmentType.deduction,
                        initialMonth: allowanceMonth,
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      child: const Center(
                        child: Text(
                          '添加扣款',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.danger,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
''';
  s = s.replaceRange(aStart, aEnd, addButtons);

  f.writeAsStringSync(s);
  stdout.writeln('allowance sections installed');
}
