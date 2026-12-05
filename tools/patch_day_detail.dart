import 'dart:io';

const String dayItemFile = '''import '../data/database/app_database.dart';

/// 当日详情里的混合条目：工时记录或补贴/扣款。
///
/// 两张表的主键会重复（工时 1 / 补扣 1），所以列表 Key 必须带类型前缀。
sealed class DayItem {
  const DayItem();
}

final class DayTimeItem extends DayItem {
  const DayTimeItem(this.entry);

  final TimeEntry entry;
}

final class DayAdjustmentItem extends DayItem {
  const DayAdjustmentItem(this.adjustment);

  final AllowanceDeduction adjustment;
}
''';

const String providersAddition = '''
/// 某一天发生的补贴 / 扣款（含已隐藏：金额照算，视图里只做弱化）。
final StreamProviderFamily<List<AllowanceDeduction>, DateTime>
dayAdjustmentsProvider =
    StreamProvider.family<List<AllowanceDeduction>, DateTime>((
      Ref ref,
      DateTime day,
    ) {
      final DateTime start = utcDay(day);
      return ref
          .watch(appDatabaseProvider)
          .watchAdjustmentsBetween(start, start.add(const Duration(days: 1)));
    });

/// 当日详情合并列表：工时在前、补扣在后；同类型按 id 倒序（后添加的在上）。
final ProviderFamily<List<DayItem>, DateTime> dayDetailProvider =
    Provider.autoDispose.family<List<DayItem>, DateTime>((
      Ref ref,
      DateTime day,
    ) {
      final List<TimeEntry> entries =
          ref.watch(dayEntriesProvider(day)).valueOrNull ??
          const <TimeEntry>[];
      final List<AllowanceDeduction> adjustments =
          ref.watch(dayAdjustmentsProvider(day)).valueOrNull ??
          const <AllowanceDeduction>[];

      final List<DayItem> items = <DayItem>[
        for (final TimeEntry entry in entries) DayTimeItem(entry),
        for (final AllowanceDeduction adjustment in adjustments)
          DayAdjustmentItem(adjustment),
      ];

      int rank(DayItem item) => item is DayTimeItem ? 0 : 1;
      int idOf(DayItem item) => item is DayTimeItem
          ? item.entry.id
          : (item as DayAdjustmentItem).adjustment.id;

      items.sort((DayItem a, DayItem b) {
        final int byRank = rank(a).compareTo(rank(b));
        return byRank != 0 ? byRank : idOf(b).compareTo(idOf(a));
      });
      return items;
    });
''';

