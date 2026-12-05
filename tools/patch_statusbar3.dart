import 'dart:io';

void sub(String path, String oldText, String newText, String desc) {
  final File f = File(path);
  String s = f.readAsStringSync().replaceAll('\r\n', '\n');
  if (!s.contains(oldText)) {
    stderr.writeln('MISS $desc');
    exitCode = 1;
    return;
  }
  f.writeAsStringSync(s.replaceFirst(oldText, newText));
  stdout.writeln('OK $desc');
}

void main() {
  const String theme = 'lib/theme/app_theme.dart';
  const String stats = 'lib/features/stats/stats_page.dart';

  sub(
    theme,
    "import 'package:flutter/material.dart';",
    "import 'package:flutter/material.dart';\nimport 'package:flutter/services.dart';",
    'theme import',
  );

  sub(
    theme,
    '''        // 内容滚到标题下时不染一层灰，避免状态栏区域出现「割裂」色带。
        scrolledUnderElevation: 0,
        centerTitle: true,''',
    '''        // 内容滚到标题下时不染一层灰，避免状态栏区域出现「割裂」色带。
        scrolledUnderElevation: 0,
        // AppBar 背景透明时，Flutter 默认按“深色背景”推断状态栏图标为白色，
        // 在本 App 的浅灰画布上等于看不见。这里固定为深色图标 + 透明栏。
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
          systemStatusBarContrastEnforced: false,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness: Brightness.dark,
          systemNavigationBarContrastEnforced: false,
        ),
        centerTitle: true,''',
    'appbar overlay',
  );

  sub(
    stats,
    '''      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 134),''',
    '''      // 与首页一致：不用 SafeArea 在状态栏底边裁切，
      // 而是用 padding 让首屏从状态栏下方开始、滚动时从状态栏后面穿过。
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          MediaQuery.paddingOf(context).top + 10,
          16,
          134,
        ),''',
    'stats body head',
  );

  sub(
    stats,
    '''          ],
        ),
      ),
    );
  }

  void _switchPeriod''',
    '''          ],
        ),
    );
  }

  void _switchPeriod''',
    'stats body tail',
  );
}