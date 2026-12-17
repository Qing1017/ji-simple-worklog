import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'features/shell/home_shell.dart';
import 'features/startup/startup_transition.dart';
import 'providers/app_theme_provider.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 沉浸式：内容延伸到状态栏与导航栏之下，系统栏完全透明。
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemStatusBarContrastEnforced: false,
      systemNavigationBarContrastEnforced: false,
    ),
  );
  // 在 Flutter 首帧前把主题色、当前项目和首页数据预热好。
  // 等待期间原生启动画面保持显示（与下面的 StartupTransition 首帧视觉一致），
  // 因此不会出现“默认绿主题 → 用户主题色”和“空日历 → 数据弹出”的闪变。
  final ProviderContainer container = ProviderContainer();
  try {
    await container
        .read(startupWarmupProvider.future)
        .timeout(const Duration(milliseconds: 1200));
  } catch (_) {
    // 超时/失败也继续启动；StartupTransition 会兜底展示并在数据就绪后揭开。
  }
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const WorkLogApp(),
    ),
  );
}

class WorkLogApp extends ConsumerWidget {
  const WorkLogApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = ref.watch(themeDataProvider);
    final Color primary = theme.colorScheme.primary;

    // 状态栏图标颜色跟「顶部实际背景」走：
    // 画布（浅灰）与主色里更亮的一方决定——亮底配深色图标，暗底配白色图标。
    // 只按主色判断会在浅灰画布上出现「白图标隐身」，这里取两者最大值兜底。
    final bool darkIcons =
        math.max(
          AppTheme.canvas.computeLuminance(),
          primary.computeLuminance(),
        ) >
        0.5;

    final SystemUiOverlayStyle overlay = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: darkIcons ? Brightness.dark : Brightness.light,
      statusBarBrightness: darkIcons ? Brightness.light : Brightness.dark,
      // 导航栏同样透明，让底部玻璃胶囊真正「浮」在内容上。
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: darkIcons
          ? Brightness.dark
          : Brightness.light,
      systemNavigationBarDividerColor: Colors.transparent,
      // 关掉系统对比度遮罩，否则浅色背景上状态栏会出现一条深色渐变。
      systemStatusBarContrastEnforced: false,
      systemNavigationBarContrastEnforced: false,
    );
    SystemChrome.setSystemUIOverlayStyle(overlay);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlay,
      child: MaterialApp(
        title: '极简记工时',
        debugShowCheckedModeBanner: false,
        theme: theme,

        // 中文本地化：showDatePicker / showTimePicker / SnackBar 等 Material 组件
        // 全部使用中文，否则日期选择器会是英文。
        locale: const Locale('zh', 'CN'),
        supportedLocales: const <Locale>[
          Locale('zh', 'CN'),
          Locale('en', 'US'),
        ],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,

        home: const StartupTransition(child: HomeShell()),
      ),
    );
  }
}
