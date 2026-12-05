import 'package:flutter/material.dart';

import '../../../domain/payroll/payroll_calculator.dart';

/// 首页顶部的主色汇总卡：正班工时 / 加班工时 / 补扣金额 / 总收入。
///
/// 排版约定（与需求逐条对应）：
/// 1. 纯 `Row + 4 个 Expanded`，每格严格 1/4；
/// 2. 四个指标共用同一套常量字号，金额出现两位小数时也不缩小、不换行，
///    四格视觉完全一致；
/// 3. 数字 + 单位放在同一个 `Text.rich` 里，共用一条基线；
/// 4. 金额统一显示两位小数（2406.25 / 3760.40），整数显示为整数（0 / 120）；
///    工时保留一位小数（90 / 7.5）；
/// 5. ≥1 万时用「1.23万」，从数据侧避免超出格宽。
class MonthSummaryCard extends StatelessWidget {
  const MonthSummaryCard({super.key, required this.summary});

  final PayrollSummary summary;

  /// 四个指标共用同一套字号，改一处即全局生效。
  static const double _labelSize = 11.5;
  static const double _numberSize = 18;
  static const double _unitSize = 11.5;

  @override
  Widget build(BuildContext context) {
    final Color primary = Theme.of(context).colorScheme.primary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            primary,
            Color.lerp(primary, Colors.black, 0.12) ?? primary,
          ],
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          _Metric(
            label: '正班工时',
            value: _hours(summary.regularHours),
            unit: 'h',
          ),
          _Metric(
            label: '加班工时',
            value: _hours(summary.overtimeHours),
            unit: 'h',
          ),
          _Metric(
            label: '补扣金额',
            value: _money(summary.adjustmentTotal),
            unit: '元',
          ),
          _Metric(
            label: '总收入',
            value: _money(summary.totalIncome),
            unit: '元',
          ),
        ],
      ),
    );
  }

  /// 金额：整数不补零，非整数固定两位小数；≥1 万转「万」。
  static String _money(double value) {
    final double abs = value.abs();
    if (abs >= 10000) return _wan(value);
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    return value.toStringAsFixed(2);
  }

  /// 工时：整数不补零，否则一位小数。
  static String _hours(double value) {
    final String s = value.toStringAsFixed(1);
    return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
  }

  static String _wan(double value) {
    final String w = (value / 10000).toStringAsFixed(2);
    var t = w;
    if (t.contains('.')) {
      while (t.endsWith('0')) {
        t = t.substring(0, t.length - 1);
      }
      if (t.endsWith('.')) t = t.substring(0, t.length - 1);
    }
    return '${t}万';
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.unit,
  });

  final String label;
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 1),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: MonthSummaryCard._labelSize,
                height: 1.2,
                fontWeight: FontWeight.w400,
                color: Colors.white.withValues(alpha: 0.82),
              ),
            ),
            const SizedBox(height: 5),
            // 数字 + 单位同一段落：共用 alphabetic 基线，底部天然对齐。
            // 不缩放、不换行，四格字号由样式硬定死，保证完全一致。
            Text.rich(
              TextSpan(
                children: <InlineSpan>[
                  TextSpan(
                    text: value,
                    style: const TextStyle(
                      fontSize: MonthSummaryCard._numberSize,
                      height: 1.0,
                      letterSpacing: -0.6,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  TextSpan(
                    text: unit,
                    style: TextStyle(
                      fontSize: MonthSummaryCard._unitSize,
                      height: 1.0,
                      fontWeight: FontWeight.w400,
                      color: Colors.white.withValues(alpha: 0.80),
                    ),
                  ),
                ],
              ),
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.center,
              overflow: TextOverflow.visible,
            ),
          ],
        ),
      ),
    );
  }
}