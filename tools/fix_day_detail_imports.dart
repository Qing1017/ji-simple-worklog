import 'dart:io';

void main() {
  final File file = File('lib/providers/worklog_providers.dart');
  String s = file.readAsStringSync();
  if (!s.contains("import '../domain/day_item.dart';")) {
    s = s.replaceFirst(
      "import '../data/database/app_database.dart';",
      "import '../data/database/app_database.dart';\nimport '../domain/day_item.dart';",
    );
  }
  s = s.replaceFirst(
    'final ProviderFamily<List<DayItem>, DateTime> dayDetailProvider =',
    'final AutoDisposeProviderFamily<List<DayItem>, DateTime> dayDetailProvider =',
  );
  file.writeAsStringSync(s);

  final File page = File('lib/features/worklog/work_log_page.dart');
  String p = page.readAsStringSync();
  if (!p.contains("import '../../domain/day_item.dart';")) {
    p = p.replaceFirst(
      "import '../../domain/day_log.dart';",
      "import '../../domain/day_item.dart';\nimport '../../domain/day_log.dart';",
    );
  }
  if (!p.contains("import '../../widgets/status_tag.dart';")) {
    p = p.replaceFirst(
      "import '../../widgets/glass_card.dart';",
      "import '../../widgets/glass_card.dart';\nimport '../../widgets/status_tag.dart';",
    );
  }
  page.writeAsStringSync(p);
  stdout.writeln('fixed imports');
}