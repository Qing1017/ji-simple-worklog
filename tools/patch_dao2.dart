import 'dart:io';

void main() {
  final file = File('lib/data/database/app_daos.dart');
  var src = file.readAsStringSync().replaceAll('\r\n', '\n');

  const insOld = '''        durationMinutes: durationMinutes,
        amount: amount,
        note: Value<String?>(note),
      ),
    );
  }

  /// 批量写入工时''';
  const insNew = '''        durationMinutes: durationMinutes,
        amount: amount,
        isSettled: Value<bool>(isSettled),
        note: Value<String?>(note),
      ),
    );
  }

  /// 批量写入工时''';

  const updOld = '''        durationMinutes: Value<int>(durationMinutes),
        amount: Value<double>(amount),
        note: Value<String?>(note),''';
  const updNew = '''        durationMinutes: Value<int>(durationMinutes),
        amount: Value<double>(amount),
        isSettled: Value<bool>(isSettled),
        note: Value<String?>(note),''';

  if (!src.contains(insOld) || !src.contains(updOld)) {
    stderr.writeln('anchor missing: ins=${src.contains(insOld)} upd=${src.contains(updOld)}');
    exit(1);
  }
  src = src.replaceFirst(insOld, insNew).replaceFirst(updOld, updNew);
  file.writeAsStringSync(src);
  stdout.writeln('dao bodies patched');
}
