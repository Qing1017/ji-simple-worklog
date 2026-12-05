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
  final String root = Directory.current.path;

  // 1) 删除「综合计薪设置」按钮，仅保留薪水排序
  patch(
    '$root/lib/features/salary/salary_page.dart',
    '''          Row(
            children: <Widget>[
              Expanded(
                child: TextButton(
                  onPressed: () => _showComposite(context),
                  child: const Text('综合计薪设置'),
                ),
              ),
              Expanded(
                child: TextButton(
                  onPressed: salaries.length < 2
                      ? null
                      : () => _showSort(context, ref, salaries),
                  child: const Text('薪水排序'),
                ),
              ),
            ],
          ),''',
    '''          Center(
            child: TextButton(
              onPressed: salaries.length < 2
                  ? null
                  : () => _showSort(context, ref, salaries),
              child: const Text('薪水排序'),
            ),
          ),''',
    'salary actions',
  );

  // 删除废弃的 _showComposite 方法
  patch(
    '$root/lib/features/salary/salary_page.dart',
    '''  void _showComposite(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('综合计薪设置'),
        content: const Text('这里用于把多段费率合成一个综合时价，后续版本开放。'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('好'),
          ),
        ],
      ),
    );
  }

''',
    '',
    'remove composite method',
  );

  // 2) 导航外框改透明液态玻璃
  patch(
    '$root/lib/features/shell/glass_bottom_nav.dart',
    '''                  // ★ 液态玻璃：极低白底 + 上亮下暗的微渐变，让背景透上来
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      Colors.white.withValues(alpha: 0.18),
                      Colors.white.withValues(alpha: 0.06),
                    ],
                  ),
                  borderRadius: shape,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.55),
                    width: 1,
                  ),''',
    '''                  // ★ 透明液态玻璃：几乎不填色，只保留模糊 + 极淡高光边
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      Colors.white.withValues(alpha: 0.10),
                      Colors.white.withValues(alpha: 0.02),
                    ],
                  ),
                  borderRadius: shape,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.62),
                    width: 1,
                  ),''',
    'nav glass fill',
  );

  patch(
    '$root/lib/features/shell/glass_bottom_nav.dart',
    'filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),',
    'filter: ImageFilter.blur(sigmaX: 34, sigmaY: 34),',
    'nav blur',
  );
}