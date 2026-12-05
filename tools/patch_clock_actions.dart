import 'dart:io';

void main() {
  final File f = File('lib/features/worklog/entry_editor_sheet.dart');
  String s = f.readAsStringSync();

  if (!s.contains("import '../allowance/allowance_editor_sheet.dart';")) {
    s = s.replaceFirst(
      "import '../../theme/app_theme.dart';",
      "import '../../theme/app_theme.dart';\nimport '../allowance/allowance_editor_sheet.dart';",
    );
  }

  // 删除 _changeMode
  final int cStart = s.indexOf('  void _changeMode(ClockMode mode) {');
  final int cEnd = s.indexOf('  int _timeDiffMinutes() {');
  if (cStart < 0 || cEnd < 0) {
    stderr.writeln('changeMode not found');
    exit(1);
  }
  s = s.replaceRange(cStart, cEnd, '');

  // 用三个快捷动作替换计薪模式 Tab
  final int tStart = s.indexOf('  Widget _modeTabs() {');
  final int tEnd = s.indexOf('  Widget _formRow({');
  if (tStart < 0 || tEnd < 0) {
    stderr.writeln('modeTabs not found');
    exit(1);
  }
  const String actions = r'''  /// 打卡方式只剩「工时」；这里换成三个并列的快捷动作：补贴 / 扣款 / 休息。
  Widget _quickActions() {
    final Color primary = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 2),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _quickAction(
              label: '补贴',
              icon: Icons.add_circle_outline,
              color: primary,
              onTap: () => _openAdjustment(AdjustmentType.allowance),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _quickAction(
              label: '扣款',
              icon: Icons.remove_circle_outline,
              color: AppTheme.danger,
              onTap: () => _openAdjustment(AdjustmentType.deduction),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _quickAction(
              label: '休息',
              icon: Icons.bedtime_outlined,
              color: AppTheme.subtitleColor,
              onTap: _clockRest,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openAdjustment(AdjustmentType type) async {
    await showAllowanceEditor(
      context,
      ref,
      initialType: type,
      initialMonth: monthStart(DateTime.now()),
    );
  }

  Future<void> _clockRest() async {
    final List<Salary> salaries =
        ref.read(salaryListProvider).valueOrNull ?? const <Salary>[];
    if (salaries.isEmpty) {
      _toast('请先添加一条薪水，再打卡休息');
      return;
    }
    final Salary salary = salaries.firstWhere(
      (Salary s) => s.isDefault,
      orElse: () => salaries.first,
    );
    try {
      await ref
          .read(appDatabaseProvider)
          .insertRestEntry(
            salaryId: salary.id,
            date: _date,
            projectId: ref.read(currentProjectIdProvider),
          );
      if (!mounted) return;
      _toast('已打卡 ${dateLabel(_date)} 休息');
      Navigator.of(context).pop();
    } catch (error) {
      if (mounted) _toast('打卡失败：$error');
    }
  }

  Widget _quickAction({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppTheme.fieldFill,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          height: 44,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(icon, size: 17, color: color),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

''';
  s = s.replaceRange(tStart, tEnd, actions);

  s = s.replaceFirst('          _modeTabs(),', '          _quickActions(),');

  f.writeAsStringSync(s);
  stdout.writeln('clock actions installed');
}
