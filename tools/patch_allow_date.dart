import 'dart:io';

void main() {
  var ok = 0;

  // 1) FAB 补扣：同步选中态 + 显式传日期
  final File page = File('lib/features/worklog/work_log_page.dart');
  String pageText = page.readAsStringSync().replaceAll('\r\n', '\n');
  const String oldAdjust = '''      case _FabAction.adjust:
        // 新增补扣默认落在日历选中的那天（未选中 / 跨月时用今天）
        await showAllowanceEditor(
          context,
          ref,
          initialDate: _defaultEntryDate(),
        );''';
  const String newAdjust = '''      case _FabAction.adjust:
        // 新增补扣默认落在日历选中的那天（未选中 / 跨月时用今天），
        // 同时把该日期同步为日历高亮，避免弹窗日期与日历选中看起来不一致。
        final DateTime adjustDate = _defaultEntryDate();
        if (mounted) setState(() => _selectedDay = adjustDate);
        await showAllowanceEditor(
          context,
          ref,
          initialDate: adjustDate,
        );''';
  if (pageText.contains(oldAdjust)) {
    pageText = pageText.replaceFirst(oldAdjust, newAdjust);
    page.writeAsStringSync(pageText);
    ok++;
  } else {
    stderr.writeln('page anchor missing');
  }

  // 2) 补扣表单：日期行加「日期」标签，明确它是预填好的
  final File sheet = File('lib/features/allowance/allowance_editor_sheet.dart');
  String sheetText = sheet.readAsStringSync().replaceAll('\r\n', '\n');
  const String oldRow = '''            const SizedBox(height: 12),
            InkWell(
              borderRadius: BorderRadius.circular(AppTheme.radiusButton),''';
  const String newRow = '''            const SizedBox(height: 12),
            const Text(
              '日期',
              style: TextStyle(fontSize: 13, color: AppTheme.subtitleColor),
            ),
            const SizedBox(height: 6),
            InkWell(
              borderRadius: BorderRadius.circular(AppTheme.radiusButton),''';
  if (sheetText.contains(oldRow)) {
    sheetText = sheetText.replaceFirst(oldRow, newRow);
    sheet.writeAsStringSync(sheetText);
    ok++;
  } else {
    stderr.writeln('sheet anchor missing');
  }

  stdout.writeln('patched $ok/2');
}