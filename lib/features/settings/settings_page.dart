import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/app_theme_provider.dart';
import '../../providers/holiday_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_snack_bar.dart';
import '../../widgets/glass_card.dart';
import 'data_management_page.dart';
import 'theme_page.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppThemeState? theme = ref.watch(appThemeProvider).valueOrNull;
    final Color current = theme?.themeColor ?? AppTheme.defaultSeed;
    final Color primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('我的')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
        children: <Widget>[
          const _SectionTitle('主题'),
          const SizedBox(height: 8),
          GlassCard(
            padding: EdgeInsets.zero,
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ThemePage())),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          '主题',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.titleColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${theme?.themeColorHex ?? AppTheme.hexOf(AppTheme.defaultSeed)} · 颜色与日历背景',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.subtitleColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: current,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.black.withValues(alpha: 0.08),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: AppTheme.subtitleColor,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          const _SectionTitle('数据'),
          const SizedBox(height: 8),
          GlassCard(
            padding: EdgeInsets.zero,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const DataManagementPage(),
              ),
            ),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              child: Row(
                children: <Widget>[
                  Icon(
                    Icons.folder_copy_outlined,
                    size: 20,
                    color: AppTheme.subtitleColor,
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '数据管理',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.titleColor,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          '导出备份、导入恢复',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.subtitleColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: AppTheme.subtitleColor,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          GlassCard(
            padding: EdgeInsets.zero,
            onTap: () async {
              final bool ok = await ref
                  .read(holidayDataProvider.notifier)
                  .refreshNow();
              if (!context.mounted) return;
              showAppSnackBar(
                context,
                ok ? '节假日数据已更新' : '更新失败，已保留本地数据',
              );
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              child: Row(
                children: <Widget>[
                  const Icon(
                    Icons.event_available_outlined,
                    size: 20,
                    color: AppTheme.subtitleColor,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          '节假日数据',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.titleColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _holidaySubtitle(ref.watch(holidayDataProvider)),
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
                    size: 20,
                    color: AppTheme.subtitleColor,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _holidaySubtitle(AsyncValue<HolidaySnapshot> value) {
  final DateTime? updatedAt = value.valueOrNull?.updatedAt;
  if (updatedAt == null) return '内置数据 · 点击检查更新';
  final String day = updatedAt.toIso8601String().substring(0, 10);
  return '更新于 $day · 点击检查更新';
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: AppTheme.titleColor,
      ),
    );
  }
}
