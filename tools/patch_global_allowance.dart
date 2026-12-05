import 'dart:io';

void main() {
  final File file = File('lib/data/database/app_daos.dart');
  final String source = file.readAsStringSync();
  const String anchor =
      '  Stream<List<AllowanceDeduction>> watchAllAdjustments() {';
  const String addition = '''  /// 全量「未隐藏」补扣：补扣管理页是全局视图，不按月过滤。
  Stream<List<AllowanceDeduction>> watchVisibleAdjustments() {
    final q = select(allowanceDeductions)
      ..where((t) => t.isHidden.equals(false))
      ..orderBy(<OrderClauseGenerator<\$AllowanceDeductionsTable>>[
        (t) => OrderingTerm(expression: t.date, mode: OrderingMode.desc),
        (t) => OrderingTerm(expression: t.id, mode: OrderingMode.desc),
      ]);
    return q.watch();
  }

''';
  if (source.contains('watchVisibleAdjustments()')) {
    stdout.writeln('already patched');
    return;
  }
  if (!source.contains(anchor)) {
    stderr.writeln('anchor not found');
    exitCode = 1;
    return;
  }
  file.writeAsStringSync(source.replaceFirst(anchor, addition + anchor));
  stdout.writeln('patched');
}