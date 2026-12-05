import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
import 'glass_bottom_nav.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell>
    with WidgetsBindingObserver {
  static const double _navHorizontal = 20;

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
    final double safeBottom = MediaQuery.viewPaddingOf(context).bottom;
    // 悬浮胶囊离屏幕底部的距离：至少 20，避开 iOS 小白条 / 手势条
    final double bottom = safeBottom + 14 < 20 ? 20 : safeBottom + 14;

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
            left: _navHorizontal,
            right: _navHorizontal,
            bottom: bottom,
            child: GlassBottomNav(
              index: index,
              onTap: (int value) =>
                  ref.read(navIndexProvider.notifier).state = value,
            ),
          ),
        ],
      ),
    );
  }
}
