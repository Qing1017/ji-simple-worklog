import 'dart:io';

const String newFunction = '''  Future<void> _writeEntries(BatchEntryDraft draft) async {
    final Map<int, Salary> salaryMap = ref.read(salaryMapProvider);
    final Salary? regular =
        draft.onlyOvertime ? null : salaryMap[draft.salaryId];
    final Salary? overtime = draft.overtimeSalaryId == null
        ? null
        : salaryMap[draft.overtimeSalaryId];
    if (!draft.onlyOvertime && regular == null) {
      _toast('薪水不存在，请刷新后重试');
      return;
    }
    if (overtime == null && (draft.onlyOvertime || draft.hasOvertime)) {
      _toast('加班薪水不存在，请刷新后重试');
      return;
    }
    if (draft.onlyOvertime && overtime == null) {
      _toast('请选择加班薪水');
      return;
    }

    final List<DateTime> days = _selectedDates;
    if (days.isEmpty) return;
    final DateTime end = days.last.add(const Duration(days: 1));

    setState(() => _saving = true);
    try {
      final AppDatabase db = ref.read(appDatabaseProvider);
      final List<TimeEntry> existing =
          await db.fetchEntriesBetween(days.first, end);
      final Set<int> salaryIds = <int>{
        if (regular != null) regular.id,
        if (overtime != null) overtime.id,
      };
      // 冲突定义：同一天、本批任一条薪水已经有记录
      final Set<int> occupied = existing
          .where((TimeEntry e) => salaryIds.contains(e.salaryId))
          .map((TimeEntry e) => dayKeyOf(e.date))
          .toSet();
      final int conflicts =
          days.where((DateTime d) => occupied.contains(dayKeyOf(d))).length;

      if (conflicts > 0) {
        final bool? go = await showDialog<bool>(
          context: context,
          builder: (BuildContext ctx) => AlertDialog(
            title: const Text('存在重复打卡'),
            content: Text(
              '选中的日期中有 \$conflicts 天已存在本批薪水的打卡记录，'
              '是否跳过这些日期继续？',
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('跳过并继续'),
              ),
            ],
          ),
        );
        if (go != true) return;
      }

      final List<DateTime> targets = days
          .where((DateTime d) => !occupied.contains(dayKeyOf(d)))
          .toList();
      if (targets.isEmpty) {
        _toast('选中的日期都已有本批薪水的记录');
        return;
      }

      final int? projectId = ref.read(currentProjectIdProvider);
      final List<TimeEntriesCompanion> rows = <TimeEntriesCompanion>[];
      for (final DateTime day in targets) {
        if (regular != null) {
          rows.add(TimeEntriesCompanion.insert(
            salaryId: regular.id,
            date: day,
            durationMinutes: draft.minutes,
            amount: computeAmount(
              type: regular.type,
              rate: regular.rate,
              durationMinutes: draft.minutes,
            ),
            note: Value<String?>(draft.note),
            projectId: Value<int?>(projectId),
            isSettled: Value<bool>(draft.settled),
          ));
        }
        if (overtime != null && (draft.hasOvertime || draft.onlyOvertime)) {
          rows.add(TimeEntriesCompanion.insert(
            salaryId: overtime.id,
            date: day,
            durationMinutes: draft.overtimeMinutes,
            amount: computeAmount(
              type: overtime.type,
              rate: overtime.rate,
              durationMinutes: draft.overtimeMinutes,
            ),
            note: Value<String?>(draft.note),
            projectId: Value<int?>(projectId),
            isSettled: Value<bool>(draft.settled),
          ));
        }
      }

      await db.batchInsertEntries(rows);
      if (!mounted) return;
      setState(() => _selectedDayKeys.clear());
      _toast(conflicts > 0 ? '批量打卡成功，已跳过 \$conflicts 天' : '批量打卡成功');
    } catch (error) {
      if (mounted) _toast('批量打卡失败：\$error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
''';

void main() {
  final File file = File('lib/features/worklog/batch_clock_page.dart');
  final String content = file.readAsStringSync().replaceAll('\r\n', '\n');
  final int start = content.indexOf('  Future<void> _writeEntries(BatchEntryDraft draft) async {');
  final int end = content.indexOf('  Future<void> _batchRest(');
  if (start < 0 || end < 0 || end <= start) {
    stderr.writeln('anchors not found');
    exit(1);
  }
  final String out =
      '${content.substring(0, start)}$newFunction\n${content.substring(end)}';
  file.writeAsStringSync(out);
  stdout.writeln('rewrote _writeEntries');
}