const String sectionCode = r'''class _DayDetailSection extends ConsumerWidget {
  const _DayDetailSection({required this.day});

  final DateTime? day;

  String _entryLabel(TimeEntry entry, Salary? salary) {
    if (salary == null) {
      return '已删除的薪水 · ${entry.durationMinutes} 分钟';
    }
    final String kind = salary.salaryType == SalaryKind.overtime
        ? '加班 '
        : '正班 ';
    final String duration = salary.type.isPiece
        ? '${entry.durationMinutes}件'
        : '${formatHoursShort(entry.durationMinutes)}小时';
    final String rate = '(${formatMoney(salary.rate)}${salary.type.rateUnit})';
    return '$kind$duration ${salary.name}$rate';
  }

  /// 工时与补扣来自两张表，主键会重复，Key 必须带类型前缀。
  String _keyOf(DayItem item) {
    return item is DayTimeItem
        ? 'time_${item.entry.id}'
        : 'allowance_${(item as DayAdjustmentItem).adjustment.id}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DateTime? date = day;
    final List<DayItem> items = date == null
        ? const <DayItem>[]
        : ref.watch(dayDetailProvider(date));
    final Map<int, Salary> salaryMap = ref.watch(salaryMapProvider);
    final Color primary = Theme.of(context).colorScheme.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: <Widget>[
              const Text(
                '当日详情',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.titleColor,
                ),
              ),
              const Spacer(),
              if (date != null)
                Text(
                  '${date.month}月${date.day}日',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.subtitleColor,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (date == null)
          const _DayEmptyHint(text: '在上方日历中选择一天，查看当天打卡记录')
        else if (items.isEmpty)
          const _DayEmptyHint(text: '今日暂无打卡记录')
        else
          for (final DayItem item in items)
            Padding(
              key: ValueKey<String>(_keyOf(item)),
              padding: const EdgeInsets.only(bottom: 8),
              child: item is DayTimeItem
                  ? _TimeEntryCard(
                      entry: item.entry,
                      label: _entryLabel(
                        item.entry,
                        salaryMap[item.entry.salaryId],
                      ),
                      primary: primary,
                    )
                  : _AdjustmentCard(
                      adjustment: (item as DayAdjustmentItem).adjustment,
                      primary: primary,
                    ),
            ),
      ],
    );
  }
}

class _TimeEntryCard extends ConsumerWidget {
  const _TimeEntryCard({
    required this.entry,
    required this.label,
    required this.primary,
  });

  final TimeEntry entry;
  final String label;
  final Color primary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      // 点工时 → 复用打卡表单的编辑态
      onTap: () => showEntryEditor(
        context,
        ref,
        date: entry.date,
        entry: entry,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.35,
                color: AppTheme.titleColor,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            formatYuan(entry.amount),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _AdjustmentCard extends ConsumerWidget {
  const _AdjustmentCard({required this.adjustment, required this.primary});

  final AllowanceDeduction adjustment;
  final Color primary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool isAllowance = adjustment.type.isAllowance;
    final Color color = isAllowance ? primary : AppTheme.danger;
    final String amount =
        '${isAllowance ? '+' : '-'}${formatYuan(adjustment.amount)}';

    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      // 点补扣 → 补扣编辑表单（改名称 / 改金额 / 删除）
      onTap: () => showAllowanceEditor(
        context,
        ref,
        adjustment: adjustment,
      ),
      child: Row(
        children: <Widget>[
          StatusTag(
            label: adjustment.type.label,
            color: color,
            filled: true,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              adjustment.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                color: adjustment.isHidden
                    ? AppTheme.subtitleColor
                    : AppTheme.titleColor,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            amount,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

''';

void main() {
  File('lib/domain/day_item.dart').writeAsStringSync(dayItemFile);

  final File providers = File('lib/providers/worklog_providers.dart');
  String source = providers.readAsStringSync();
  source = source.replaceFirst(
    "import '../../domain/day_log.dart';",
    "import '../../domain/day_item.dart';\nimport '../../domain/day_log.dart';",
  );
  if (!source.contains('dayDetailProvider')) {
    const String marker =
        "final StreamProvider<List<AllowanceDeduction>> monthAdjustmentsProvider =";
    if (!source.contains(marker)) {
      stderr.writeln('provider marker missing');
      exitCode = 1;
      return;
    }
    source = source.replaceFirst(marker, '$providersAddition\n$marker');
  }
  providers.writeAsStringSync(source);

  final File page = File('lib/features/worklog/work_log_page.dart');
  String pageSource = page.readAsStringSync();
  pageSource = pageSource.replaceFirst(
    "import '../../domain/day_log.dart';",
    "import '../../domain/day_item.dart';\nimport '../../domain/day_log.dart';",
  );
  pageSource = pageSource.replaceFirst(
    "import '../../widgets/glass_card.dart';",
    "import '../../widgets/glass_card.dart';\nimport '../../widgets/status_tag.dart';",
  );

  const String start = 'class _DayDetailSection extends ConsumerWidget {';
  const String end = 'class _DayEmptyHint extends StatelessWidget {';
  final int from = pageSource.indexOf(start);
  final int to = pageSource.indexOf(end);
  if (from < 0 || to < 0 || to <= from) {
    stderr.writeln('section markers missing');
    exitCode = 1;
    return;
  }
  pageSource =
      pageSource.substring(0, from) + sectionCode + pageSource.substring(to);
  page.writeAsStringSync(pageSource);
  stdout.writeln('patched day detail');
}