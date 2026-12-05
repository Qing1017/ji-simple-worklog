import 'dart:io';

void main() {
  final File f = File('lib/features/worklog/work_log_page.dart');
  final String s = f.readAsStringSync();
  final int idx = s.indexOf('class _QuickClockSection extends StatelessWidget {');
  if (idx < 0) throw StateError('class not found');
  final String head = s.substring(0, idx);
  const String tail = '''
class _QuickClockSection extends StatelessWidget {
  const _QuickClockSection({
    required this.day,
    required this.onClock,
  });

  final DateTime day;
  final VoidCallback onClock;

  @override
  Widget build(BuildContext context) {
    final Color primary = Theme.of(context).colorScheme.primary;

    return SizedBox(
      height: 54,
      child: FilledButton(
        onPressed: onClock,
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: Text(
          '\${ymdOf(day)}工时打卡',
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
''';
  f.writeAsStringSync('$head$tail');
  stdout.writeln('quick clock section rewritten');
}
