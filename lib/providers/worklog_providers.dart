import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/date_x.dart';
import '../core/setting_keys.dart';
import '../data/database/app_daos.dart';
import '../data/database/app_database.dart';
import '../domain/day_item.dart';
import 'project_providers.dart';

/// 薪水列表（按 sortOrder）。
final StreamProvider<List<Salary>> salaryListProvider =
    StreamProvider<List<Salary>>((Ref ref) {
      return ref.watch(appDatabaseProvider).watchSalaries();
    });

final Provider<Map<int, Salary>> salaryMapProvider = Provider<Map<int, Salary>>(
  (Ref ref) {
    final List<Salary> list =
        ref.watch(salaryListProvider).valueOrNull ?? const <Salary>[];
    return <int, Salary>{for (final Salary salary in list) salary.id: salary};
  },
);

/// 当前查看的月份（当月第一天）。
final StateProvider<DateTime> selectedMonthProvider = StateProvider<DateTime>(
  (Ref ref) => monthStart(DateTime.now()),
);

final StreamProvider<List<TimeEntry>> monthEntriesProvider =
    StreamProvider<List<TimeEntry>>((Ref ref) {
      final DateTime month = ref.watch(selectedMonthProvider);
      // 跟随“当前项目”：项目切换 → 本 provider 重建 → 首页汇总卡/日历自动刷新
      final int? projectId = ref.watch(currentProjectIdProvider);
      return ref
          .watch(appDatabaseProvider)
          .watchEntriesBetween(
            month,
            nextMonthStart(month),
            projectId: projectId,
            filterByProject: true,
          );
    });

/// 某一天（按当前项目过滤）的打卡记录，供首页「当日详情」使用。
final StreamProviderFamily<List<TimeEntry>, DateTime> dayEntriesProvider =
    StreamProvider.family<List<TimeEntry>, DateTime>((Ref ref, DateTime day) {
      final DateTime start = utcDay(day);
      final int? projectId = ref.watch(currentProjectIdProvider);
      return ref
          .watch(appDatabaseProvider)
          .watchEntriesBetween(
            start,
            start.add(const Duration(days: 1)),
            projectId: projectId,
            filterByProject: true,
          );
    });

/// 某一天发生的补贴 / 扣款（含已隐藏：金额照算，视图里只做弱化）。
final StreamProviderFamily<List<AllowanceDeduction>, DateTime>
dayAdjustmentsProvider =
    StreamProvider.family<List<AllowanceDeduction>, DateTime>((
      Ref ref,
      DateTime day,
    ) {
      final DateTime start = utcDay(day);
      // 含隐藏项：当日详情只做弱化展示，不参与过滤。
      return ref
          .watch(appDatabaseProvider)
          .watchAdjustmentsBetween(start, start.add(const Duration(days: 1)));
    });

/// 当日详情合并列表：工时在前、补扣在后；同类型按 id 倒序（后添加的在上）。
final AutoDisposeProviderFamily<List<DayItem>, DateTime> dayDetailProvider =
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

/// 首页汇总用：当前月份的补扣（隐藏项照算）。
final StreamProvider<List<AllowanceDeduction>> monthAdjustmentsProvider =
    StreamProvider<List<AllowanceDeduction>>((Ref ref) {
      final DateTime month = ref.watch(selectedMonthProvider);
      return ref
          .watch(appDatabaseProvider)
          .watchAdjustmentsBetween(month, nextMonthStart(month));
    });

/// 补扣管理页当前浏览的月份（独立于首页日历）。
final StateProvider<DateTime> allowanceMonthProvider = StateProvider<
    DateTime>((Ref ref) => monthStart(DateTime.now()));

/// 是否在补扣页显示「已隐藏」的记录。
final StateProvider<bool> allowanceShowHiddenProvider = StateProvider<bool>(
  (Ref ref) => false,
);

