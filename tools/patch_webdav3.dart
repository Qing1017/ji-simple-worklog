import 'dart:io';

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

  // 1) 读配置时统一清洗（复制粘贴常带空格/换行）。
  must(
    '''      final String url = settings[SettingKeys.webdavUrl] ?? '';
      final String user = settings[SettingKeys.webdavUser] ?? '';
      final String password = await _storage.read(key: _kPasswordKey) ?? '';''',
    '''      final String url = normalizeServerUrl(settings[SettingKeys.webdavUrl] ?? '');
      final String user = sanitizeCredential(settings[SettingKeys.webdavUser] ?? '');
      final String password =
          sanitizeCredential(await _storage.read(key: _kPasswordKey) ?? '');''',
  );

  // 2) 保存时同样清洗，并把地址补成以 / 结尾。
  must(
    '''    final String url = normalizeServerUrl(config.serverUrl);
    final String user = config.username.trim();''',
    '''    final String url = normalizeServerUrl(config.serverUrl);
    final String user = sanitizeCredential(config.username);
    final String password = sanitizeCredential(config.password);''',
  );
  must(
    '''    if (config.password.isEmpty) {
      throw const WebDavException('密码不能为空');
    }

    await _db.putSetting(SettingKeys.webdavUrl, url);
    await _db.putSetting(SettingKeys.webdavUser, user);
    await _storage.write(key: _kPasswordKey, value: config.password);''',
    '''    if (password.isEmpty) {
      throw const WebDavException('密码不能为空');
    }

    await _db.putSetting(SettingKeys.webdavUrl, url);
    await _db.putSetting(SettingKeys.webdavUser, user);
    await _storage.write(key: _kPasswordKey, value: password);''',
  );

  // 3) URL 规范化：补协议 + 末尾斜杠。
  must(
    r'''  static String normalizeServerUrl(String raw) {
    String url = raw.trim();
    if (url.isEmpty) return url;
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'https://$url';
    }
    return url;
  }''',
    r'''  static String normalizeServerUrl(String raw) {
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
      raw.replaceAll(RegExp(r'[\r\n\t\u00A0]'), '').trim();''',
  );

  // 4) 客户端使用清洗后的账号密码。
  must(
    '''    final webdav.Client client = webdav.newClient(
      normalizeServerUrl(config.serverUrl),
      user: config.username.trim(),
      password: config.password,
    );''',
    '''    final webdav.Client client = webdav.newClient(
      normalizeServerUrl(config.serverUrl),
      user: sanitizeCredential(config.username),
      password: sanitizeCredential(config.password),
    );''',
  );

  // 5) 连接测试：先列目录验证认证，再探测写权限（坚果云根目录只读）。
  must(
    '''    try {
      await _client(config).ping();
    } catch (error) {
      throw _mapError(error);
    }
  }''',
    '''    final webdav.Client client = _client(config);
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
        if (item.isDir) item.path,
    ];
  }''',
  );

  // 6) 401 与 403 分开：403 是权限问题，不是密码错。
  must(
    '''    if (code == 401 || code == 403) {
      return const WebDavException('认证失败：账号或密码不正确');
    }''',
    '''    if (code == 401) {
      return const WebDavException(
        '认证失败：账号或密码不正确（坚果云请使用「应用密码」，不要用登录密码）',
      );
    }
    if (code == 403) {
      return const WebDavException(
        '没有写入权限（HTTP 403）。坚果云根目录是只读的，'
        '请把服务器地址填到可写目录（例如 https://dav.jianguoyun.com/dav/记工时/）。',
      );
    }''',
  );

  file.writeAsStringSync(s);
  stdout.writeln('webdav auth hardened');
}