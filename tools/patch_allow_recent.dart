import 'dart:io';

void main() {
  final File file = File('lib/features/allowance/allowance_editor_sheet.dart');
  String content = file.readAsStringSync().replaceAll('\r\n', '\n');

  // 1) 在名称输入框前插入「常用项目」快选
  const String anchor = '''            const SizedBox(height: 12),
            TextField(
              controller: _name,''';
  const String inserted = '''            const SizedBox(height: 14),
            if (_recent.isNotEmpty) ...<Widget>[
              const Text(
                '常用项目（点击直接填入）',
                style: TextStyle(fontSize: 13, color: AppTheme.subtitleColor),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final _RecentAllowance item in _recent)
                    ActionChip(
                      avatar: Icon(
                        item.type.isAllowance
                            ? Icons.add_circle_outline
                            : Icons.remove_circle_outline,
                        size: 16,
                        color: item.type.isAllowance
                            ? Theme.of(context).colorScheme.primary
                            : AppTheme.danger,
                      ),
                      label: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 130),
                        child: Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                      onPressed: () => setState(() {
                        _name.text = item.name;
                        _name.selection =
                            TextSelection.collapsed(offset: _name.text.length);
                        _type = item.type;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 14),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _name,''';

  if (!content.contains(anchor)) {
    stderr.writeln('anchor 1 missing');
    exit(1);
  }
  content = content.replaceFirst(anchor, inserted);

  // 2) State 里加去重取最近条目的 getter（放在 _fieldDecoration 前）
  const String getterAnchor = '''  /// 白底 + 极淡灰边，聚焦时描边变主色。''';
  const String getter = '''  /// 最近用过的补扣项目：按名称+类型去重，最多 8 个，最新在前。
  List<_RecentAllowance> get _recent {
    final List<AllowanceDeduction> all =
        ref.watch(allAdjustmentsProvider).valueOrNull ??
            const <AllowanceDeduction>[];
    final Set<String> seen = <String>{};
    final List<_RecentAllowance> items = <_RecentAllowance>[];
    for (final AllowanceDeduction item in all) {
      final String name = item.name;
      final String key = '\${item.type.name}|\${name.trim()}';
      if (name.trim().isEmpty || !seen.add(key)) continue;
      items.add(_RecentAllowance(name: name, type: item.type));
      if (items.length >= 8) break;
    }
    return items;
  }

  /// 白底 + 极淡灰边，聚焦时描边变主色。''';
  if (!content.contains(getterAnchor)) {
    stderr.writeln('anchor 2 missing');
    exit(1);
  }
  content = content.replaceFirst(getterAnchor, getter);

  // 3) 文件末尾补数据类
  content = '${content.trimRight()}\n\nclass _RecentAllowance {\n'
      '  const _RecentAllowance({required this.name, required this.type});\n\n'
      '  final String name;\n'
      '  final AdjustmentType type;\n'
      '}\n';

  file.writeAsStringSync(content);
  stdout.writeln('patched allowance recent items');
}