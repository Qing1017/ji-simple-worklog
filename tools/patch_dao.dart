import 'dart:io';

void main() {
  final file = File('lib/data/database/app_daos.dart');
  var src = file.readAsStringSync().replaceAll('\r\n', '\n');

  const insertOld = '''  Future<int> insertEntry({
    required int salaryId,
    required DateTime date,
    required int durationMinutes,
    required double amount,
    String? note,
    int? projectId,
  }) {''';
  const insertNew = '''  Future<int> insertEntry({
    required int salaryId,
    required DateTime date,
    required int durationMinutes,
    required double amount,
    String? note,
    int? projectId,
    bool isSettled = false,
  }) {''';

  const updateOld = '''  Future<void> updateEntryRow({
    required TimeEntry origin,
    required int salaryId,
    required DateTime date,
    required int durationMinutes,
    required double amount,
    String? note,
  }) {''';
  const updateNew = '''  Future<void> updateEntryRow({
    required TimeEntry origin,
    required int salaryId,
    required DateTime date,
    required int durationMinutes,
    required double amount,
    String? note,
    bool isSettled = false,
  }) {''';

  if (!src.contains(insertOld) || !src.contains(updateOld)) {
    stderr.writeln('anchor missing: insert=${src.contains(insertOld)} update=${src.contains(updateOld)}');
    exit(1);
  }
  src = src.replaceFirst(insertOld, insertNew);
  src = src.replaceFirst(updateOld, updateNew);
  file.writeAsStringSync(src);
  stdout.writeln('dao signatures patched');
}
