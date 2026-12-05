import 'dart:io';

void main() {
  _patchManifest();
  _patchService();
  stdout.writeln('webdav patch done');
}

void _patchManifest() {
  final File file = File('android/app/src/main/AndroidManifest.xml');
  String s = file.readAsStringSync().replaceAll('\r\n', '\n');
  if (!s.contains('android.permission.INTERNET')) {
    s = s.replaceFirst(
      '<manifest xmlns:android="http://schemas.android.com/apk/res/android">',
      '<manifest xmlns:android="http://schemas.android.com/apk/res/android">\n'
          '    <!-- 云备份（WebDAV）需要联网；release 包不会自动带上这条权限。 -->\n'
          '    <uses-permission android:name="android.permission.INTERNET"/>\n',
    );
  }
  if (!s.contains('usesCleartextTraffic')) {
    s = s.replaceFirst(
      'android:label="极简记工时"',
      'android:label="极简记工时"\n        android:usesCleartextTraffic="true"',
    );
  }
  file.writeAsStringSync(s);
}

void _patchService() {
  final File file = File('lib/data/backup/webdav_backup_service.dart');
  String s = file.readAsStringSync().replaceAll('\r\n', '\n');

  void must(String from, String to) {
    if (!s.contains(from)) {
      stderr.writeln('missing: ${from.split('\n').first}');
      exit(1);
    }
    s = s.replaceFirst(from, to);
  }

  // 1) 保存配置时容忍「只填域名 / 末尾缺斜杠」。
  must(
    '''    final String url = config.serverUrl.trim();
    final String user = config.username.trim();
    final Uri? uri = Uri.tryParse(url);
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      throw const WebDavException('服务器地址需要以 http:// 或 https:// 开头');
    }''',
    '''    final String url = normalizeServerUrl(config.serverUrl);
    final String user = config.username.trim();
    final Uri? uri = Uri.tryParse(url);
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      throw const WebDavException(
        '服务器地址格式不正确，示例：https://dav.jianguoyun.com/dav/',
      );
    }''',
  );

  // 2) 客户端也走规范化后的地址。
  must(
    '''    final webdav.Client client = webdav.newClient(
      config.serverUrl.trim(),''',
    '''    final webdav.Client client = webdav.newClient(
      normalizeServerUrl(config.serverUrl),''',
  );

  // 3) 备份文件放到「服务器地址指向的目录」下，而不是服务器根目录。
  s = s.replaceAll(
    "    const String path = '/\$kWebDavBackupName';",
    '    final String path = _remotePath(config);',
  );

  // 4) 新增规范化与路径拼接工具。
  must(
    '''  /// ping 成功即代表地址 / 账号 / 密码三者都对。''',
    '''  /// 容忍用户只填域名、前后空格、末尾缺斜杠。
  static String normalizeServerUrl(String raw) {
    String url = raw.trim();
    if (url.isEmpty) return url;
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'https://\$url';
    }
    return url;
  }

  /// 备份文件放在「服务器地址所指向的目录」下，而不是服务器根目录。
  /// 例：https://dav.jianguoyun.com/dav/ → /dav/jiji_backup.json
  static String _remotePath(WebDavConfig config) {
    final Uri uri = Uri.parse(normalizeServerUrl(config.serverUrl));
    String base = uri.path;
    while (base.endsWith('/')) {
      base = base.substring(0, base.length - 1);
    }
    if (base.isEmpty) return '/\$kWebDavBackupName';
    return '\$base/\$kWebDavBackupName';
  }

  /// ping 成功即代表地址 / 账号 / 密码三者都对。''',
  );

  // 5) 证书错误单独提示，其余网络错误保持友好文案。
  must(
    """    if (text.contains('SocketException') ||
        text.contains('HandshakeException') ||
        text.contains('Connection')) {
      return const WebDavException('网络错误：无法连接服务器，请检查网络或地址');
    }""",
    """    if (text.contains('HandshakeException') ||
        text.contains('CERTIFICATE')) {
      return const WebDavException(
        'HTTPS 证书校验失败：服务器证书不受信任，请改用 http 或换服务器地址',
      );
    }
    if (text.contains('SocketException') ||
        text.contains('Connection')) {
      return const WebDavException('网络错误：无法连接服务器，请检查网络或地址');
    }""",
  );

  file.writeAsStringSync(s);
}