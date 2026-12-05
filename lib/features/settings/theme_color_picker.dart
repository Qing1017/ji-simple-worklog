import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/app_theme_provider.dart';
import '../../widgets/app_snack_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';

import '../../theme/app_theme.dart';

/// 通用取色弹窗：只负责“选一个颜色”，不写任何存储。
///
/// * 拖动时只刷新弹窗内预览（本地 setState）；
/// * 「确认」返回归一化后的颜色，「取消」/点外部返回 null。
Future<Color?> pickColor(
  BuildContext context,
  Color current, {
  String title = '选择颜色',
}) {
  Color draft = current;
  return showDialog<Color>(
    context: context,
    builder: (BuildContext dialogContext) {
      return StatefulBuilder(
        builder: (BuildContext context, StateSetter setLocalState) {
          return AlertDialog(
            title: Text(title),
            contentPadding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
            content: SingleChildScrollView(
              child: ColorPicker(
                pickerColor: draft,
                onColorChanged: (Color color) {
                  setLocalState(() => draft = color);
                },
                enableAlpha: false,
                displayThumbColor: true,
                portraitOnly: true,
                hexInputBar: true,
                labelTypes: const <ColorLabelType>[],
                pickerAreaHeightPercent: 0.66,
              ),
            ),
            actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () =>
                    Navigator.of(dialogContext).pop(AppTheme.normalizeSeed(draft)),
                child: const Text('确认'),
              ),
            ],
          );
        },
      );
    },
  );
}

/// 选主题色并立即持久化（写 Settings，全局 ThemeData 随之重建）。
Future<void> showThemeColorPicker(
  BuildContext context,
  WidgetRef ref,
  Color current,
) async {
  final Color? picked = await pickColor(context, current, title: '选择主题颜色');
  if (picked == null || !context.mounted) return;
  await ref.read(appThemeProvider.notifier).setThemeColor(picked);
  if (!context.mounted) return;
  showAppSnackBar(context, '主题色已更新为 ${AppTheme.hexOf(picked)}');
}
