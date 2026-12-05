import 'dart:io';
void main() {
  final f = File('lib/features/allowance/allowance_page.dart');
  var s = f.readAsStringSync();
  const from = '              sliver: SliverList(\n                delegate: SliverChildListDelegate(rows),\n              ),\n          SliverPadding(';
  const to = '              sliver: SliverList(\n                delegate: SliverChildListDelegate(rows),\n              ),\n            ),\n          SliverPadding(';
  if (!s.contains(from)) {
    stderr.writeln('anchor missing');
    exit(1);
  }
  s = s.replaceFirst(from, to);
  f.writeAsStringSync(s);
  stdout.writeln('fixed');
}
