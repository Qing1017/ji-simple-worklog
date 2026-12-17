import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_lens_navbar/liquid_glass_lens_navbar.dart';

import '../../data/backup/auto_backup.dart';
import '../../data/database/app_database.dart';
import '../../providers/holiday_providers.dart';
import '../../providers/nav_provider.dart';
import '../../theme/app_theme.dart';
import '../allowance/allowance_page.dart';
import '../salary/salary_page.dart';
import '../settings/settings_page.dart';
import '../stats/stats_page.dart';
import '../worklog/work_log_page.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell>
    with WidgetsBindingObserver {
  /// 导航栏五项：图标沿用原有语义，选中态换实心图标。
  static const List<LiquidGlassNavItem> _navItems = <LiquidGlassNavItem>[
    LiquidGlassNavItem(
      label: '工时',
      icon: Icons.grid_view_outlined,
      selectedIcon: Icons.grid_view_rounded,
    ),
    LiquidGlassNavItem(
      label: '统计',
      icon: Icons.bar_chart_outlined,
      selectedIcon: Icons.bar_chart_rounded,
    ),
    LiquidGlassNavItem(
      label: '薪水',
      icon: Icons.currency_yen_outlined,
      selectedIcon: Icons.currency_yen_rounded,
    ),
    LiquidGlassNavItem(
      label: '补扣',
      icon: Icons.workspace_premium_outlined,
      selectedIcon: Icons.workspace_premium_rounded,
    ),
    LiquidGlassNavItem(
      label: '我的',
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings_rounded,
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AutoBackup.runIfDue(ref.read(appDatabaseProvider));
      ref.read(holidayDataProvider.notifier).ensureFresh();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      AutoBackup.runIfDue(ref.read(appDatabaseProvider));
      ref.read(holidayDataProvider.notifier).ensureFresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final int index = ref.watch(navIndexProvider);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Size screen = MediaQuery.sizeOf(context);
    final double safeBottom = MediaQuery.viewPaddingOf(context).bottom;
    // 手机竖屏（iPhone 18 Pro / Pro Max、iQOO 12）保持整屏宽度减去两侧留白；
    // 横屏或大屏时限制最大宽度并居中，避免五个 Tab 被拉得过散。
    final double navWidth = screen.width > 480 ? 480 : screen.width;
    // 液态玻璃导航栏的配色全部由当前主题派生（跟随设置里的主题色）。
    final LiquidGlassStyle glassStyle = LiquidGlassStyle(
      tint: scheme.surface,
      indicatorColor: scheme.primary.withValues(alpha: 0.16),
      selectedItemColor: scheme.primary,
      unselectedItemColor: scheme.onSurface.withValues(alpha: 0.78),
      borderHighlight: scheme.surface.withValues(alpha: 0.78),
      borderShadow: scheme.onSurface.withValues(alpha: 0.08),
      shadowColor: scheme.shadow.withValues(alpha: 0.10),
      blurSigma: 20,
      saturation: 1.8,
    );

    return Scaffold(
      // 背景图只在工时首页的日历卡片里出现；
      // 其余页面统一回到浅灰白画布，保证信息可读。
      backgroundColor: AppTheme.canvas,
      // 不占用 bottomNavigationBar，页面内容可以铺到屏幕底部
      extendBody: true,
      body: Stack(
        children: <Widget>[
          IndexedStack(
            index: index,
            children: const <Widget>[
              WorkLogPage(),
              StatsPage(),
              SalaryPage(),
              AllowancePage(),
              SettingsPage(),
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            // Scaffold 会给 body 调整 padding，这里用屏幕真实安全区还原，
            // 让导航栏自己按系统手势条/Home Indicator 定位。
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(
                padding: MediaQuery.paddingOf(context)
                    .copyWith(bottom: safeBottom),
                // iPhone 大字号模式下导航文字不随系统无限放大，避免撑爆 58 高的玻璃条。
                textScaler: MediaQuery.textScalerOf(context)
                    .clamp(minScaleFactor: 0.8, maxScaleFactor: 1.15),
              ),
              child: Center(
                child: SizedBox(
                  width: navWidth,
                  child: LiquidGlassNavBar(
                    currentIndex: index,
                    onTap: (int value) =>
                        ref.read(navIndexProvider.notifier).state = value,
                    items: _navItems,
                    style: glassStyle,
                    height: 58,
                    margin: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                    iconSize: 21,
                    labelStyle: const TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.1,
                    ),
                    appearance: LiquidGlassAppearance.clear,
                    backgroundOpacity: 0.36,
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
