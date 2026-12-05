import 'dart:io';

String norm(String s) => s.replaceAll('\r\n', '\n');

void main() {
  // ---------- setting keys ----------
  final File keys = File('lib/core/setting_keys.dart');
  var k = norm(keys.readAsStringSync());
  k = k.replaceFirst(
    "  static const String webdavUser = 'webdav_user';\n",
    "  static const String webdavUser = 'webdav_user';\n"
    "\n"
    "  /// 每日自动备份开关（'true' / 'false'）与最近一次自动备份时间（ISO8601）。\n"
    "  static const String webdavAutoBackup = 'webdav_auto_backup';\n"
    "  static const String webdavLastAutoBackup = 'webdav_last_auto_backup';\n",
  );
  keys.writeAsStringSync(k);

  // ---------- home shell ----------
  final File shell = File('lib/features/shell/home_shell.dart');
  var h = norm(shell.readAsStringSync());
  h = h.replaceFirst(
    "import '../../providers/nav_provider.dart';",
    "import '../../data/backup/auto_backup.dart';\n"
    "import '../../data/database/app_database.dart';\n"
    "import '../../providers/nav_provider.dart';",
  );
  h = h.replaceFirst(
    'class HomeShell extends ConsumerWidget {\n'
    '  const HomeShell({super.key});\n'
    '\n'
    '  static const double _navHorizontal = 20;\n'
    '\n'
    '  @override\n'
    '  Widget build(BuildContext context, WidgetRef ref) {\n',
    'class HomeShell extends ConsumerStatefulWidget {\n'
    '  const HomeShell({super.key});\n'
    '\n'
    '  @override\n'
    '  ConsumerState<HomeShell> createState() => _HomeShellState();\n'
    '}\n'
    '\n'
    'class _HomeShellState extends ConsumerState<HomeShell>\n'
    '    with WidgetsBindingObserver {\n'
    '  static const double _navHorizontal = 20;\n'
    '\n'
    '  @override\n'
    '  void initState() {\n'
    '    super.initState();\n'
    '    WidgetsBinding.instance.addObserver(this);\n'
    '    WidgetsBinding.instance.addPostFrameCallback((_) {\n'
    '      AutoBackup.runIfDue(ref.read(appDatabaseProvider));\n'
    '    });\n'
    '  }\n'
    '\n'
    '  @override\n'
    '  void dispose() {\n'
    '    WidgetsBinding.instance.removeObserver(this);\n'
    '    super.dispose();\n'
    '  }\n'
    '\n'
    '  @override\n'
    '  void didChangeAppLifecycleState(AppLifecycleState state) {\n'
    '    if (state == AppLifecycleState.resumed) {\n'
    '      AutoBackup.runIfDue(ref.read(appDatabaseProvider));\n'
    '    }\n'
    '  }\n'
    '\n'
    '  @override\n'
    '  Widget build(BuildContext context) {\n',
  );
  shell.writeAsStringSync(h);

  // ---------- webdav settings page ----------
  final File page = File('lib/features/settings/webdav_settings_page.dart');
  var p = norm(page.readAsStringSync());
  p = p.replaceFirst(
    "import '../../core/text_input.dart';",
    "import '../../core/setting_keys.dart';\nimport '../../core/text_input.dart';",
  );
  p = p.replaceFirst(
    '  bool _testing = false;\n',
    '  bool _testing = false;\n'
    '  bool _autoBackup = false;\n'
    '  String? _lastAutoBackup;\n',
  );
  p = p.replaceFirst(
    '    final WebDavConfig? saved =\n'
    '        widget.initialConfig ?? await _service.loadConfig();\n',
    '    final WebDavConfig? saved =\n'
    '        widget.initialConfig ?? await _service.loadConfig();\n'
    '    final AppDatabase db = ref.read(appDatabaseProvider);\n'
    '    final String? auto = await db.readSetting(SettingKeys.webdavAutoBackup);\n'
    '    final String? last =\n'
    '        await db.readSetting(SettingKeys.webdavLastAutoBackup);\n',
  );
  p = p.replaceFirst(
    '      _loading = false;\n',
    '      _autoBackup = auto == \'true\';\n'
    '      _lastAutoBackup = last;\n'
    '      _loading = false;\n',
  );
  p = p.replaceFirst(
    '  @override\n'
    '  Widget build(BuildContext context) {\n',
    '  String _formatLast(String raw) {\n'
    '    final DateTime? time = DateTime.tryParse(raw);\n'
    '    if (time == null) return raw;\n'
    '    return time.toString().substring(0, 16).replaceFirst(\'T\', \' \');\n'
    '  }\n'
    '\n'
    '  Future<void> _toggleAutoBackup(bool value) async {\n'
    '    final AppDatabase db = ref.read(appDatabaseProvider);\n'
    '    await db.putSetting(\n'
    '      SettingKeys.webdavAutoBackup,\n'
    '      value ? \'true\' : \'false\',\n'
    '    );\n'
    '    if (!mounted) return;\n'
    '    setState(() => _autoBackup = value);\n'
    '    _toast(value ? \'已开启每日自动备份\' : \'已关闭每日自动备份\');\n'
    '  }\n'
    '\n'
    '  @override\n'
    '  Widget build(BuildContext context) {\n',
  );

  const String anchor =
      "                        : const Text(\n"
      "                            '测试连接',\n"
      "                            style: TextStyle(\n"
      "                              fontSize: 16,\n"
      "                              fontWeight: FontWeight.w600,\n"
      "                            ),\n"
      "                          ),\n"
      "                  ),\n"
      "                ),\n"
      "              ],\n";

  const String card =
      "                        : const Text(\n"
      "                            '测试连接',\n"
      "                            style: TextStyle(\n"
      "                              fontSize: 16,\n"
      "                              fontWeight: FontWeight.w600,\n"
      "                            ),\n"
      "                          ),\n"
      "                  ),\n"
      "                ),\n"
      "                const SizedBox(height: 14),\n"
      "                GlassCard(\n"
      "                  padding: const EdgeInsets.fromLTRB(4, 2, 12, 10),\n"
      "                  child: Column(\n"
      "                    crossAxisAlignment: CrossAxisAlignment.start,\n"
      "                    children: <Widget>[\n"
      "                      SwitchListTile.adaptive(\n"
      "                        contentPadding: const EdgeInsets.only(left: 12),\n"
      "                        value: _autoBackup,\n"
      "                        onChanged: busy ? null : _toggleAutoBackup,\n"
      "                        title: const Text(\n"
      "                          '每日 01:00 自动备份',\n"
      "                          style: TextStyle(\n"
      "                            fontSize: 15,\n"
      "                            fontWeight: FontWeight.w600,\n"
      "                            color: AppTheme.titleColor,\n"
      "                          ),\n"
      "                        ),\n"
      "                        subtitle: const Text(\n"
      "                          '每天凌晨 1 点后首次打开 App 时自动上传一次，静默执行、失败不打扰。',\n"
      "                          style: TextStyle(\n"
      "                            fontSize: 12.5,\n"
      "                            height: 1.5,\n"
      "                            color: AppTheme.subtitleColor,\n"
      "                          ),\n"
      "                        ),\n"
      "                      ),\n"
      "                      if (_lastAutoBackup != null)\n"
      "                        Padding(\n"
      "                          padding: const EdgeInsets.only(left: 12, top: 2),\n"
      "                          child: Text(\n"
      "                            '上次自动备份：' +\n"
      "                                _formatLast(_lastAutoBackup!),\n"
      "                            style: const TextStyle(\n"
      "                              fontSize: 12,\n"
      "                              color: AppTheme.subtitleColor,\n"
      "                            ),\n"
      "                          ),\n"
      "                        ),\n"
      "                    ],\n"
      "                  ),\n"
      "                ),\n"
      "              ],\n";

  if (!p.contains(anchor)) {
    throw StateError('anchor not found');
  }
  p = p.replaceFirst(anchor, card);
  page.writeAsStringSync(p);
  stdout.writeln('auto backup wired');
}
