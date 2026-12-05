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
  const String page = 'lib/features/allowance/allowance_page.dart';

  // 空态不再用 SliverFillRemaining 撑满整屏——它会把后面的「添加补贴/添加扣款」
  // 顶到视口底部之外，看起来就是按钮“贴在最下面/要滚动才看得到”。
  // 改成一段固定高度的提示，按钮紧跟其后。
  sub(
    page,
    '''          if (groups.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Text(
                  '暂无补贴或扣款记录',
                  style: TextStyle(
                    fontSize: 14,
                    color: AppTheme.subtitleColor,
                  ),
                ),
              ),
            )''',
    '''          if (groups.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 72, bottom: 16),
                child: Center(
                  child: Text(
                    '暂无补贴或扣款记录',
                    style: TextStyle(
                      fontSize: 14,
                      color: AppTheme.subtitleColor,
                    ),
                  ),
                ),
              ),
            )''',
    'empty state compact',
  );

  // 列表内容多时，按钮与底部导航之间再留一点呼吸，避免贴着导航。
  sub(
    page,
    "padding: const EdgeInsets.fromLTRB(16, 6, 16, 120),",
    "padding: const EdgeInsets.fromLTRB(16, 6, 16, 136),",
    'add row bottom gap',
  );
}