/// 补扣页列表：跟随补扣页自己的月份；默认只给未隐藏的，
/// 开关打开后连隐藏的一起给。按日期倒序，最新在最上面。
final StreamProvider<List<AllowanceDeduction>> allowanceListProvider =
    StreamProvider<List<AllowanceDeduction>>((Ref ref) {
      final bool includeHidden = ref.watch(allowanceShowHiddenProvider);
      final DateTime month = ref.watch(allowanceMonthProvider);
      final DateTime start = monthStart(month);
      final AppDatabase db = ref.watch(appDatabaseProvider);
      if (includeHidden) {
        return db.watchAdjustmentsBetween(start, nextMonthStart(start));
      }
      return db.watchVisibleAdjustmentsBetween(start, nextMonthStart(start));
    });

final StreamProvider<List<AllowanceDeduction>> allAdjustmentsProvider =
    StreamProvider<List<AllowanceDeduction>>((Ref ref) {
      return ref.watch(appDatabaseProvider).watchAllAdjustments();
    });

/// 批量设置页专用：跟着页面自己的月份走，同时跟随“当前项目”。
final batchMonthEntriesProvider =
    StreamProvider.family<List<TimeEntry>, DateTime>((Ref ref, DateTime month) {
      final DateTime start = monthStart(month);
      final int? projectId = ref.watch(currentProjectIdProvider);
      return ref
          .watch(appDatabaseProvider)
          .watchEntriesBetween(
            start,
            nextMonthStart(start),
            projectId: projectId,
            filterByProject: true,
          );
    });

final batchMonthAdjustmentsProvider =
    StreamProvider.family<List<AllowanceDeduction>, DateTime>((
      Ref ref,
      DateTime month,
    ) {
      final DateTime start = monthStart(month);
      return ref
          .watch(appDatabaseProvider)
          .watchAdjustmentsBetween(start, nextMonthStart(start));
    });

class RunningTimer {
  const RunningTimer({
    required this.salaryId,
    required this.startedAt,
    this.note,
  });

  final int salaryId;
  final DateTime startedAt;
  final String? note;

  int elapsedSeconds(DateTime now) {
    final int seconds = now.difference(startedAt).inSeconds;
    return seconds < 0 ? 0 : seconds;
  }

  String encode() => jsonEncode(<String, Object?>{
    'salary_id': salaryId,
    'started_at': startedAt.millisecondsSinceEpoch,
    'note': note,
  });

  static RunningTimer? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final Map<String, dynamic> map = jsonDecode(raw) as Map<String, dynamic>;
      final int? salaryId = map['salary_id'] as int?;
      final int? startedAt = map['started_at'] as int?;
      if (salaryId == null || startedAt == null) return null;
      return RunningTimer(
        salaryId: salaryId,
        startedAt: DateTime.fromMillisecondsSinceEpoch(startedAt),
        note: map['note'] as String?,
      );
    } catch (_) {
      return null;
    }
  }
}

/// 计时器状态落库，杀进程后仍可恢复。
class RunningTimerNotifier extends AsyncNotifier<RunningTimer?> {
  @override
  Future<RunningTimer?> build() async {
    final AppDatabase db = ref.watch(appDatabaseProvider);
    return RunningTimer.decode(await db.readSetting(SettingKeys.runningTimer));
  }

  Future<void> start({
    required int salaryId,
    String? note,
    DateTime? startedAt,
  }) async {
    final AppDatabase db = ref.read(appDatabaseProvider);
    final RunningTimer timer = RunningTimer(
      salaryId: salaryId,
      startedAt: startedAt ?? DateTime.now(),
      note: note,
    );
    await db.putSetting(SettingKeys.runningTimer, timer.encode());
    state = AsyncData<RunningTimer?>(timer);
  }

  Future<RunningTimer?> stop() async {
    final AppDatabase db = ref.read(appDatabaseProvider);
    final RunningTimer? timer = state.valueOrNull;
    await db.removeSetting(SettingKeys.runningTimer);
    state = const AsyncData<RunningTimer?>(null);
    return timer;
  }

  Future<void> cancel() => stop();
}

final AsyncNotifierProvider<RunningTimerNotifier, RunningTimer?>
runningTimerProvider =
    AsyncNotifierProvider<RunningTimerNotifier, RunningTimer?>(
      RunningTimerNotifier.new,
    );
