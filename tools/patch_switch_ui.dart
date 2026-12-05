import 'dart:io';

void main() {
  final f = File('lib/features/worklog/entry_editor_sheet.dart');
  var s = f.readAsStringSync();

  // 1) 开关行显式配色，避免浅色主题下“看不见”。
  final int swStart = s.indexOf('  Widget _switchRow({');
  final int swEnd = s.indexOf('  Widget _form()', swStart);
  if (swStart < 0 || swEnd < 0) {
    stderr.writeln('switchRow not found');
    exit(1);
  }
  const String sw = '''  Widget _switchRow({
    required String label,
    required bool value,
    required ValueChanged<bool>? onChanged,
  }) {
    final bool enabled = onChanged != null;
    return SizedBox(
      height: 54,
      child: Row(
        children: <Widget>[
          Text(
            label,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: enabled ? AppTheme.titleColor : AppTheme.subtitleColor,
            ),
          ),
          const Spacer(),
          Switch(
            value: value,
            onChanged: onChanged,
            activeTrackColor: Theme.of(context).colorScheme.primary,
            activeThumbColor: Colors.white,
            inactiveThumbColor: Colors.white,
            inactiveTrackColor: AppTheme.fieldFill,
            trackOutlineColor: WidgetStateProperty.resolveWith<Color?>(
              (Set<WidgetState> states) => states.contains(WidgetState.selected)
                  ? Colors.transparent
                  : AppTheme.dividerColor,
            ),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ],
      ),
    );
  }

''';
  s = s.replaceRange(swStart, swEnd, sw);

  // 2) 去掉 AnimatedSize，直接条件渲染，排除动画导致的空白。
  final int anStart = s.indexOf('        // 加班行：只要「是否加班」或「仅加班」任一开启就展示（不再只看 hasOvertime）。');
  final int anEnd = s.indexOf('        _formRow(\n          label: \'备注\',', anStart);
  if (anStart < 0 || anEnd < 0) {
    stderr.writeln('animated block not found');
    exit(1);
  }
  const String rows = '''        // 加班行：只要「是否加班」或「仅加班」任一开启就展示。
        if (_hasOvertime || _onlyOvertime) ...<Widget>[
          const Divider(height: 1, color: AppTheme.dividerColor),
          _formRow(
            label: _mode.overtimeDurationLabel,
            value: _durationText(_overtimeMinutes),
            onTap: () => _pickDuration(overtime: true),
          ),
          _formRow(
            label: '加班薪水',
            value: _overtimeSalary?.name ?? '请选择',
            onTap: () => _pickSalary(overtime: true),
          ),
        ],
''';
  s = s.replaceRange(anStart, anEnd, rows);
  f.writeAsStringSync(s);
  stdout.writeln('switch styled + rows unconditional');
}
