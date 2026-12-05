import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/setting_keys.dart';
import '../data/database/app_daos.dart';
import '../data/database/app_database.dart';
import '../theme/app_theme.dart';

/// 全局外观状态：当前只保留主题色。
///
/// 持久化格式为 `#RRGGBB`（例如 `#34C759`），同时兼容旧版存过的
/// ARGB 十进制字符串，老用户升级后不会丢主题色。
class AppThemeState {
  const AppThemeState({required this.themeColor});

  final Color themeColor;

  String get themeColorHex => AppTheme.hexOf(themeColor);

  AppThemeState copyWith({Color? themeColor}) {
    return AppThemeState(themeColor: themeColor ?? this.themeColor);
  }

  @override
  bool operator ==(Object other) {
    return other is AppThemeState && other.themeColor == themeColor;
  }

  @override
  int get hashCode => themeColor.hashCode;
}

class AppThemeNotifier extends AsyncNotifier<AppThemeState> {
  @override
  Future<AppThemeState> build() async {
    final AppDatabase db = ref.watch(appDatabaseProvider);
    final Map<String, String> settings = await db.readAllSettings();
    final Color? saved = AppTheme.parseColor(settings[SettingKeys.themeColor]);

    return AppThemeState(themeColor: saved ?? AppTheme.defaultSeed);
  }

  /// 只在用户点「确认」时调用一次：写库 + 内存状态一起更新。
  Future<void> setThemeColor(Color color) async {
    final AppDatabase db = ref.read(appDatabaseProvider);
    await db.putSetting(SettingKeys.themeColor, AppTheme.hexOf(color));
    final AppThemeState current =
        state.valueOrNull ??
        const AppThemeState(themeColor: AppTheme.defaultSeed);
    state = AsyncData<AppThemeState>(current.copyWith(themeColor: color));
  }
}

final AsyncNotifierProvider<AppThemeNotifier, AppThemeState> appThemeProvider =
    AsyncNotifierProvider<AppThemeNotifier, AppThemeState>(
      AppThemeNotifier.new,
    );

final Provider<ThemeData> themeDataProvider = Provider<ThemeData>((Ref ref) {
  final AppThemeState? theme = ref.watch(appThemeProvider).valueOrNull;
  return AppTheme.light(theme?.themeColor ?? AppTheme.defaultSeed);
});
