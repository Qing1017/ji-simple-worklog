import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/setting_keys.dart';
import '../data/database/app_daos.dart';
import '../data/database/app_database.dart';
import '../theme/app_theme.dart';

/// 日历双色块的可配色：
/// * 上方工时块默认沿用 [AppTheme.blockTime]（蓝）；
/// * 下方金额块默认跟随主题主色（null 表示跟随）。
class CalendarBlockColors {
  const CalendarBlockColors({this.timeColor, this.amountColor});

  final Color? timeColor;
  final Color? amountColor;

  Color get effectiveTimeColor => timeColor ?? AppTheme.blockTime;

  CalendarBlockColors copyWith({
    Color? timeColor,
    Color? amountColor,
    bool clearTime = false,
    bool clearAmount = false,
  }) {
    return CalendarBlockColors(
      timeColor: clearTime ? null : (timeColor ?? this.timeColor),
      amountColor: clearAmount ? null : (amountColor ?? this.amountColor),
    );
  }
}

class CalendarBlockColorsNotifier extends AsyncNotifier<CalendarBlockColors> {
  @override
  Future<CalendarBlockColors> build() async {
    final AppDatabase db = ref.watch(appDatabaseProvider);
    final String? rawTime = await db.readSetting(
      SettingKeys.calendarTimeBlockColor,
    );
    final String? rawAmount = await db.readSetting(
      SettingKeys.calendarAmountBlockColor,
    );
    return CalendarBlockColors(
      timeColor: rawTime == null ? null : AppTheme.parseColor(rawTime),
      amountColor: rawAmount == null ? null : AppTheme.parseColor(rawAmount),
    );
  }

  Future<void> setTimeColor(Color color) async {
    final AppDatabase db = ref.read(appDatabaseProvider);
    final Color normalized = AppTheme.normalizeSeed(color);
    await db.putSetting(
      SettingKeys.calendarTimeBlockColor,
      AppTheme.hexOf(normalized),
    );
    state = AsyncData(
      (state.valueOrNull ?? const CalendarBlockColors()).copyWith(
        timeColor: normalized,
      ),
    );
  }

  Future<void> setAmountColor(Color color) async {
    final AppDatabase db = ref.read(appDatabaseProvider);
    final Color normalized = AppTheme.normalizeSeed(color);
    await db.putSetting(
      SettingKeys.calendarAmountBlockColor,
      AppTheme.hexOf(normalized),
    );
    state = AsyncData(
      (state.valueOrNull ?? const CalendarBlockColors()).copyWith(
        amountColor: normalized,
      ),
    );
  }

  Future<void> reset() async {
    final AppDatabase db = ref.read(appDatabaseProvider);
    await db.removeSetting(SettingKeys.calendarTimeBlockColor);
    await db.removeSetting(SettingKeys.calendarAmountBlockColor);
    state = const AsyncData(CalendarBlockColors());
  }
}

final AsyncNotifierProvider<CalendarBlockColorsNotifier, CalendarBlockColors>
calendarBlockColorsProvider =
    AsyncNotifierProvider<CalendarBlockColorsNotifier, CalendarBlockColors>(
      CalendarBlockColorsNotifier.new,
    );

final Provider<Color> calendarTimeBlockColorProvider = Provider<Color>(
  (Ref ref) =>
      ref.watch(calendarBlockColorsProvider).valueOrNull?.effectiveTimeColor ??
      AppTheme.blockTime,
);

/// null 表示“跟随主题主色”，由调用方决定实际颜色。
final Provider<Color?> calendarAmountBlockColorProvider = Provider<Color?>(
  (Ref ref) =>
      ref.watch(calendarBlockColorsProvider).valueOrNull?.amountColor,
);