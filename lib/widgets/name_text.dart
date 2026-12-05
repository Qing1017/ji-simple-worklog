import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 列表里的名称文本。
///
/// 纯空格名称原样渲染会变成一片空白（看起来像数据丢失），
/// 这里统一兜底成带浅灰底色的「[空格]」占位块。
class NameText extends StatelessWidget {
  const NameText(
    this.name, {
    super.key,
    this.fontSize = 17,
    this.fontWeight = FontWeight.w600,
    this.color = AppTheme.titleColor,
    this.maxLines = 1,
  });

  final String name;
  final double fontSize;
  final FontWeight fontWeight;
  final Color color;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    if (name.trim().isNotEmpty) {
      return Text(
        name,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: fontWeight,
          color: color,
        ),
      );
    }

    return Tooltip(
      message: '这条记录的名称只有空格',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: AppTheme.subtitleColor.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          '[空格]',
          style: TextStyle(
            fontSize: fontSize - 2,
            fontWeight: FontWeight.w500,
            color: AppTheme.subtitleColor,
          ),
        ),
      ),
    );
  }
}