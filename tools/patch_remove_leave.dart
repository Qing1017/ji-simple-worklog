import 'dart:io';

void main() {
  final File f = File('lib/features/worklog/batch_clock_page.dart');
  var s = f.readAsStringSync();
  s = s.replaceFirst(
    '/// 编辑模式：多选日期 + 快速选择 + 底部操作区（补贴/扣款/请假/休息 + 主按钮）。',
    '/// 编辑模式：多选日期 + 快速选择 + 底部操作区（补贴/扣款/休息 + 主按钮）。',
  );
  s = s.replaceFirst('    required this.onLeave,\n', '');
  s = s.replaceFirst('  final VoidCallback? onLeave;\n', '');
  s = s.replaceFirst(
    "                const SizedBox(width: 8),\n"
    "                Expanded(\n"
    "                  child: _SmallAction(\n"
    "                    label: '请假',\n"
    "                    icon: Icons.event_busy_outlined,\n"
    "                    onTap: onLeave,\n"
    "                  ),\n"
    "                ),\n",
    '',
  );
  s = s.replaceFirst(
    "              onLeave: _saving ? null : () => _batchRest('请假'),\n",
    '',
  );
  f.writeAsStringSync(s);
  stdout.writeln('leave option removed');
}
