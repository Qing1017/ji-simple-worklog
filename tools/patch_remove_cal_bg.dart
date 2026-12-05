import 'dart:io';

void main() {
  const String page = 'lib/features/worklog/work_log_page.dart';
  final File f = File(page);
  String s = f.readAsStringSync().replaceAll('\r\n', '\n');

  // 1) 使用点：_CalendarCard 换回 GlassCard
  const String usageOld = '''              child: _CalendarCard(
                imagePath: ref.watch(calendarBackgroundImageProvider),
                opacity: ref.watch(calendarBackgroundOpacityProvider),
                child: WorkCalendar(''';
  const String usageNew = '''              child: GlassCard(
                padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
                child: WorkCalendar(''';
  if (!s.contains(usageOld)) {
    stderr.writeln('MISS usage');
    exitCode = 1;
    return;
  }
  s = s.replaceFirst(usageOld, usageNew);

  // 2) 删除 _CalendarCard 类（到文件末尾）
  final int start = s.indexOf(
    '\n/// 日历卡片：可选背景图 + 白蒙层保护，保证任何图片下文字都清晰。',
  );
  if (start < 0) {
    stderr.writeln('MISS class');
    exitCode = 1;
    return;
  }
  s = s.substring(0, start) + '\n';

  // 3) 删除不再使用的 import
  for (final String line in <String>[
    "import 'dart:io';\n",
    "import 'dart:ui' as ui;\n",
    "import '../../providers/calendar_background_provider.dart';\n",
  ]) {
    s = s.replaceFirst(line, '');
  }

  f.writeAsStringSync(s);
  stdout.writeln('OK work_log_page');
}