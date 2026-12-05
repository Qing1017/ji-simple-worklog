/// Settings 表的 key 常量。
abstract final class SettingKeys {
  static const String themeColor = 'theme_color';
  static const String runningTimer = 'running_timer';

  /// 日历区域背景图（App 私有目录路径）与显示强度（0–1）。

  /// WebDAV 云备份：地址与账号存普通设置表，密码单独进安全存储。
  static const String webdavUrl = 'webdav_url';
  static const String webdavUser = 'webdav_user';

  /// 每日自动备份开关（'true' / 'false'）与最近一次自动备份时间（ISO8601）。
  static const String webdavAutoBackup = 'webdav_auto_backup';
  static const String webdavLastAutoBackup = 'webdav_last_auto_backup';

  /// 日历双色块的自定义颜色（Hex）。
  static const String calendarTimeBlockColor = 'calendar_time_block_color';
  static const String calendarAmountBlockColor = 'calendar_amount_block_color';

  /// 节假日数据缓存（JSON）与最近更新时间（ISO8601）。
  static const String holidayData = 'holiday_data';
  static const String holidayUpdatedAt = 'holiday_updated_at';
}
