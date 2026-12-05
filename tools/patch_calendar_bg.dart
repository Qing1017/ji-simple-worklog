import 'dart:io';

void main() {
  final File file = File('lib/features/worklog/work_log_page.dart');
  String source = file.readAsStringSync();
  final String nl = source.contains('\r\n') ? '\r\n' : '\n';

  String s = source.replaceAll('\r\n', '\n');

  const String oldBlock = '''              child: GlassCard(
                padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
                child: WorkCalendar(''';
  const String newBlock = '''              child: _CalendarCard(
                imagePath: ref.watch(calendarBackgroundImageProvider),
                opacity: ref.watch(calendarBackgroundOpacityProvider),
                child: WorkCalendar(''';

  if (!s.contains(oldBlock)) {
    stderr.writeln('calendar block not found');
    exit(1);
  }
  s = s.replaceFirst(oldBlock, newBlock);

  const String importAnchor = "import '../../widgets/glass_card.dart';";
  if (!s.contains(importAnchor)) {
    stderr.writeln('import anchor not found');
    exit(1);
  }
  s = s.replaceFirst(
    importAnchor,
    "import 'dart:io';${nl}import 'dart:ui' as ui;$nl$nl${importAnchor}${nl}import '../../providers/calendar_background_provider.dart';",
  );

  if (!s.contains('class _CalendarCard')) {
    s = '$s${nl}${nl}/// 日历卡片：可选背景图 + 白蒙层保护，保证任何图片下文字都清晰。${nl}class _CalendarCard extends StatelessWidget {${nl}  const _CalendarCard({${nl}    required this.imagePath,${nl}    required this.opacity,${nl}    required this.child,${nl}  });${nl}${nl}  final String? imagePath;${nl}  final double opacity;${nl}  final Widget child;${nl}${nl}  @override${nl}  Widget build(BuildContext context) {${nl}    final double value = opacity.clamp(0.0, 1.0).toDouble();${nl}    // 图片越清晰白蒙层越淡，但最低保留 56% 白，深色日期文字对比度始终足够。${nl}    final double scrim = 0.90 - 0.34 * value;${nl}    final File? file = (imagePath == null || imagePath!.isEmpty)${nl}        ? null${nl}        : File(imagePath!);${nl}${nl}    return Container(${nl}      clipBehavior: Clip.antiAlias,${nl}      decoration: BoxDecoration(${nl}        color: Colors.white,${nl}        borderRadius: BorderRadius.circular(AppTheme.radiusCard),${nl}        boxShadow: <BoxShadow>[${nl}          BoxShadow(${nl}            color: Colors.black.withValues(alpha: 0.04),${nl}            blurRadius: 10,${nl}            offset: const Offset(0, 2),${nl}          ),${nl}        ],${nl}      ),${nl}      child: Stack(${nl}        children: <Widget>[${nl}          if (file != null)${nl}            Positioned.fill(${nl}              child: ImageFiltered(${nl}                imageFilter: ui.ImageFilter.blur(sigmaX: 7, sigmaY: 7),${nl}                child: Image.file(${nl}                  file,${nl}                  fit: BoxFit.cover,${nl}                  gaplessPlayback: true,${nl}                  errorBuilder: (_, _, _) => const SizedBox.shrink(),${nl}                ),${nl}              ),${nl}            ),${nl}          if (file != null)${nl}            Positioned.fill(${nl}              child: ColoredBox(${nl}                color: Colors.white.withValues(alpha: scrim),${nl}              ),${nl}            ),${nl}          Padding(${nl}            padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),${nl}            child: child,${nl}          ),${nl}        ],${nl}      ),${nl}    );${nl}  }${nl}}${nl}';
  }

  file.writeAsStringSync(s.replaceAll('\n', nl));
  stdout.writeln('patched work_log_page.dart');
}