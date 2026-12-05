import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/setting_keys.dart';
import '../../core/text_input.dart';
import '../../data/backup/webdav_backup_service.dart';
import '../../data/database/app_daos.dart';
import '../../data/database/app_database.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_snack_bar.dart';
import '../../widgets/glass_card.dart';

/// 「数据管理 → 云备份设置」：地址 / 账号 / 密码 + 选目录 + 保存 + 测试连接。
class WebDavSettingsPage extends ConsumerStatefulWidget {
  const WebDavSettingsPage({super.key, this.initialConfig});

  /// 已保存的配置（密码由调用方读安全存储后传入，仅用于预填）。
  final WebDavConfig? initialConfig;

  @override
  ConsumerState<WebDavSettingsPage> createState() => _WebDavSettingsPageState();
}

class _WebDavSettingsPageState extends ConsumerState<WebDavSettingsPage> {
  final TextEditingController _url = TextEditingController();
  final TextEditingController _user = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final FocusNode _passwordFocus = FocusNode();

  WebDavConfig? _saved;

  /// true 时密码框只显示密文，点「修改」才允许重新输入。
  bool _passwordLocked = false;
  bool _obscure = true;
  bool _loading = true;
  bool _saving = false;
  bool _testing = false;
  bool _autoBackup = false;
  String? _lastAutoBackup;

