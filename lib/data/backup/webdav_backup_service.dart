import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:webdav_client/webdav_client.dart' as webdav;

import '../../core/setting_keys.dart';
import '../database/app_daos.dart';
import '../database/app_database.dart';
import 'data_backup_service.dart';

/// 云端备份文件名（固定，覆盖式备份）。
const String kWebDavBackupName = 'jiji_backup.json';

/// 密码只进系统安全存储，绝不落 Drift。
const String _kPasswordKey = 'webdav_password';

/// 所有 WebDAV 请求的统一上限，避免界面一直转圈。
const int kWebDavTimeoutMs = 15000;

/// 面向用户的 WebDAV 错误：message 可以直接丢进提示条。
class WebDavException implements Exception {
  const WebDavException(this.message);

  final String message;

  @override
  String toString() => message;
}

class WebDavConfig {
  const WebDavConfig({
    required this.serverUrl,
    required this.username,
    required this.password,
  });

  final String serverUrl;
  final String username;
  final String password;

  bool get isComplete =>
      serverUrl.trim().isNotEmpty &&
      username.trim().isNotEmpty &&
      password.isNotEmpty;

  String get host {
    final Uri? uri = Uri.tryParse(serverUrl.trim());
    if (uri == null || uri.host.isEmpty) return serverUrl.trim();
    return uri.host;
  }
}

/// WebDAV 云备份：配置读写 + ping + 上传 / 下载。
///
/// 服务器地址与账号存 Drift 的 Settings 表；密码只进 flutter_secure_storage。
class WebDavBackupService {
  WebDavBackupService(this._db, {FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final AppDatabase _db;
  final FlutterSecureStorage _storage;

  // -------------------------------------------------------------------------
  // 配置
  // -------------------------------------------------------------------------

  Future<WebDavConfig?> loadConfig() async {
    try {
      final Map<String, String> settings = await _db.readAllSettings();
      final String url = normalizeServerUrl(settings[SettingKeys.webdavUrl] ?? '');
      final String user = sanitizeCredential(settings[SettingKeys.webdavUser] ?? '');
      final String password =
          sanitizeCredential(await _storage.read(key: _kPasswordKey) ?? '');
      final WebDavConfig config = WebDavConfig(
        serverUrl: url,
        username: user,
        password: password,
      );
      return config.isComplete ? config : null;
    } catch (_) {
      // 安全存储偶发不可用（模拟器/旧系统）时按未配置处理，不崩页面。
      return null;
    }
  }

  Future<void> saveConfig(WebDavConfig config) async {
    final String url = normalizeServerUrl(config.serverUrl);
    final String user = sanitizeCredential(config.username);
    final String password = sanitizeCredential(config.password);
    final Uri? uri = Uri.tryParse(url);
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      throw const WebDavException(
        '服务器地址格式不正确，示例：https://dav.jianguoyun.com/dav/',
      );
    }
    if (user.isEmpty) {
      throw const WebDavException('账号不能为空');
    }
    if (password.isEmpty) {
      throw const WebDavException('密码不能为空');
    }

    await _db.putSetting(SettingKeys.webdavUrl, url);
    await _db.putSetting(SettingKeys.webdavUser, user);
    await _storage.write(key: _kPasswordKey, value: password);
  }

  Future<void> clearConfig() async {
    await _db.removeSetting(SettingKeys.webdavUrl);
    await _db.removeSetting(SettingKeys.webdavUser);
    await _storage.delete(key: _kPasswordKey);
  }

  // -------------------------------------------------------------------------
  // 连接
  // -------------------------------------------------------------------------

  webdav.Client _client(WebDavConfig config) {
    final webdav.Client client = webdav.newClient(
      normalizeServerUrl(config.serverUrl),
      user: sanitizeCredential(config.username),
      password: sanitizeCredential(config.password),
    );
    client.setConnectTimeout(kWebDavTimeoutMs);
    client.setSendTimeout(kWebDavTimeoutMs);
    client.setReceiveTimeout(kWebDavTimeoutMs);
    return client;
  }

  /// 容忍用户只填域名、前后空格、末尾缺斜杠。
  static String normalizeServerUrl(String raw) {
    String url = raw.trim();
    if (url.isEmpty) return url;
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'https://$url';
    }
    if (!url.endsWith('/')) url = '$url/';
    return url;
  }

  /// 账号 / 密码来自输入框或安全存储，复制粘贴常带首尾空白和换行。
  static String sanitizeCredential(String raw) =>
      raw.replaceAll(RegExp(r'[\r\n\t\u00A0]'), '').trim();

  /// 只返回相对路径：webdav_client 内部会用 join(baseUri, path) 拼接，
  /// 这里再带 /dav 之类的目录会变成 /dav/dav/...（坚果云会直接报错）。
  static String _remotePath(WebDavConfig config) => '/$kWebDavBackupName';

