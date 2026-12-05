import 'dart:io';

void patch(String path, String oldText, String newText, String desc) {
  final File f = File(path);
  String s = f.readAsStringSync().replaceAll('\r\n', '\n');
  if (!s.contains(oldText)) {
    stderr.writeln('MISS $desc');
    exitCode = 1;
    return;
  }
  s = s.replaceFirst(oldText, newText);
  f.writeAsStringSync(s);
  stdout.writeln('OK $desc');
}

void main() {
  patch(
    'lib/main.dart',
    'void main() {\n  WidgetsFlutterBinding.ensureInitialized();\n  runApp(const ProviderScope(child: WorkLogApp()));\n}',
    'void main() {\n  WidgetsFlutterBinding.ensureInitialized();\n'
    '  // 沉浸式：内容延伸到状态栏与导航栏之下，系统栏完全透明。\n'
    '  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);\n'
    '  SystemChrome.setSystemUIOverlayStyle(\n'
    '    const SystemUiOverlayStyle(\n'
    '      statusBarColor: Colors.transparent,\n'
    '      systemNavigationBarColor: Colors.transparent,\n'
    '      systemNavigationBarDividerColor: Colors.transparent,\n'
    '      systemStatusBarContrastEnforced: false,\n'
    '      systemNavigationBarContrastEnforced: false,\n'
    '    ),\n'
    '  );\n'
    '  runApp(const ProviderScope(child: WorkLogApp()));\n'
    '}',
    'main edge to edge',
  );

  patch(
    'lib/main.dart',
    '''    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: darkIcons ? Brightness.dark : Brightness.light,
        statusBarBrightness: darkIcons ? Brightness.light : Brightness.dark,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: darkIcons
            ? Brightness.dark
            : Brightness.light,
        systemNavigationBarDividerColor: Colors.transparent,
      ),''',
    '''    final SystemUiOverlayStyle overlay = SystemUiOverlayStyle(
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
      value: overlay,''',
    'overlay style',
  );

  patch(
    'lib/theme/app_theme.dart',
    '''      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,''',
    '''      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        // 内容滚到标题下时不染一层灰，避免状态栏区域出现「割裂」色带。
        scrolledUnderElevation: 0,''',
    'appbar scrolled under',
  );
}