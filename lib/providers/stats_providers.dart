import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/date_x.dart';
import '../data/database/app_daos.dart';
import '../data/database/app_database.dart';
import '../features/stats/stats_models.dart';
import 'worklog_providers.dart';

final StateProvider<StatsRange> statsRangeProvider = StateProvider<StatsRange>((
  Ref ref,
) {
  final DateTime start = monthStart(DateTime.now());
  return StatsRange(
    period: StatsPeriod.month,
    start: start,
    end: nextMonthStart(start),
  );
});

final StreamProvider<List<TimeEntry>> statsEntriesProvider =
    StreamProvider<List<TimeEntry>>((Ref ref) {
      final StatsRange range = ref.watch(statsRangeProvider);
      return ref
          .watch(appDatabaseProvider)
          .watchEntriesBetween(range.start, range.end);
    });

final StreamProvider<List<AllowanceDeduction>> statsAdjustmentsProvider =
    StreamProvider<List<AllowanceDeduction>>((Ref ref) {
      final StatsRange range = ref.watch(statsRangeProvider);
      return ref
          .watch(appDatabaseProvider)
          .watchAdjustmentsBetween(range.start, range.end);
    });

final Provider<StatsData> statsDataProvider = Provider<StatsData>((Ref ref) {
  final StatsRange range = ref.watch(statsRangeProvider);
  final List<TimeEntry> entries =
      ref.watch(statsEntriesProvider).valueOrNull ?? const <TimeEntry>[];
  final List<AllowanceDeduction> adjustments =
      ref.watch(statsAdjustmentsProvider).valueOrNull ??
      const <AllowanceDeduction>[];
  return StatsData.build(
    range: range,
    entries: entries,
    adjustments: adjustments,
    salariesById: ref.watch(salaryMapProvider),
  );
});
