import '../database/app_daos.dart';
import '../database/app_database.dart';
import '../../core/setting_keys.dart';
import 'webdav_backup_service.dart';

/// 每日首次打开 App 时的自动云备份。
///
/// 只要用户当天第一次打开（或切回前台）App，就静默上传一次备份；
/// Wi-Fi 与移动数据均可，不做网络制式限制。
/// 同一天内重复启动不会重复上传，靠 [SettingKeys.webdavLastAutoBackup] 记录。
class AutoBackup {
  AutoBackup._();

  static bool _running = false;

  static Future<void> runIfDue(AppDatabase db) async {
    if (_running) return;
    _running = true;
    try {
      final String? enabled =
          await db.readSetting(SettingKeys.webdavAutoBackup);
      if (enabled != 'true') return;

      final DateTime now = DateTime.now();
      final String? lastRaw =
          await db.readSetting(SettingKeys.webdavLastAutoBackup);
      final DateTime? last = lastRaw == null ? null : DateTime.tryParse(lastRaw);
      // 今天已经备份过（同一天内多次启动不重复上传）。
      if (last != null &&
          last.year == now.year &&
          last.month == now.month &&
          last.day == now.day) {
        return;
      }

      final WebDavBackupService service = WebDavBackupService(db);
      final WebDavConfig? config = await service.loadConfig();
      if (config == null || !config.isComplete) return;

      await service.upload(config);
      await db.putSetting(
        SettingKeys.webdavLastAutoBackup,
        now.toIso8601String(),
      );
    } catch (_) {
      // 静默失败：不打扰使用，下次启动 / 回前台再试。
    } finally {
      _running = false;
    }
  }
}