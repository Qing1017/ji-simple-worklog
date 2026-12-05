import 'dart:io';

void main() {
  final File file = File('lib/features/allowance/allowance_editor_sheet.dart');
  String s = file.readAsStringSync().replaceAll('\r\n', '\n');

  void mustReplace(String from, String to) {
    if (!s.contains(from)) {
      stderr.writeln('missing anchor: ${from.split('\n').first}');
      exit(1);
    }
    s = s.replaceFirst(from, to);
  }

  mustReplace(
    "import '../../core/enums.dart';",
    "import '../../core/enums.dart';\nimport '../../core/money.dart';",
  );

  mustReplace(
    r'''                        child: Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13),
                        ),''',
    r'''                        child: Text(
                          '${item.name} · ${formatMoney(item.amount)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13),
                        ),''',
  );

  mustReplace(
    r'''                        _name.text = item.name;
                        _name.selection =
                            TextSelection.collapsed(offset: _name.text.length);
                        _type = item.type;''',
    r'''                        _name.text = item.name;
                        _name.selection =
                            TextSelection.collapsed(offset: _name.text.length);
                        _amount.text = formatMoney(item.amount);
                        _amount.selection = TextSelection.collapsed(
                          offset: _amount.text.length,
                        );
                        _type = item.type;''',
  );

  mustReplace(
    'items.add(_RecentAllowance(name: name, type: item.type));',
    'items.add(\n        _RecentAllowance(\n          name: name,\n          type: item.type,\n          amount: item.amount,\n        ),\n      );',
  );

  mustReplace(
    r'''class _RecentAllowance {
  const _RecentAllowance({required this.name, required this.type});

  final String name;
  final AdjustmentType type;
}''',
    r'''class _RecentAllowance {
  const _RecentAllowance({
    required this.name,
    required this.type,
    required this.amount,
  });

  final String name;
  final AdjustmentType type;
  final double amount;
}''',
  );

  file.writeAsStringSync(s);
  stdout.writeln('recent items now carry amount');
}