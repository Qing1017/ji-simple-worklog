import 'dart:io';

void main() {
  final File f = File('lib/features/shell/glass_bottom_nav.dart');
  var s = f.readAsStringSync();
  s = s.replaceFirst(
    'filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),',
    'filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),',
  );
  s = s.replaceFirst(
    '                decoration: BoxDecoration(\n'
    '                  // ★ 极低透明度：只留 10% 白，不再有「白底胶囊」的感觉\n'
    '                  color: Colors.white.withValues(alpha: 0.82),\n'
    '                  borderRadius: shape,\n'
    '                  border: Border.all(\n'
    '                    color: Colors.white.withValues(alpha: 0.70),\n'
    '                    width: 1,\n'
    '                  ),\n'
    '                ),\n',
    '                decoration: BoxDecoration(\n'
    '                  // ★ 液态玻璃：极低白底 + 上亮下暗的微渐变，让背景透上来\n'
    '                  gradient: LinearGradient(\n'
    '                    begin: Alignment.topCenter,\n'
    '                    end: Alignment.bottomCenter,\n'
    '                    colors: <Color>[\n'
    '                      Colors.white.withValues(alpha: 0.18),\n'
    '                      Colors.white.withValues(alpha: 0.06),\n'
    '                    ],\n'
    '                  ),\n'
    '                  borderRadius: shape,\n'
    '                  border: Border.all(\n'
    '                    color: Colors.white.withValues(alpha: 0.55),\n'
    '                    width: 1,\n'
    '                  ),\n'
    '                ),\n',
  );
  f.writeAsStringSync(s);
  stdout.writeln('nav glass patched');
}
