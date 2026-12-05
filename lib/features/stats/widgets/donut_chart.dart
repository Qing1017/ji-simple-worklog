import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../core/money.dart';
import '../../../theme/app_theme.dart';
import '../stats_models.dart';

/// 环形图 + 图例；金额环单位「元」，工时环单位「小时」。
class DonutChart extends StatelessWidget {
  const DonutChart({
    super.key,
    required this.slices,
    required this.unit,
    this.emptyHint = '暂无数据',
  });

  final List<DonutSlice> slices;
  final String unit;
  final String emptyHint;

  @override
  Widget build(BuildContext context) {
    final Color primary = Theme.of(context).colorScheme.primary;
    final double total = slices.fold<double>(
      0,
      (double sum, DonutSlice s) => sum + s.value,
    );

    if (slices.isEmpty || total <= 0) {
      return SizedBox(
        height: 200,
        child: Center(
          child: Text(
            emptyHint,
            style: const TextStyle(fontSize: 13, color: AppTheme.subtitleColor),
          ),
        ),
      );
    }

    final List<Color> colors = AppTheme.chartPalette(primary, slices.length);

    return Column(
      children: <Widget>[
        SizedBox(
          height: 196,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              PieChart(
                PieChartData(
                  startDegreeOffset: -90,
                  sectionsSpace: 0,
                  centerSpaceRadius: 58,
                  borderData: FlBorderData(show: false),
                  pieTouchData: PieTouchData(enabled: false),
                  sections: <PieChartSectionData>[
                    for (var i = 0; i < slices.length; i++)
                      PieChartSectionData(
                        value: slices[i].value,
                        color: colors[i],
                        radius: 22,
                        showTitle: false,
                      ),
                  ],
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    '合计',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppTheme.subtitleColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    unit == '小时' ? '${formatMoney(total)}h' : formatYuan(total),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: primary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 14,
          runSpacing: 8,
          children: <Widget>[
            for (var i = 0; i < slices.length; i++)
              _LegendItem(
                color: colors[i],
                name: slices[i].name,
                value: unit == '小时'
                    ? '${formatMoney(slices[i].value)}小时'
                    : formatYuan(slices[i].value),
                percent: formatPercent(slices[i].value, total),
              ),
          ],
        ),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.name,
    required this.value,
    required this.percent,
  });

  final Color color;
  final String name;
  final String value;
  final String percent;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          '$name $value ($percent)',
          style: const TextStyle(fontSize: 10.5, color: AppTheme.subtitleColor),
        ),
      ],
    );
  }
}

/// 确保图例方块数量不超过色板上限。
int paletteCount(int count) => math.min(count, 6);
