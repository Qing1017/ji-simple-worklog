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
  const String cal = 'lib/features/worklog/widgets/work_calendar.dart';

  patch(cal, "import '../../../core/lunar_x.dart';",
      "import '../../../core/calendar_label.dart';", 'import swap');
  patch(
    cal,
    '''                const Spacer(),
                if (isToday)
                  Text(
                    '今天',
                    style: TextStyle(
                      fontSize: 9,
                      height: 1.2,
                      color: primary,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                else if (inMonth)
                  Text(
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
    '''                const Spacer(),
                if (isToday)
                  Text(
                    '今天',
                    style: TextStyle(
                      fontSize: 9,
                      height: 1.2,
                      color: primary,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                else if (inMonth)
                  _cornerText(calendarCornerLabel(date, holiday), primary),''',
    'corner block',
  );

  patch(
    cal,
    'class _DayCell extends StatelessWidget {',
    '''Widget _cornerText(CalendarCornerLabel label, Color primary) {
  final Color color = switch (label.kind) {
    CalendarLabelKind.festival || CalendarLabelKind.workday => AppTheme.danger,
    CalendarLabelKind.solarTerm => primary,
    CalendarLabelKind.lunar => AppTheme.subtitleColor,
  };
  return Text(
    label.text,
    maxLines: 1,
    overflow: TextOverflow.clip,
    style: TextStyle(
      fontSize: 9,
      height: 1.2,
      fontWeight: label.isHighlighted ? FontWeight.w600 : FontWeight.w400,
      color: color,
      shadows: const <Shadow>[
        Shadow(color: Color(0xE6FFFFFF), blurRadius: 3),
      ],
    ),
  );
}

class _DayCell extends StatelessWidget {''',
    'corner widget',
  );
}