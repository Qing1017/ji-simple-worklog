import 'dart:io';
void main() {
  final f = File('lib/providers/worklog_providers.dart');
  var s = f.readAsStringSync();
  s = s.replaceFirst(
    '      Ref ref,\n      DateTime month,\n    ) {\n      return ref\n          .watch(appDatabaseProvider)\n          .watchAdjustmentsBetween(start, nextMonthStart(start));',
    '      Ref ref,\n      DateTime month,\n    ) {\n      final DateTime start = monthStart(month);\n      return ref\n          .watch(appDatabaseProvider)\n          .watchAdjustmentsBetween(start, nextMonthStart(start));',
  );
  f.writeAsStringSync(s);
}
