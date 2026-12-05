import 'dart:io';

String read(String path) =>
    File(path).readAsStringSync().replaceAll('\r\n', '\n');

void write(String path, String s) => File(path).writeAsStringSync(s);

void sub(String path, String oldText, String newText, String desc) {
  String s = read(path);
  if (!s.contains(oldText)) {
    stderr.writeln('MISS $desc');
    exitCode = 1;
    return;
  }
  s = s.replaceFirst(oldText, newText);
  write(path, s);
  stdout.writeln('OK $desc');
}

void main() {
  const String nav = 'lib/features/shell/glass_bottom_nav.dart';

  // 选中指示器从「圆形玻璃球」换成酷安式「整项白色胶囊」。
  sub(
    nav,
    '  static const double _orbSize = 56.0;',
    '  static const double _capsuleHeight = 48.0;',
    'capsule height',
  );
  sub(nav, '    static const double _stretchWidth = 18.0;',
      '    static const double _stretchWidth = 14.0;', 'stretch width');
  sub(
    nav,
    '''                          final double width =
                              _orbSize + _stretchWidth * deform;''',
    '''                          final double width =
                              tabWidth - 14 + _stretchWidth * deform;''',
    'capsule width',
  );
  sub(
    nav,
    '                          final double top = (widget.height - _orbSize) / 2;',
    '                          final double top =\n                              (widget.height - _capsuleHeight) / 2;',
    'capsule top',
  );
  sub(nav, '                                height: _orbSize,',
      '                                height: _capsuleHeight,', 'capsule size');
  sub(nav, '                                  child: _TransparentGlassOrb(),',
      '                                  child: const _SelectedCapsule(),',
      'capsule instance');

  // 外框材质：更高的白色浓度 + 更重的模糊，贴近参考图的磨砂玻璃。
  sub(
    nav,
    '''                      Colors.white.withValues(alpha: 0.10),
                      Colors.white.withValues(alpha: 0.02),''',
    '''                      Colors.white.withValues(alpha: 0.62),
                      Colors.white.withValues(alpha: 0.44),''',
    'bar fill',
  );
  sub(nav, '              filter: ImageFilter.blur(sigmaX: 34, sigmaY: 34),',
      '              filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),', 'blur');
  sub(
    nav,
    '''                    color: Colors.white.withValues(alpha: 0.62),
                    width: 1,''',
    '''                    color: Colors.white.withValues(alpha: 0.72),
                    width: 1,''',
    'bar border',
  );
  sub(
    nav,
    '''                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 24,
                offset: const Offset(0, 10),''',
    '''                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 18,
                offset: const Offset(0, 6),''',
    'bar shadow',
  );

  // 未选中图标/文字改为深色（参考图里是黑色图标 + 黑色文字）。
  sub(
    nav,
    '    final Color color = selected ? primary : AppTheme.subtitleColor;',
    '    final Color color = selected\n'
    '        ? primary\n'
    '        : AppTheme.titleColor.withValues(alpha: 0.78);',
    'tab color',
  );

  // 用新的「白色胶囊」类整体替换旧的玻璃球类。
  String s = read(nav);
  final int start = s.indexOf('class _TransparentGlassOrb extends StatelessWidget {');
  final int end = s.indexOf('/// 单个 Tab');
  if (start < 0 || end < 0 || end < start) {
    stderr.writeln('MISS capsule class block');
    exitCode = 1;
    return;
  }
  const String capsule = '''/// 酷安式选中胶囊：整块浅白磨砂底，覆盖图标 + 文字。
class _SelectedCapsule extends StatelessWidget {
  const _SelectedCapsule();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            color: Colors.white.withValues(alpha: 0.60),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.50),
              width: 0.8,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Align(
            alignment: Alignment.topCenter,
            child: FractionallySizedBox(
              widthFactor: 1,
              heightFactor: 0.45,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(26),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      Colors.white.withValues(alpha: 0.45),
                      Colors.white.withValues(alpha: 0.00),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

''';
  s = s.substring(0, start) + capsule + s.substring(end);
  write(nav, s);
  stdout.writeln('OK capsule class');
}