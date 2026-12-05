import 'dart:io';

void main() {
  final File f = File('lib/features/settings/theme_page.dart');
  String s = f.readAsStringSync().replaceAll('\r\n', '\n');
  const String anchor = '  void _pickColor() {';
  if (!s.contains(anchor)) {
    stderr.writeln('anchor missing');
    exit(1);
  }
  const String methods = r'''  CalendarBlockColors get _blocks =>
      ref.watch(calendarBlockColorsProvider).valueOrNull ??
      const CalendarBlockColors();

  Future<void> _pickTimeColor() async {
    final Color? picked = await pickColor(
      context,
      _blocks.effectiveTimeColor,
      title: '选择工时色块颜色',
    );
    if (picked == null || !mounted) return;
    await ref.read(calendarBlockColorsProvider.notifier).setTimeColor(picked);
    if (!mounted) return;
    showAppSnackBar(context, '工时色块已更新为 ' + AppTheme.hexOf(picked));
  }

  Future<void> _pickAmountColor() async {
    final Color? picked = await pickColor(
      context,
      _blocks.amountColor ?? Theme.of(context).colorScheme.primary,
      title: '选择金额色块颜色',
    );
    if (picked == null || !mounted) return;
    await ref.read(calendarBlockColorsProvider.notifier).setAmountColor(picked);
    if (!mounted) return;
    showAppSnackBar(context, '金额色块已更新为 ' + AppTheme.hexOf(picked));
  }

  Future<void> _resetBlockColors() async {
    await ref.read(calendarBlockColorsProvider.notifier).reset();
    if (!mounted) return;
    showAppSnackBar(context, '已恢复默认色块颜色');
  }

''';
  s = s.replaceFirst(anchor, methods + anchor);
  if (!s.contains("widgets/app_snack_bar.dart")) {
    s = s.replaceFirst(
      "import '../../widgets/glass_card.dart';",
      "import '../../widgets/app_snack_bar.dart';\nimport '../../widgets/glass_card.dart';",
    );
  }
  f.writeAsStringSync(s);
  stdout.writeln('ok, size=${s.length}');
}