  /// ping 成功即代表地址 / 账号 / 密码三者都对。
  Future<void> testConnection(WebDavConfig config) async {
    if (!config.isComplete) {
      throw const WebDavException('请先填写服务器地址、账号和密码');
    }
    final webdav.Client client = _client(config);
    try {
      // PROPFIND 能成功即代表地址 + 账号 + 密码正确。
      await client.readDir('/');
    } catch (error) {
      throw _mapError(error);
    }

    // 再探测一次写权限：坚果云 /dav/ 根目录是只读的，必须用可写子目录。
    const String probe = '/.jiji_write_probe';
    try {
      await client.write(probe, Uint8List.fromList(<int>[48]));
      try {
        await client.remove(probe);
      } catch (_) {
        // 探测文件删不掉不影响结论。
      }
    } catch (error) {
      final int? code = _statusCode(error);
      if (code == 401) throw _mapError(error);
      throw const WebDavException(
        '账号认证通过，但当前目录不可写。坚果云根目录只读，'
        '请把服务器地址填到可写目录（例如 https://dav.jianguoyun.com/dav/记工时/）。',
      );
    }
  }

  /// 列出某个目录下的子文件夹（用于在设置页里选一个可写目录）。
  Future<List<String>> listDirectories(WebDavConfig config, String path) async {
    final webdav.Client client = _client(config);
    final List<webdav.File> items = await client.readDir(path);
    return <String>[
      for (final webdav.File item in items)
        if ((item.isDir ?? false) && item.path != null) item.path!,
    ];
  }

  // -------------------------------------------------------------------------
  // 上传 / 下载
  // -------------------------------------------------------------------------

  /// 生成 JSON 后覆盖上传；返回上传的字节数，便于提示。
  Future<int> upload(WebDavConfig config) async {
    if (!config.isComplete) {
      throw const WebDavException('请先在「云备份设置」里填写账号信息');
    }

    final String json = await buildBackupJson(_db);
    final Uint8List bytes = Uint8List.fromList(utf8.encode(json));
    final webdav.Client client = _client(config);
    final String path = _remotePath(config);

    try {
      // 先删旧文件，失败也继续：PUT 本身可覆盖，部分网盘不允许 DELETE。
      try {
        await client.remove(path);
      } catch (_) {
        // 忽略：404（本来就没有）、405（不允许 DELETE）、403 等都交给 PUT 判定。
      }
      await client.write(path, bytes);
    } catch (error) {
      throw _mapError(error);
    }
    return bytes.length;
  }

  /// 下载云端 JSON，交给已有的「事务 + 重映射 ID」导入逻辑。
  Future<ImportResult> downloadAndImport(WebDavConfig config) async {
    if (!config.isComplete) {
      throw const WebDavException('请先在「云备份设置」里填写账号信息');
    }

    final webdav.Client client = _client(config);
    final String path = _remotePath(config);

    final List<int> bytes;
    try {
      bytes = await client.read(path);
    } catch (error) {
      if (_statusCode(error) == 404) {
        throw const WebDavException('云端还没有备份文件，请先上传一次');
      }
      throw _mapError(error);
    }

    final String json = utf8.decode(bytes);
    return importBackupJson(
      _db,
      fileName: kWebDavBackupName,
      jsonText: json,
    );
  }

  // -------------------------------------------------------------------------
  // 错误映射
  // -------------------------------------------------------------------------

  /// 不直接依赖 dio 的具体异常类型（webdav_client 内部用 dio），
  /// 通过动态读取 response.statusCode，升级 dio 也不会编译报错。
  static int? _statusCode(Object error) {
    try {
      final dynamic dynamicError = error;
      final dynamic response = dynamicError.response;
      final dynamic code = response?.statusCode;
      return code is int ? code : null;
    } catch (_) {
      return null;
    }
  }

  static WebDavException _mapError(Object error) {
    if (error is WebDavException) return error;
    final int? code = _statusCode(error);
    if (code == 401) {
      return const WebDavException(
        '认证失败：账号或密码不正确（坚果云请使用「应用密码」，不要用登录密码）',
      );
    }
    if (code == 403) {
      return const WebDavException(
        '没有写入权限（HTTP 403）。坚果云根目录是只读的，'
        '请把服务器地址填到可写目录（例如 https://dav.jianguoyun.com/dav/记工时/）。',
      );
    }
    if (code == 404) {
      return const WebDavException(
        '路径不存在，请检查服务器地址（坚果云应填 https://dav.jianguoyun.com/dav/）',
      );
    }
    if (code == 405) {
      return const WebDavException(
        '服务器不允许该操作（HTTP 405），请检查地址是否指向 WebDAV 目录',
      );
    }
    if (code == 409) {
      return const WebDavException('目录不存在或无法创建（HTTP 409），请检查服务器地址');
    }
    if (code == 507) {
      return const WebDavException('云端空间不足（HTTP 507），请清理网盘后重试');
    }
    if (error is TimeoutException) {
      return const WebDavException('连接超时，请检查网络或服务器地址');
    }
    final String text = error.toString();
    if (text.contains('HandshakeException') ||
        text.contains('CERTIFICATE')) {
      return const WebDavException(
        'HTTPS 证书校验失败：服务器证书不受信任，请改用 http 或换服务器地址',
      );
    }
    if (text.contains('SocketException') ||
        text.contains('Connection')) {
      return const WebDavException('网络错误：无法连接服务器，请检查网络或地址');
    }
    if (code != null) {
      return WebDavException('连接失败（HTTP $code）：$text');
    }
    return WebDavException('连接失败：$text');
  }
}