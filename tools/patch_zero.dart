import 'dart:io';

const String _entry = 'lib/features/worklog/entry_editor_sheet.dart';
const String _dayLog = 'lib/domain/day_log.dart';
const String _stats = 'lib/features/stats/stats_models.dart';

void main() {
  // 1) 选择器允许 0：负数仍然忽略
  _replace(
    _entry,
    r'''    if (value == null || value <= 0) return;''',
    r'''    if (value == null || value < 0) return;''',
  );

  // 2) 0 不再显示「请选择」
  _replace(
    _entry,
    r'''  String _durationText(int minutes) {
    if (minutes <= 0) return '请选择';
    return switch (_mode) {''',
    r'''  String _durationText(int minutes) {
    // 0 是合法时长：显示成「0 小时 / 0 天 / 0 件」，不再提示「请选择」
    return switch (_mode) {''',
  );

  // 3) 校验只查薪水，不再拦截 0 时长
  _replaceFunction(
    _entry,
    r'''  String? _validate() {''',
    r'''  Future<void> _save() async {''',
    r'''  String? _validate() {
    if (_mode == ClockMode.timeRange &&
        (_startTime == null || _endTime == null)) {
      return '请选择开始时间和结束时间';
    }
    if (_onlyOvertime) {
      if (_overtimeSalary == null) return '请选择加班薪水';
      return null;
    }
    if (_regularSalary == null) return '请选择正班薪水';
    if (_hasOvertime && _overtimeSalary == null) return '请选择加班薪水';
    return null;
  }

''',
  );

  // 4) 加班时长为 0：提醒一次，允许强制保存
  _replace(
    _entry,
    r'''    final String? error = _validate();
    if (error != null) {
      _toast(error);
      return;
    }
''',
    r'''    final String? error = _validate();
    if (error != null) {
      _toast(error);
      return;
    }

    // 时长允许为 0；但「开了加班却没有加班时长」先提醒一次，用户确认后仍可保存
    if ((_onlyOvertime || _hasOvertime) && _overtimeMinutes == 0) {
      final bool? confirmed = await showDialog<bool>(
        context: context,
        builder: (BuildContext dialogContext) => AlertDialog(
          title: const Text('加班时长为 0'),
          content: const Text('加班时长不能为0，请确认是否继续保存。'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('返回修改'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('仍然保存'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
''',
  );

  // 5) 日历 0 时长：仍画 0h 方块，避免高度塌陷
  _replace(
    _dayLog,
    r'''    if (minutes > 0) return '${formatHoursShort(minutes)}h';
    if (pieceQuantity > 0) return '$pieceQuantity件';
    return '';''',
    r'''    if (minutes > 0) return '${formatHoursShort(minutes)}h';
    if (pieceQuantity > 0) return '$pieceQuantity件';
    // 0 时长也是合法打卡：给一个 0h 方块，避免日历格高度塌陷
    if (entries.isNotEmpty) return '0h';
    return '';''',
  );

  // 6) 统计跳过 0 时长记录（除零兜底 + 不虚增出勤）
  _replace(
    _stats,
    r'''    for (final TimeEntry entry in entries) {
      final Salary? salary = salariesById[entry.salaryId];''',
    r'''    for (final TimeEntry entry in entries) {
      // 0 时长记录（如「休息」打卡）不参与工时/天数/收入统计：
      // 既避免平均时薪一类计算除零，也避免把没干活的一天算成出勤。
      if (entry.durationMinutes == 0) continue;
      final Salary? salary = salariesById[entry.salaryId];''',
  );

  stdout.writeln('patched ok');
}

void _replace(String path, String from, String to) {
  final File file = File(path);
  final String source = file.readAsStringSync();
  if (!source.contains(from)) {
    stderr.writeln('MISS $path :: ${from.split('\n').first}');
    exit(2);
  }
  file.writeAsStringSync(source.replaceFirst(from, to));
}

void _replaceFunction(String path, String startMarker, String endMarker,
    String replacement) {
  final File file = File(path);
  final String source = file.readAsStringSync();
  final int start = source.indexOf(startMarker);
  final int end = start < 0 ? -1 : source.indexOf(endMarker, start);
  if (start < 0 || end < 0) {
    stderr.writeln('MISS fn $path');
    exit(3);
  }
  file.writeAsStringSync(source.replaceRange(start, end, replacement));
}