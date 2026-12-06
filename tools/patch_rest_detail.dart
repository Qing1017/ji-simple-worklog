import 'dart:io';

void patch(String path, List<(String, String)> pairs) {
  final File f = File(path);
  String s = f.readAsStringSync().replaceAll('\r\n', '\n');
  for (final (String from, String to) in pairs) {
    if (!s.contains(from)) {
      print('MISS [$path] ${from.substring(0, 40)}');
      continue;
    }
    s = s.replaceFirst(from, to);
  }
  f.writeAsStringSync(s);
}

const String labelFrom = r'''    if (salary == null) {
      return '已删除的薪水 · ${entry.durationMinutes} 分钟';
    }''';

const String labelTo = r'''    if (entry.note?.trim() == '休息') return '休息';
    if (salary == null) {
      return '已删除的薪水 · ${entry.durationMinutes} 分钟';
    }''';

const String amountFrom = r'''            formatYuan(entry.amount),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: primary,
            ),''';

const String amountTo = r'''            entry.note?.trim() == '休息'
                ? '—'
                : formatYuan(entry.amount),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: entry.note?.trim() == '休息'
                  ? AppTheme.subtitleColor
                  : primary,
            ),''';

void main() {
  for (final String p in <String>[
    'lib/features/worklog/work_log_page.dart',
    'lib/features/worklog/widgets/day_detail_section.dart',
  ]) {
    patch(p, <(String, String)>[(labelFrom, labelTo), (amountFrom, amountTo)]);
  }
  print('done');
}
