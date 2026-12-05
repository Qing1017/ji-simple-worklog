import 'package:flutter/material.dart';

import '../../../theme/app_theme.dart';
import '../stats_models.dart';

/// 数据汇总：13 项指标改为纵向逐行展示（label 左 / 数值右）。
///
/// 纵向列表比三列网格更适合长数字，也不会出现某格被挤成两行。
class StatsSummaryGrid extends StatelessWidget {
  const StatsSummaryGrid({super.key, required this.metrics});

  final List<StatMetric> metrics;

  @override
  Widget build(BuildContext context) {
    final Color primary = Theme.of(context).colorScheme.primary;

    return Column(
      children: <Widget>[
        for (int i = 0; i < metrics.length; i++) ...<Widget>[
          if (i > 0)
            Divider(
              height: 1,
              thickness: 1,
              color: AppTheme.dividerColor.withValues(alpha: 0.7),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
            child: Row(
              children: <Widget>[
                Text(
                  metrics[i].label,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppTheme.subtitleColor,
                  ),
                ),
                const Spacer(),
                Text(
                  metrics[i].value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                    color: primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}