import 'dart:io';
void main() {
  final f = File('lib/features/worklog/entry_editor_sheet.dart');
  var s = f.readAsStringSync();
  final int start = s.indexOf("        _switchRow(\n          label: '是否加班',");
  final int end = s.indexOf("        _formRow(\n          label: '备注',", start);
  if (start < 0 || end < 0) {
    stderr.writeln('overtime block not found');
    exit(1);
  }
  const String replacement =
      "        _switchRow(\n"
      "          label: '是否加班',\n"
      "          value: _hasOvertime,\n"
      "          // 编辑单条记录时不允许再勾「加班」：否则一条记录变两条，语义不清。\n"
      "          onChanged: _isEditing\n"
      "              ? null\n"
      "              : (bool value) {\n"
      "                  setState(() {\n"
      "                    _hasOvertime = value;\n"
      "                    if (!value) {\n"
      "                      // 关闭加班：连带关掉「仅加班」，并清空暂存的加班数据，\n"
      "                      // 防止隐藏的旧值被错误提交。\n"
      "                      _onlyOvertime = false;\n"
      "                      _overtimeMinutes = 0;\n"
      "                      _overtimeSalary = null;\n"
      "                    }\n"
      "                  });\n"
      "                },\n"
      "        ),\n"
      "        if (!_isEditing)\n"
      "          _switchRow(\n"
      "            label: '仅加班',\n"
      "            value: _onlyOvertime,\n"
      "            onChanged: (bool value) {\n"
      "              setState(() {\n"
      "                _onlyOvertime = value;\n"
      "                // 开「仅加班」必须同时开「是否加班」，只保留加班两行。\n"
      "                if (value) _hasOvertime = true;\n"
      "              });\n"
      "            },\n"
      "          ),\n"
      "        // 加班行：只要「是否加班」或「仅加班」任一开启就展示（不再只看 hasOvertime）。\n"
      "        AnimatedSize(\n"
      "          duration: const Duration(milliseconds: 220),\n"
      "          curve: Curves.easeOutCubic,\n"
      "          alignment: Alignment.topCenter,\n"
      "          child: (_hasOvertime || _onlyOvertime)\n"
      "              ? Column(\n"
      "                  crossAxisAlignment: CrossAxisAlignment.stretch,\n"
      "                  children: <Widget>[\n"
      "                    _formRow(\n"
      "                      label: _mode.overtimeDurationLabel,\n"
      "                      value: _durationText(_overtimeMinutes),\n"
      "                      onTap: () => _pickDuration(overtime: true),\n"
      "                    ),\n"
      "                    _formRow(\n"
      "                      label: '加班薪水',\n"
      "                      value: _overtimeSalary?.name ?? '请选择',\n"
      "                      onTap: () => _pickSalary(overtime: true),\n"
      "                    ),\n"
      "                  ],\n"
      "                )\n"
      "              : const SizedBox(width: double.infinity),\n"
      "        ),\n";
  s = s.replaceRange(start, end, replacement);
  f.writeAsStringSync(s);
  stdout.writeln('overtime block rewritten');
}
