export '../data/holidays/holiday_repository.dart' show HolidaySnapshot;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/china_holidays.dart';
import '../data/database/app_database.dart';
import '../data/holidays/holiday_repository.dart';

final Provider<HolidayRepository> holidayRepositoryProvider =
    Provider<HolidayRepository>(
      (Ref ref) => HolidayRepository(ref.watch(appDatabaseProvider)),
    );

class HolidayNotifier extends AsyncNotifier<HolidaySnapshot> {
  @override
  Future<HolidaySnapshot> build() {
    return ref.watch(holidayRepositoryProvider).load();
  }

  /// 启动时调用：超过 7 天才联网，失败静默。
  Future<void> ensureFresh() async {
    final bool updated = await ref
        .read(holidayRepositoryProvider)
        .ensureFresh();
    if (!updated) return;
    state = AsyncData(await ref.read(holidayRepositoryProvider).load());
  }

  /// 手动「检查更新」，返回是否成功拉到新数据。
  Future<bool> refreshNow() async {
    final bool updated = await ref
        .read(holidayRepositoryProvider)
        .refresh();
    state = AsyncData(await ref.read(holidayRepositoryProvider).load());
    return updated;
  }
}

final AsyncNotifierProvider<HolidayNotifier, HolidaySnapshot>
holidayDataProvider = AsyncNotifierProvider<HolidayNotifier, HolidaySnapshot>(
  HolidayNotifier.new,
);

/// 日历实际使用的「日期 → 节假日」映射（远端缓存优先，内置表兜底）。
final Provider<Map<String, ChinaHoliday>> holidayMapProvider =
    Provider<Map<String, ChinaHoliday>>((Ref ref) {
      return ref.watch(holidayDataProvider).valueOrNull?.map ??
          builtinChinaHolidays;
    });