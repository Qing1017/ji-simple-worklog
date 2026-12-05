import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../theme/app_theme.dart';

/// 极简「只选年月」弹窗。
///
/// 返回选中的月份（该月 1 号本地时间）；用户取消或点空白关闭时返回 null。
Future<DateTime?> showMonthPickerSheet(
  BuildContext context, {
  required DateTime initialMonth,
}) {
  return showModalBottomSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.32),
    builder: (BuildContext context) =>
        _MonthPickerSheet(initialMonth: initialMonth),
  );
}

class _MonthPickerSheet extends StatefulWidget {
  const _MonthPickerSheet({required this.initialMonth});

  /// 弹窗打开时定位到的年月（通常是首页正在展示的月份）。
  final DateTime initialMonth;

  @override
  State<_MonthPickerSheet> createState() => _MonthPickerSheetState();
}

class _MonthPickerSheetState extends State<_MonthPickerSheet> {
  static const int _startYear = 2000;
  static const int _endYear = 2050;
  static const int _yearCount = _endYear - _startYear + 1;
  static const double _itemExtent = 40;

  late final FixedExtentScrollController _yearController;
  late final FixedExtentScrollController _monthController;
  late int _year;
  late int _month;

  @override
  void initState() {
    super.initState();
    // 初始化时区/越界防坑：先把年月夹到合法区间，再算 initialItem
    _year = widget.initialMonth.year.clamp(_startYear, _endYear).toInt();
    _month = widget.initialMonth.month.clamp(1, 12).toInt();
    _yearController = FixedExtentScrollController(
      initialItem: _year - _startYear,
    );
    _monthController = FixedExtentScrollController(initialItem: _month - 1);
  }

  @override
  void dispose() {
    _yearController.dispose();
    _monthController.dispose();
    super.dispose();
  }

  void _confirm() => Navigator.of(context).pop(DateTime(_year, _month));

  @override
  Widget build(BuildContext context) {
    final Color primary = Theme.of(context).colorScheme.primary;
    final double safeBottom = MediaQuery.paddingOf(context).bottom;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: EdgeInsets.only(bottom: safeBottom + 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // 顶部拖拽条
          Container(
            width: 36,
            height: 4,
            margin: const EdgeInsets.only(top: 10, bottom: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFE3E6EA),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          // 标题
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 2),
            child: Row(
              children: <Widget>[
                const SizedBox(width: 56),
                const Expanded(
                  child: Text(
                    '选择年月',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.titleColor,
                    ),
                  ),
                ),
                SizedBox(
                  width: 56,
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(56, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      foregroundColor: AppTheme.subtitleColor,
                    ),
                    child: const Text('取消', style: TextStyle(fontSize: 14)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          // 年 / 月 双滚轮
          SizedBox(
            height: _itemExtent * 5,
            child: Row(
              children: <Widget>[
                Expanded(
                  child: CupertinoPicker(
                    scrollController: _yearController,
                    itemExtent: _itemExtent,
                    diameterRatio: 1.7,
                    squeeze: 1,
                    useMagnifier: true,
                    magnification: 1.06,
                    selectionOverlay: CupertinoPickerDefaultSelectionOverlay(
                      background: primary.withValues(alpha: 0.10),
                      capStartEdge: false,
                      capEndEdge: false,
                    ),
                    onSelectedItemChanged: (int index) =>
                        setState(() => _year = _startYear + index),
                    children: <Widget>[
                      for (int i = 0; i < _yearCount; i++)
                        _PickerItem(text: '${_startYear + i}年'),
                    ],
                  ),
                ),
                // 中间细分隔线
                Container(
                  width: 0.6,
                  height: _itemExtent,
                  color: AppTheme.dividerColor,
                ),
                Expanded(
                  child: CupertinoPicker(
                    scrollController: _monthController,
                    itemExtent: _itemExtent,
                    diameterRatio: 1.7,
                    squeeze: 1,
                    useMagnifier: true,
                    magnification: 1.06,
                    selectionOverlay: CupertinoPickerDefaultSelectionOverlay(
                      background: primary.withValues(alpha: 0.10),
                      capStartEdge: false,
                      capEndEdge: false,
                    ),
                    onSelectedItemChanged: (int index) =>
                        setState(() => _month = index + 1),
                    children: <Widget>[
                      for (int i = 1; i <= 12; i++) _PickerItem(text: '$i月'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // 底部按钮
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.titleColor,
                        side: const BorderSide(color: AppTheme.dividerColor),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('取消', style: TextStyle(fontSize: 15)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: FilledButton(
                      onPressed: _confirm,
                      style: FilledButton.styleFrom(
                        backgroundColor: primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        '确定',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PickerItem extends StatelessWidget {
  const _PickerItem({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 18,
          height: 1.1,
          fontWeight: FontWeight.w500,
          color: AppTheme.titleColor,
        ),
      ),
    );
  }
}
