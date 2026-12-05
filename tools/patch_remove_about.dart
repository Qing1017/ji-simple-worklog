import 'dart:io';

void sub(String path, String oldText, String newText, String desc) {
  final File f = File(path);
  String s = f.readAsStringSync().replaceAll('\r\n', '\n');
  if (!s.contains(oldText)) {
    stderr.writeln('MISS $desc');
    exitCode = 1;
    return;
  }
  f.writeAsStringSync(s.replaceFirst(oldText, newText));
  stdout.writeln('OK $desc');
}

void main() {
  const String page = 'lib/features/settings/settings_page.dart';

  // 删除「关于」整段：标题 + 卡片 + 底部说明
  sub(
    page,
    r'''          const SizedBox(height: 18),
          const _SectionTitle('关于'),
          const SizedBox(height: 8),
          GlassCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: <Widget>[
                const _InfoRow(label: '应用', value: '极简记工时'),
                const Divider(height: 1, indent: 16, endIndent: 16),
                const _InfoRow(label: '数据存储', value: '仅本机 SQLite'),
                const Divider(height: 1, indent: 16, endIndent: 16),
                _InfoRow(
                  label: '当前主题色',
                  value:
                      '#${(current.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}',
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Center(
            child: Text(
              '数据不上传，飞行模式也能用',
              style: TextStyle(
                fontSize: 11,
                color: primary.withValues(alpha: 0.7),
              ),
            ),
          ),
''',
    '',
    'remove about section',
  );

  // 删除不再使用的 _InfoRow 类
  final File f = File(page);
  String s = f.readAsStringSync().replaceAll('\r\n', '\n');
  final int start = s.indexOf('class _InfoRow extends StatelessWidget {');
  if (start < 0) {
    stderr.writeln('MISS _InfoRow class');
    exitCode = 1;
    return;
  }
  // 找到类结束：下一个顶层 class/函数（文件末尾之后）
  int end = s.indexOf('\nclass ', start + 10);
  if (end < 0) end = s.length;
  s = s.substring(0, start) + s.substring(end + 1);
  f.writeAsStringSync(s);
  stdout.writeln('OK remove _InfoRow');
}