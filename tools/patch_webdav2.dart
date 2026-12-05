import 'dart:io';

/// 所有含 $ 的片段都用 raw string（r'''...'''），避免脚本自身做插值。
void main() {
  final File file = File('lib/data/backup/webdav_backup_service.dart');
  String s = file.readAsStringSync().replaceAll('\r\n', '\n');

  void must(String from, String to) {
    if (!s.contains(from)) {
      stderr.writeln('missing: ${from.split('\n').first}');
      exit(1);
    }
    s = s.replaceFirst(from, to);
  }

  // 1) 路径不能带 base path：webdav_client 内部用 join(baseUri, path) 拼接。
  must(
    r'''  /// 备份文件放在「服务器地址所指向的目录」下，而不是服务器根目录。
  /// 例：https://dav.jianguoyun.com/dav/ → /dav/jiji_backup.json
  static String _remotePath(WebDavConfig config) {
    final Uri uri = Uri.parse(normalizeServerUrl(config.serverUrl));
    String base = uri.path;
    while (base.endsWith('/')) {
      base = base.substring(0, base.length - 1);
    }
    if (base.isEmpty) return '/$kWebDavBackupName';
    return '$base/$kWebDavBackupName';
  }''',
    r'''  /// 只返回相对路径：webdav_client 内部会用 join(baseUri, path) 拼接，
  /// 这里再带 /dav 之类的目录会变成 /dav/dav/...（坚果云会直接报错）。
  static String _remotePath(WebDavConfig config) => '/$kWebDavBackupName';''',
  );

  // 2) 删除旧文件失败不阻断上传。
  must(
    '''      // 部分网盘不支持 PUT 直接覆盖：先删旧文件，404 视为本来就不存在。
      try {
        await client.remove(path);
      } catch (error) {
        if (_statusCode(error) != 404) rethrow;
      }''',
    '''      // 先删旧文件，失败也继续：PUT 本身可覆盖，部分网盘不允许 DELETE。
      try {
        await client.remove(path);
      } catch (_) {
        // 忽略：404（本来就没有）、405（不允许 DELETE）、403 等都交给 PUT 判定。
      }''',
  );

  // 3) 补状态码文案。
  must(
    '''    if (code == 404) {
      return const WebDavException(
        '路径不存在，请检查服务器地址（坚果云应填 https://dav.jianguoyun.com/dav/）',
      );
    }''',
    '''    if (code == 404) {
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
    }''',
  );

  // 4) 未知错误带上状态码，便于定位。
  must(
    r'''    return WebDavException('连接失败：$text');''',
    r'''    if (code != null) {
      return WebDavException('连接失败（HTTP $code）：$text');
    }
    return WebDavException('连接失败：$text');''',
  );

  file.writeAsStringSync(s);
  stdout.writeln('webdav path/mapping fixed');
}