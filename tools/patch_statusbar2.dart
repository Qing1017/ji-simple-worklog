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
  const String page = 'lib/features/worklog/work_log_page.dart';

  sub(
    page,
    '''    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 134),''',
    '''    final double topInset = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: Colors.transparent,
      // 不用 SafeArea 裁掉顶部：列表通过 padding 让首屏从状态栏下方开始，
      // 滚动时内容会从状态栏后面自然穿过，而不是在状态栏底边被硬切一刀。
      body: Stack(
        children: <Widget>[
          ListView(
            padding: EdgeInsets.fromLTRB(16, topInset + 8, 16, 134),''',
    'list head',
  );

  sub(
    page,
    '''            _QuickClockSection(
              day: effectiveDay ?? _defaultEntryDate(),
              onClock: () =>
                  _openClockForm(effectiveDay ?? _defaultEntryDate()),
            ),
          ],
        ),
      ),
    );
  }
}''',
    '''            _QuickClockSection(
              day: effectiveDay ?? _defaultEntryDate(),
              onClock: () =>
                  _openClockForm(effectiveDay ?? _defaultEntryDate()),
            ),
          ],
          ),
          // 状态栏区域只加一层很淡的画布色渐隐（35% → 0），
          // 既能把滚动到状态栏后的深色卡片压淡一点、保证图标可读，
          // 又不会像纯色遮罩那样出现明显的色块边界。
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Container(
                height: topInset + 6,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      AppTheme.canvas.withValues(alpha: 0.35),
                      AppTheme.canvas.withValues(alpha: 0.0),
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
}''',
    'list tail',
  );
}