  WebDavBackupService get _service =>
      WebDavBackupService(ref.read(appDatabaseProvider));

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final WebDavConfig? saved =
        widget.initialConfig ?? await _service.loadConfig();
    final AppDatabase db = ref.read(appDatabaseProvider);
    final String? auto = await db.readSetting(SettingKeys.webdavAutoBackup);
    final String? last =
        await db.readSetting(SettingKeys.webdavLastAutoBackup);
    if (!mounted) return;
    setState(() {
      _saved = saved;
      if (saved != null) {
        _url.text = saved.serverUrl;
        _user.text = saved.username;
        // 已保存的密码直接回填成密文，不再显示明文；
        // 输入框本身是 obscureText，所以这里放明文也只会显示圆点。
        _password.text = saved.password;
        _passwordLocked = saved.password.isNotEmpty;
      }
      _autoBackup = auto == 'true';
      _lastAutoBackup = last;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _passwordFocus.dispose();
    _url.dispose();
    _user.dispose();
    _password.dispose();
    super.dispose();
  }

  WebDavConfig _formConfig() => WebDavConfig(
    serverUrl: cleanUserText(_url.text),
    username: cleanUserText(_user.text),
    password: _passwordLocked ? (_saved?.password ?? '') : _password.text,
  );

  void _toast(String message) {
    if (!mounted) return;
    showAppSnackBar(context, message);
  }

  void _unlockPassword() {
    setState(() {
      _passwordLocked = false;
      _password.text = '';
      _obscure = true;
    });
    _passwordFocus.requestFocus();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await _service.saveConfig(_formConfig());
      if (!mounted) return;
      showAppSnackBar(context, '云备份配置已保存');
      Navigator.of(context).pop(true);
    } on WebDavException catch (error) {
      _toast(error.message);
    } catch (error) {
      _toast('保存失败：$error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _test() async {
    if (_testing) return;
    FocusScope.of(context).unfocus();
    setState(() => _testing = true);
    try {
      await _service.testConnection(_formConfig());
      _toast('连接成功，可以开始云备份了');
    } on WebDavException catch (error) {
      _toast(error.message);
    } catch (error) {
      _toast('连接失败：$error');
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  /// 列一次云端目录，选一个可写目录填回「服务器地址」。
  Future<void> _pickDirectory() async {
    final Uri? uri = Uri.tryParse(_url.text.trim());
    if (uri == null || uri.host.isEmpty) {
      _toast('请先填写服务器地址，例如 https://dav.jianguoyun.com/dav/');
      return;
    }
    final String? picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext context) => _DirectoryPickerSheet(
        service: _service,
        config: _formConfig(),
        initialPath: uri.path.isEmpty ? '/' : uri.path,
      ),
    );
    if (picked == null || !mounted) return;
    final String origin = '${uri.scheme}://${uri.host}';
    setState(() {
      _url.text = picked.endsWith('/') ? '$origin$picked' : '$origin$picked/';
    });
    _toast('已选择目录：$picked');
  }

  String _formatLast(String raw) {
    final DateTime? time = DateTime.tryParse(raw);
    if (time == null) return raw;
    return time.toString().substring(0, 16).replaceFirst('T', ' ');
  }

  Future<void> _toggleAutoBackup(bool value) async {
    final AppDatabase db = ref.read(appDatabaseProvider);
    await db.putSetting(
      SettingKeys.webdavAutoBackup,
      value ? 'true' : 'false',
    );
    if (!mounted) return;
    setState(() => _autoBackup = value);
    _toast(value ? '已开启每日自动备份' : '已关闭每日自动备份');
  }

  @override
  Widget build(BuildContext context) {
    final Color primary = Theme.of(context).colorScheme.primary;
    final bool busy = _saving || _testing;

    return Scaffold(
      backgroundColor: AppTheme.canvas,
      appBar: AppBar(
        title: const Text('云备份设置'),
        backgroundColor: AppTheme.canvas,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppTheme.titleColor,
        elevation: 0,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 40),
              children: <Widget>[
                GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Icon(Icons.cloud_outlined, size: 20, color: primary),
                          const SizedBox(width: 8),
                          const Text(
                            '连接到你的 WebDAV 网盘',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.titleColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        '支持坚果云、Nextcloud 等标准 WebDAV 服务。'
                        '地址、账号存本地数据库，密码只进系统安全存储（不会明文落库）。',
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.6,
                          color: AppTheme.subtitleColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                GlassCard(
                  child: Column(
                    children: <Widget>[
                      _Field(
                        controller: _url,
                        label: '服务器地址',
                        hint: 'https://dav.jianguoyun.com/dav/记工时/',
                        keyboardType: TextInputType.url,
                        textInputAction: TextInputAction.next,
                        trailing: IconButton(
                          tooltip: '选择云端目录',
                          visualDensity: VisualDensity.compact,
                          onPressed: busy ? null : _pickDirectory,
                          icon: Icon(
                            Icons.folder_open_outlined,
                            size: 20,
                            color: primary,
                          ),
                        ),
                      ),
                      const Divider(height: 22),
                      _Field(
                        controller: _user,
                        label: '账号',
                        hint: '邮箱或用户名',
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                      ),
                      const Divider(height: 22),
                      _Field(
                        controller: _password,
                        focusNode: _passwordFocus,
                        label: '密码',
                        hint: _passwordLocked ? '已保存（点右侧修改）' : '坚果云请使用「应用密码」',
                        obscure: _obscure,
                        readOnly: _passwordLocked,
                        textInputAction: TextInputAction.done,
                        trailing: _passwordLocked
                            ? TextButton(
                                onPressed: busy ? null : _unlockPassword,
                                child: const Text('修改'),
                              )
                            : IconButton(
                                tooltip: _obscure ? '显示密码' : '隐藏密码',
                                visualDensity: VisualDensity.compact,
                                onPressed: () =>
                                    setState(() => _obscure = !_obscure),
                                icon: Icon(
                                  _obscure
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  size: 20,
                                  color: AppTheme.subtitleColor,
                                ),
                              ),
                      ),
                      if (_passwordLocked) ...<Widget>[
                        const SizedBox(height: 2),
                        Row(
                          children: <Widget>[
                            const Icon(
                              Icons.lock_outline,
                              size: 13,
                              color: AppTheme.subtitleColor,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                '密码已加密保存在系统安全区',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: AppTheme.subtitleColor.withValues(
                                    alpha: 0.9,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    '提示：坚果云用户请在网页端「账户信息 -> 安全选项」中生成【应用密码】，'
                    '切勿使用登录密码。坚果云根目录只读，服务器地址请填到可写目录，'
                    '例如 https://dav.jianguoyun.com/dav/记工时/（可点地址栏右侧文件夹选择）。',
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.6,
                      color: AppTheme.subtitleColor,
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  height: 52,
                  child: FilledButton(
                    onPressed: busy ? null : _save,
                    child: _saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            '保存配置',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 52,
                  child: OutlinedButton(
                    onPressed: busy ? null : _test,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: primary,
                      side: BorderSide(color: primary.withValues(alpha: 0.45)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          AppTheme.radiusButton,
                        ),
                      ),
                    ),
                    child: _testing
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: primary,
                            ),
                          )
                        : const Text(
                            '测试连接',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 14),
                GlassCard(
                  padding: const EdgeInsets.fromLTRB(4, 2, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      SwitchListTile.adaptive(
                        contentPadding: const EdgeInsets.only(left: 12),
                        value: _autoBackup,
                        onChanged: busy ? null : _toggleAutoBackup,
                        title: const Text(
                          '每日自动备份',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.titleColor,
                          ),
                        ),
                        subtitle: const Text(
                          '每天首次打开 App 时自动上传一次，Wi-Fi 与移动数据均可，静默执行、失败不打扰。',
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.5,
                            color: AppTheme.subtitleColor,
                          ),
                        ),
                      ),
                      if (_lastAutoBackup != null)
                        Padding(
                          padding: const EdgeInsets.only(left: 12, top: 2),
                          child: Text(
                            '上次自动备份：' +
                                _formatLast(_lastAutoBackup!),
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.subtitleColor,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.label,
    required this.hint,
    this.keyboardType,
    this.textInputAction,
    this.obscure = false,
    this.readOnly = false,
    this.trailing,
    this.focusNode,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool obscure;
  final bool readOnly;
  final Widget? trailing;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppTheme.titleColor,
          ),
        ),
        TextField(
          controller: controller,
          focusNode: focusNode,
          readOnly: readOnly,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          inputFormatters: plainTextFormatters,
          obscureText: obscure,
          autocorrect: false,
          enableSuggestions: false,
          style: const TextStyle(fontSize: 15, color: AppTheme.titleColor),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(
              fontSize: 14,
              color: AppTheme.subtitleColor,
            ),
            border: InputBorder.none,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 8),
            suffixIcon: trailing,
          ),
        ),
      ],
    );
  }
}

/// 云端目录浏览器：逐级进入文件夹，选中后把路径回填到服务器地址。
class _DirectoryPickerSheet extends StatefulWidget {
  const _DirectoryPickerSheet({
    required this.service,
    required this.config,
    required this.initialPath,
  });

  final WebDavBackupService service;
  final WebDavConfig config;
  final String initialPath;

  @override
  State<_DirectoryPickerSheet> createState() => _DirectoryPickerSheetState();
}

class _DirectoryPickerSheetState extends State<_DirectoryPickerSheet> {
  late String _path = widget.initialPath.isEmpty ? '/' : widget.initialPath;
  List<String> _dirs = const <String>[];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final List<String> dirs = await widget.service.listDirectories(
        widget.config,
        _path,
      );
      dirs.sort();
      if (!mounted) return;
      setState(() {
        _dirs = dirs;
        _loading = false;
      });
    } on WebDavException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '读取目录失败：$error';
        _loading = false;
      });
    }
  }

  String get _parent {
    final String trimmed = _path.endsWith('/')
        ? _path.substring(0, _path.length - 1)
        : _path;
    final int index = trimmed.lastIndexOf('/');
    if (index <= 0) return '/';
    return trimmed.substring(0, index + 1);
  }

  String _nameOf(String path) {
    final String trimmed = path.endsWith('/')
        ? path.substring(0, path.length - 1)
        : path;
    final int index = trimmed.lastIndexOf('/');
    return index < 0 ? trimmed : trimmed.substring(index + 1);
  }

  @override
  Widget build(BuildContext context) {
    final Color primary = Theme.of(context).colorScheme.primary;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.dividerColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              '选择云端目录',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppTheme.titleColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _path,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: AppTheme.subtitleColor),
            ),
            const SizedBox(height: 10),
            Flexible(
              child: _loading
                  ? const SizedBox(
                      height: 180,
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : _error != null
                  ? SingleChildScrollView(
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.6,
                          color: AppTheme.danger,
                        ),
                      ),
                    )
                  : ListView(
                      shrinkWrap: true,
                      children: <Widget>[
                        if (_path != '/')
                          ListTile(
                            dense: true,
                            leading: const Icon(Icons.arrow_upward, size: 20),
                            title: const Text('上一级'),
                            onTap: () {
                              _path = _parent;
                              _load();
                            },
                          ),
                        for (final String dir in _dirs)
                          ListTile(
                            dense: true,
                            leading: Icon(
                              Icons.folder_outlined,
                              size: 20,
                              color: primary,
                            ),
                            title: Text(
                              _nameOf(dir),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onTap: () {
                              _path = dir.endsWith('/') ? dir : '$dir/';
                              _load();
                            },
                          ),
                        if (_dirs.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Center(
                              child: Text(
                                '当前目录下没有子文件夹',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: AppTheme.subtitleColor,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(_path),
                child: Text(
                  '使用此目录',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}