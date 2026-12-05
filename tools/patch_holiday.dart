import 'dart:io';

void patch(String path, String oldText, String newText, String desc) {
  final File f = File(path);
  String s = f.readAsStringSync().replaceAll('\r\n', '\n');
  if (!s.contains(oldText)) {
    stderr.writeln('MISS $desc');
    exitCode = 1;
    return;
  }
  s = s.replaceFirst(oldText, newText);
  f.writeAsStringSync(s);
  stdout.writeln('OK $desc');
}

void main() {
  const String path =
      'lib/features/worklog/widgets/work_calendar.dart';
  patch(path, "import '../../../core/date_x.dart';",
      "import '../../../core/china_holidays.dart';\nimport '../../../core/date_x.dart';", 'import');
  patch(
    path,
    '    final bool hasData = dayLog != null;',
    '    final bool hasData = dayLog != null;\n    final ChinaHoliday? holiday = chinaHolidayOf(date);',
    'holiday lookup',
  );
  patch(
    path,
    '''                  Text(
                    lunarLabel(date),
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    style: const TextStyle(
                      fontSize: 9,
                      height: 1.2,
                      color: AppTheme.subtitleColor,
                      shadows: <Shadow>[
                        Shadow(color: Color(0xE6FFFFFF), blurRadius: 3),
                      ],
                    ),
                  ),''',
    '''                  Text(
                    holiday?.name ?? lunarLabel(date),
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    style: TextStyle(
                      fontSize: 9,
                      height: 1.2,
                      fontWeight: holiday == null
                          ? FontWeight.w400
                          : FontWeight.w600,
                      color: holiday == null
                          ? AppTheme.subtitleColor
                          : AppTheme.danger,
                      shadows: const <Shadow>[
                        Shadow(color: Color(0xE6FFFFFF), blurRadius: 3),
                      ],
                    ),
                  ),''',
    'holiday label',
  );
}