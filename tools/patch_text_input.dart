import 'dart:io';

void patch(String path, List<(String, String)> rules) {
  final File file = File(path);
  String source = file.readAsStringSync();
  for (final (String from, String to) in rules) {
    if (!source.contains(from)) {
      stderr.writeln('MISS [$path]: $from');
      continue;
    }
    source = source.replaceAll(from, to);
  }
  file.writeAsStringSync(source);
  stdout.writeln('patched $path');
}

void main() {
  patch('lib/features/salary/salary_add_page.dart', <(String, String)>[
    (
      "import '../../core/money.dart';",
      "import '../../core/money.dart';\nimport '../../core/text_input.dart';",
    ),
    (
      '      inputFormatters: inputFormatters,',
      '      inputFormatters: inputFormatters ?? plainTextFormatters,',
    ),
    ('final String name = _name.text.trim();', 'final String name = cleanUserText(_name.text);'),
    ('name: _name.text.trim(),', 'name: cleanUserText(_name.text),'),
  ]);

  patch('lib/features/allowance/allowance_editor_sheet.dart', <(String, String)>[
    (
      "import '../../core/enums.dart';",
      "import '../../core/enums.dart';\nimport '../../core/text_input.dart';",
    ),
    (
      '            TextField(\n              controller: _name,\n              maxLength: 50,',
      '            TextField(\n              controller: _name,\n              maxLength: 50,\n              textInputAction: TextInputAction.next,\n              inputFormatters: plainTextFormatters,',
    ),
    ('final String name = _name.text.trim();', 'final String name = cleanUserText(_name.text);'),
  ]);

  patch('lib/features/salary/salary_editor_sheet.dart', <(String, String)>[
    (
      "import '../../core/money.dart';",
      "import '../../core/money.dart';\nimport '../../core/text_input.dart';",
    ),
    (
      '            TextField(\n              controller: _name,\n              maxLength: 50,',
      '            TextField(\n              controller: _name,\n              maxLength: 50,\n              textInputAction: TextInputAction.next,\n              inputFormatters: plainTextFormatters,',
    ),
    ('final String name = _name.text.trim();', 'final String name = cleanUserText(_name.text);'),
  ]);

  patch('lib/features/worklog/widgets/project_picker_sheet.dart', <(String, String)>[
    (
      "import '../../../data/database/app_daos.dart';",
      "import '../../../core/text_input.dart';\nimport '../../../data/database/app_daos.dart';",
    ),
    (
      '          maxLength: 20,\n          decoration: const InputDecoration(hintText: \'例如：捷盟 / 自家装修\'),\n          onSubmitted: (String value) => Navigator.of(ctx).pop(value),',
      '          maxLength: 20,\n          textInputAction: TextInputAction.done,\n          inputFormatters: plainTextFormatters,\n          decoration: const InputDecoration(hintText: \'例如：捷盟 / 自家装修\'),',
    ),
    ('name.trim()', 'cleanUserText(name)'),
  ]);

  patch('lib/features/settings/webdav_settings_page.dart', <(String, String)>[
    (
      "import '../../data/backup/webdav_backup_service.dart';",
      "import '../../core/text_input.dart';\nimport '../../data/backup/webdav_backup_service.dart';",
    ),
    (
      '          textInputAction: textInputAction,',
      '          textInputAction: textInputAction,\n          inputFormatters: plainTextFormatters,',
    ),
    ('_url.text.trim()', 'cleanUserText(_url.text)'),
    ('_user.text.trim()', 'cleanUserText(_user.text)'),
  ]);
}