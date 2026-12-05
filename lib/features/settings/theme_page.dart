import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/app_theme_provider.dart';
import '../../providers/calendar_block_colors_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_snack_bar.dart';
import '../../widgets/glass_card.dart';
import 'theme_color_picker.dart';

/// 「主题」页：主题色 + 日历双色块配色。
class ThemePage extends ConsumerStatefulWidget {
  const ThemePage({super.key});

  @override
  ConsumerState<ThemePage> createState() => _ThemePageState();
}

class _ThemePageState extends ConsumerState<ThemePage> {
  void _pickColor() {
    final Color current =
        ref.read(appThemeProvider).valueOrNull?.themeColor ??
        AppTheme.defaultSeed;
    showThemeColorPicker(context, ref, current);
  }

  CalendarBlockColors get _blocks =>
      ref.watch(calendarBlockColorsProvider).valueOrNull ??
      const CalendarBlockColors();

  Future<void> _pickTimeColor() async {
    final Color? picked = await pickColor(
      context,
      _blocks.effectiveTimeColor,
      title: '选择工时色块颜色',
    );
    if (picked == null || !mounted) return;
    await ref.read(calendarBlockColorsProvider.notifier).setTimeColor(picked);
    if (!mounted) return;
    showAppSnackBar(context, '工时色块已更新为 ' + AppTheme.hexOf(picked));
  }

  Future<void> _pickAmountColor() async {
    final Color? picked = await pickColor(
      context,
      _blocks.amountColor ?? Theme.of(context).colorScheme.primary,
      title: '选择金额色块颜色',
    );
    if (picked == null || !mounted) return;
    await ref.read(calendarBlockColorsProvider.notifier).setAmountColor(picked);
    if (!mounted) return;
    showAppSnackBar(context, '金额色块已更新为 ' + AppTheme.hexOf(picked));
  }

  Future<void> _resetBlockColors() async {
    await ref.read(calendarBlockColorsProvider.notifier).reset();
    if (!mounted) return;
    showAppSnackBar(context, '已恢复默认色块颜色');
  }

  @override
  Widget build(BuildContext context) {
    final AppThemeState? theme = ref.watch(appThemeProvider).valueOrNull;
    final Color current = theme?.themeColor ?? AppTheme.defaultSeed;

    return Scaffold(
      backgroundColor: AppTheme.canvas,
      appBar: AppBar(
        backgroundColor: AppTheme.canvas,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppTheme.titleColor,
        elevation: 0,
        title: const Text('主题'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: <Widget>[
          const _SectionTitle('颜色'),
          const SizedBox(height: 8),
          GlassCard(
            padding: EdgeInsets.zero,
            onTap: _pickColor,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: current,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.black.withValues(alpha: 0.08),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          '主题色',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.titleColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${theme?.themeColorHex ?? AppTheme.hexOf(AppTheme.defaultSeed)} · 点击取色',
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
          const SizedBox(height: 18),
          const _SectionTitle('日历色块'),
          const SizedBox(height: 8),
          GlassCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: <Widget>[
                _BlockColorRow(
                  label: '工时色块',
                  subtitle: _blocks.timeColor == null
                      ? '默认蓝 · 点击修改'
                      : '${AppTheme.hexOf(_blocks.effectiveTimeColor)} · 点击修改',
                  color: _blocks.effectiveTimeColor,
                  onTap: _pickTimeColor,
                ),
                const Divider(
                  height: 1,
                  thickness: 0.6,
                  color: AppTheme.dividerColor,
                ),
                _BlockColorRow(
                  label: '金额色块',
                  subtitle: _blocks.amountColor == null
                      ? '跟随主题色 · 点击修改'
                      : '${AppTheme.hexOf(_blocks.amountColor!)} · 点击修改',
                  color: _blocks.amountColor ?? current,
                  onTap: _pickAmountColor,
                ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _resetBlockColors,
              child: const Text('恢复默认色块'),
            ),
          ),
        ],
      ),
    );
  }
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

class _BlockColorRow extends StatelessWidget {
  const _BlockColorRow({
    required this.label,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: <Widget>[
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: Colors.black.withValues(alpha: 0.08)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.titleColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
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
    );
  }
}