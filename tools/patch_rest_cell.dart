import 'dart:io';

void main() {
  final File d = File('lib/domain/day_log.dart');
  var s = d.readAsStringSync();
  const String anchor = '  bool get isEmpty => entries.isEmpty && adjustmentAmount == 0;\n';
  if (!s.contains(anchor)) {
    stderr.writeln('daylog anchor missing');
    exit(1);
  }
  s = s.replaceFirst(anchor, anchor + r'''
  /// 当天是否只有「休息」记录（休息不显示时长/金额，只在日历上标注）。
  bool get isRest =>
      entries.isNotEmpty &&
      adjustmentAmount == 0 &&
      entries.every((TimeEntry e) => e.note?.trim() == '休息');
''');
  d.writeAsStringSync(s);

  final File c = File('lib/features/worklog/widgets/work_calendar.dart');
  var t = c.readAsStringSync();

  // 检查模式：休息日也显示「休息」而不是 ¥0
  const String ro = "                  child: hasData\n                      ? FittedBox(\n                          fit: BoxFit.scaleDown,\n                          child: Text(\n                            '¥\${dayLog.amountLabel}',";
  if (t.contains(ro)) {
    t = t.replaceFirst(ro, "                  child: dayLog.isRest\n                      ? Text(\n                          '休息',\n                          style: TextStyle(\n                            fontSize: 13,\n                            fontWeight: FontWeight.w700,\n                            color: primary,\n                          ),\n                        )\n                      : hasData\n                      ? FittedBox(\n                          fit: BoxFit.scaleDown,\n                          child: Text(\n                            '¥\${dayLog.amountLabel}',");
  }

  // 普通模式：休息日整格显示「休息」
  const String normal = "            else if (hasData) ...<Widget>[\n              _Block(text: dayLog.timeLabel, color: AppTheme.blockTime),\n              const SizedBox(height: 1),\n              _Block(text: dayLog.amountLabel, color: primary),\n            ],";
  if (!t.contains(normal)) {
    stderr.writeln('calendar normal block missing');
    exit(1);
  }
  const String rest = r'''            else if (dayLog.isRest)
              Container(
                height: 39,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '休息',
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 10,
                    height: 1.1,
                    fontWeight: FontWeight.w700,
                    color: primary,
                  ),
                ),
              )
            else if (hasData) ...<Widget>[
              _Block(text: dayLog.timeLabel, color: AppTheme.blockTime),
              const SizedBox(height: 1),
              _Block(text: dayLog.amountLabel, color: primary),
            ],''';
  t = t.replaceFirst(normal, rest);
  c.writeAsStringSync(t);
  stdout.writeln('rest cell installed');
}
