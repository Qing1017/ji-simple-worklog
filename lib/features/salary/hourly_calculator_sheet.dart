import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_theme.dart';
import '../../widgets/app_snack_bar.dart';

/// 打开「时薪计算器」底部弹窗。
///
/// 返回用户点「填入此薪水」时算出的时薪（已四舍五入到两位）；
/// 用户取消/下滑关闭时返回 null。
Future<double?> showHourlyCalculatorSheet(BuildContext context) {
  return showModalBottomSheet<double>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.35),
    builder: (BuildContext sheetContext) {
      return Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: const HourlyCalculatorSheet(),
      );
    },
  );
}

/// 时薪计算器：
///   时薪 = 总工资 / 工作天数 / 每天工作时长
class HourlyCalculatorSheet extends StatefulWidget {
  const HourlyCalculatorSheet({super.key});

  @override
  State<HourlyCalculatorSheet> createState() => _HourlyCalculatorSheetState();
}

class _HourlyCalculatorSheetState extends State<HourlyCalculatorSheet> {
  late final TextEditingController _total;
  late final TextEditingController _hours;
  late final TextEditingController _days;

  @override
  void initState() {
    super.initState();
    _total = TextEditingController();
    _hours = TextEditingController(text: '8');
    _days = TextEditingController(text: '26');
  }

  @override
  void dispose() {
    _total.dispose();
    _hours.dispose();
    _days.dispose();
    super.dispose();
  }

  /// 解析输入：空串、"5."、"1..5" 等一律视为无效；只接受 > 0 的有限数。
  double? _parse(TextEditingController controller) {
    final String text = controller.text.trim();
    if (text.isEmpty || text == '.') return null;
    final double? value = double.tryParse(text);
    if (value == null || !value.isFinite || value <= 0) return null;
    return value;
  }

  void _toast(String message) {
    showAppSnackBar(context, message);
  }

  /// 校验 + 计算 + 回传。
  void _submit() {
    final double? total = _parse(_total);
    final double? hours = _parse(_hours);
    final double? days = _parse(_days);

    // 空串、只有小数点、多个小数点、0 都会解析失败 → 统一拦截，避免除以零
    if (total == null || days == null || hours == null) {
      _toast('请输入有效的数字');
      return;
    }

    // 时薪 = 总工资 / 工作天数 / 每天工作时长，保留两位小数
    final double hourly = total / days / hours;
    final double rounded = (hourly * 100).roundToDouble() / 100;
    Navigator.of(context).pop(rounded);
  }

  @override
  Widget build(BuildContext context) {
    final Color primary = Theme.of(context).colorScheme.primary;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Text(
              '时薪计算器',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppTheme.titleColor,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              '这里的总工资，可以根据用户实际情况来填写，'
              '如果是按月计算基本工资，就输入月薪，如果是按周计算，就输入周薪',
              style: TextStyle(
                fontSize: 13,
                height: 1.6,
                color: AppTheme.subtitleColor,
              ),
            ),
            const SizedBox(height: 22),

            // 第一行：总工资
            _CalcRow(
              label: '总工资',
              child: TextField(
                controller: _total,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: <TextInputFormatter>[_DecimalInputFormatter()],
                textAlign: TextAlign.right,
                style: const TextStyle(
                  fontSize: 17,
                  color: AppTheme.titleColor,
                ),
                decoration: const InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: '请输入',
                  hintStyle: TextStyle(
                    fontSize: 17,
                    color: AppTheme.subtitleColor,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),

            // 第二行：每天工作时长（默认 8）
            _CalcRow(
              label: '每天工作时长',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  SizedBox(
                    width: 52,
                    child: TextField(
                      controller: _hours,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: <TextInputFormatter>[
                        _DecimalInputFormatter(),
                      ],
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: primary,
                      ),
                      decoration: const InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '小时',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: primary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // 第三行：工作天数（默认 26）
            _CalcRow(
              label: '工作天数',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  SizedBox(
                    width: 52,
                    child: TextField(
                      controller: _days,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: <TextInputFormatter>[
                        _DecimalInputFormatter(),
                      ],
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: primary,
                      ),
                      decoration: const InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '天',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: primary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            Text(
              '计算公式：总工资/工作天数/每天工作时长',
              style: TextStyle(fontSize: 13, color: AppTheme.subtitleColor),
            ),
            const SizedBox(height: 18),

            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusButton),
                  ),
                ),
                child: const Text(
                  '填入此薪水',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 左右布局的一行：左标题，右控件。
class _CalcRow extends StatelessWidget {
  const _CalcRow({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: Row(
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(fontSize: 17, color: AppTheme.titleColor),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Align(alignment: Alignment.centerRight, child: child),
          ),
        ],
      ),
    );
  }
}

/// 只允许「整数」或「最多两位小数」的输入。
///
/// 这里用 withFunction 而不是 FilteringTextInputFormatter.allow：
/// allow 的做法是「过滤掉不匹配的字符再拼接」，用户敲 1..5 时第二个点会被默默删掉，
/// 变成 1.5，看起来像是允许输入多个小数点；withFunction 直接拒绝整次修改，
/// 界面上根本不会出现 1..5 或 1.5.2。
class _DecimalInputFormatter extends TextInputFormatter {
  _DecimalInputFormatter();

  static const int maxDecimals = 2;

  late final RegExp _pattern = RegExp('^\\d*\\.?\\d{0,$maxDecimals}\$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) return newValue; // 允许清空
    return _pattern.hasMatch(newValue.text) ? newValue : oldValue;
  }
}
