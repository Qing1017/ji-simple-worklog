import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/backup/data_backup_service.dart';
import '../../data/backup/webdav_backup_service.dart';
import '../../data/database/app_database.dart';
import '../../providers/app_theme_provider.dart';
import '../../providers/worklog_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/app_snack_bar.dart';
import 'webdav_settings_page.dart';

/// 「我的 → 数据管理」：JSON 全量备份 / CSV 流水导出 / JSON 追加导入。
class DataManagementPage extends ConsumerStatefulWidget {
  const DataManagementPage({super.key});

  @override
  ConsumerState<DataManagementPage> createState() => _DataManagementPageState();
}

class _DataManagementPageState extends ConsumerState<DataManagementPage> {
  bool _busy = false;
  String _busyText = '处理中…';

  WebDavConfig? _webdav;
  bool _webdavLoaded = false;

  WebDavBackupService get _webdavService =>
      WebDavBackupService(ref.read(appDatabaseProvider));

  @override
  void initState() {
    super.initState();
    _loadWebDav();
  }

  Future<void> _loadWebDav() async {
    final WebDavConfig? config = await _webdavService.loadConfig();
    if (!mounted) return;
    setState(() {
      _webdav = config;
      _webdavLoaded = true;
    });
  }

  Future<void> _openWebDavSettings() async {
    final bool? saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => WebDavSettingsPage(initialConfig: _webdav),
      ),
    );
    if (!mounted) return;
    await _loadWebDav();
    if (saved == true && mounted) _toast('云备份已就绪，可以上传了');
  }

  /// 未配置时先引导去设置，避免用户点了没反应。
  Future<bool> _ensureWebDav() async {
    if (_webdav != null) return true;
    _toast('请先完成云备份设置');
    await _openWebDavSettings();
    return _webdav != null;
  }

  Future<void> _uploadToCloud() async {
    if (!await _ensureWebDav()) return;
    final WebDavConfig config = _webdav!;
    if (!mounted) return;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('覆盖云端备份'),
        content: const Text(
          '云端如果存在旧备份将被覆盖，是否继续？\n\n'
          '文件名固定为 $kWebDavBackupName，覆盖后无法找回上一份。',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('继续上传'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    _setBusy(true, '正在上传到云端…');
    try {
      final int bytes = await _webdavService.upload(config);
      _toast('已上传到云端（${(bytes / 1024).toStringAsFixed(1)} KB）');
    } on WebDavException catch (error) {
      _toast(error.message);
    } catch (error) {
      _toast('上传失败：$error');
    } finally {
      _setBusy(false);
    }
  }

  Future<void> _restoreFromCloud() async {
    if (!await _ensureWebDav()) return;
    final WebDavConfig config = _webdav!;
    if (!mounted) return;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('从云端恢复'),
        content: const Text(
          '将从云端下载 $kWebDavBackupName，并与本机数据合并：\n\n'
          '本机已有的记录全部保留，只把备份里多出来的记录补进来；'
          '薪水按「名称 + 计薪方式 + 费率」、项目按名称复用，工时与补扣按内容去重，不会重复叠加。\n\n'
          '整个过程在一个事务里，失败会整体回滚。',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('开始恢复'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    _setBusy(true, '正在从云端恢复…');
    try {
      final ImportResult result = await _webdavService.downloadAndImport(config);
      ref.invalidate(salaryListProvider);
      ref.invalidate(appThemeProvider);
      _toast(
        '成功恢复 ${result.total} 条记录'
        '（薪水 ${result.salaries} · 工时 ${result.timeEntries} · 补扣 ${result.adjustments}）'
      );
    } on FormatException catch (error) {
      _toast('恢复失败：${error.message}');
    } on WebDavException catch (error) {
      _toast(error.message);
    } catch (error) {
      _toast('恢复失败，已回滚：$error');
    } finally {
      _setBusy(false);
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    showAppSnackBar(context, message);
  }

  void _setBusy(bool busy, [String text = '处理中…']) {
    if (!mounted) return;
    setState(() {
      _busy = busy;
      _busyText = text;
    });
  }

  /// 分享面板在 iPad 上需要锚点，否则会崩。
  Rect? _shareOrigin() {
    final RenderBox? box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  Future<void> _exportJson() async {
    _setBusy(true, '正在打包 JSON 备份…');
    try {
      final BackupFile backup = await exportBackupJson(
        ref.read(appDatabaseProvider),
      );
      await shareBackupFile(
        backup.file,
        subject: '极简记工时备份（${backup.recordCount} 条记录）',
        origin: _shareOrigin(),
      );
      _toast('备份已生成：${backup.file.path.split('/').last}');
    } catch (error) {
      _toast('导出失败：$error');
    } finally {
      _setBusy(false);
    }
  }

  Future<void> _exportCsv() async {
    _setBusy(true, '正在生成 CSV 表格…');
    try {
      final BackupFile backup = await exportRecordsCsv(
        ref.read(appDatabaseProvider),
      );
      await shareBackupFile(
        backup.file,
        subject: '极简记工时流水（${backup.recordCount} 条）',
        origin: _shareOrigin(),
      );
      _toast('CSV 已生成：${backup.file.path.split('/').last}');
    } catch (error) {
      _toast('导出失败：$error');
    } finally {
      _setBusy(false);
    }
  }

  Future<void> _import() async {
    const XTypeGroup jsonGroup = XTypeGroup(
      label: 'JSON 备份',
      extensions: <String>['json'],
      mimeTypes: <String>['application/json'],
      uniformTypeIdentifiers: <String>['public.json'],
    );
    final XFile? picked = await openFile(
      acceptedTypeGroups: <XTypeGroup>[jsonGroup],
    );
    if (picked == null) return;

    final String fileName = picked.name;
    // 双保险：选择器之外再校验一次后缀，CSV 永远不放行
    if (!fileName.toLowerCase().endsWith('.json')) {
      _toast('只支持导入 .json 备份文件');
      return;
    }

    final String jsonText;
    try {
      jsonText = await picked.readAsString();
    } catch (error) {
      _toast('文件读取失败：$error');
      return;
    }

    if (!mounted) return;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('导入备份'),
        content: const Text(
          '将与本机数据合并：本机已有记录保留，'
          '备份里的薪水、工时、补扣按内容去重后补进来。\n\n'
          '整个过程在一个事务里，失败会整体回滚。',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('开始导入'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    _setBusy(true, '正在导入并重建关联…');
    try {
      final ImportResult result = await importBackupJson(
        ref.read(appDatabaseProvider),
        fileName: fileName,
        jsonText: jsonText,
      );

      // 通知全局刷新：主题重新读库，其余列表靠 Drift 流自动更新
      ref.invalidate(salaryListProvider);
      ref.invalidate(appThemeProvider);

      _toast(
        '成功导入 ${result.total} 条记录'
        '（薪水 ${result.salaries} · 工时 ${result.timeEntries} · 补扣 ${result.adjustments}）'
        '${result.skipped == 0 ? '' : '，跳过 ${result.skipped} 条已存在记录'}',
      );
    } on FormatException catch (error) {
      _toast('导入失败：${error.message}');
    } catch (error) {
      _toast('导入失败，已回滚：$error');
    } finally {
      _setBusy(false);
    }
  }

  Future<void> _pickExportFormat() async {
    final _ExportFormat? format = await showModalBottomSheet<_ExportFormat>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) => SafeArea(
        top: false,
        child: Container(
          margin: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(sheetContext).cardColor,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(Icons.inventory_2_outlined),
                title: const Text('JSON 全量备份'),
                subtitle: const Text('薪水 / 工时 / 补扣 / 项目 / 主题色，可再次导入'),
                onTap: () => Navigator.of(sheetContext).pop(_ExportFormat.json),
              ),
              ListTile(
                leading: const Icon(Icons.table_chart_outlined),
                title: const Text('CSV 工时表格'),
                subtitle: const Text('只导出工时流水，方便 Excel 查看，不可导入'),
                onTap: () => Navigator.of(sheetContext).pop(_ExportFormat.csv),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (format == null) return;
    if (format == _ExportFormat.json) {
      await _exportJson();
    } else {
      await _exportCsv();
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      backgroundColor: AppTheme.canvas,
      appBar: AppBar(
        title: const Text('数据管理'),
        // 与页面同色，避免滚动时出现色带；前景色走 AppBarTheme 的深色
        backgroundColor: AppTheme.canvas,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppTheme.titleColor,
        elevation: 0,
      ),
      body: Stack(
        children: <Widget>[
          ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
            children: <Widget>[
              GlassCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(Icons.shield_outlined, size: 20, color: primary),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        '所有数据都只存在这台手机上。建议定期导出一份 JSON 备份，'
                        '换机或误删时可以用它恢复。',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.6,
                          color: AppTheme.subtitleColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              GlassCard(
                onTap: _busy ? null : _openWebDavSettings,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Row(
                  children: <Widget>[
                    Icon(Icons.cloud_outlined, size: 20, color: primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text(
                            '云备份设置',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.titleColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            !_webdavLoaded
                                ? '正在读取配置…'
                                : _webdav == null
                                ? '未配置，点击连接 WebDAV 网盘'
                                : '已连接 ${_webdav!.host}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppTheme.subtitleColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right,
                      size: 18,
                      color: AppTheme.subtitleColor,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: FilledButton.tonalIcon(
                        onPressed: _busy ? null : _uploadToCloud,
                        icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                        label: const Text(
                          '上传到云端',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: OutlinedButton.icon(
                        onPressed: _busy ? null : _restoreFromCloud,
                        icon: const Icon(
                          Icons.cloud_download_outlined,
                          size: 18,
                        ),
                        label: const Text(
                          '从云端恢复',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: primary,
                          side: BorderSide(
                            color: primary.withValues(alpha: 0.45),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              AppTheme.radiusButton,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 56,
                child: FilledButton.icon(
                  onPressed: _busy ? null : _pickExportFormat,
                  icon: const Icon(Icons.ios_share, size: 20),
                  label: const Text(
                    '导出数据',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 56,
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _import,
                  icon: const Icon(Icons.file_download_outlined, size: 20),
                  label: const Text(
                    '导入数据',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: primary,
                    side: BorderSide(color: primary.withValues(alpha: 0.45)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        AppTheme.radiusButton,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              const Text(
                '说明',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.titleColor,
                ),
              ),
              const SizedBox(height: 8),
              const GlassCard(
                child: Column(
                  children: <Widget>[
                    _Bullet('JSON 备份包含：薪水、工时、补扣、项目、主题色。'),
                    _Bullet('导入只支持 JSON；CSV 只是表格，无法恢复外键关系。'),
                    _Bullet('恢复是合并模式：本机记录保留，备份内容按「同一天 + 同薪水 + 同时长 + 同金额」去重。'),
                    _Bullet('任何一条数据出错，整次导入会回滚，不会出现半份数据。'),
                  ],
                ),
              ),
            ],
          ),
          if (_busy)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black.withValues(alpha: 0.25),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 20,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.6,
                            color: primary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          _busyText,
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppTheme.titleColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

enum _ExportFormat { json, csv }

class _Bullet extends StatelessWidget {
  const _Bullet(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.only(top: 6, right: 8),
            child: SizedBox(
              width: 5,
              height: 5,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppTheme.subtitleColor,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.6,
                color: AppTheme.subtitleColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
