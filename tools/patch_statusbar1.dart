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

  // 1) 去掉顶部 SafeArea 裁剪，让内容能滚到状态栏下面。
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
      body: Stack(
        children: <Widget>[
          // 整页铺满屏幕，列表用 padding 让首屏内容从安全区下方开始；
          // 滚动时内容会从状态栏后面穿过去，不再在状态栏底边被硬切一刀。
          ListView(
            padding: EdgeInsets.fromLTRB(16, topInset + 8, 16, 134),''',
    'list top inset',
  );

  // 2) ListView 之后补上状态栏渐变遮罩与收尾括号。
  sub(
    page,
    '''              onPickProject: () => showProjectPickerSheet(context),
            ),''',
    '''              onPickProject: () => showProjectPickerSheet(context),
            ),''',
    'noop anchor',
  );
}