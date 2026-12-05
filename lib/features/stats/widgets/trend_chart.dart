import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../core/money.dart';
import '../../../theme/app_theme.dart';
import '../stats_models.dart';

/// 折线图：仅横向虚线网格 + 平滑主色线 + 渐变面积。
class TrendChart extends StatelessWidget {
  const TrendChart({super.key, required this.points, required this.isIncome});

  final List<TrendPoint> points;
  final bool isIncome;

  static const List<double> _incomeSteps = <double>[
    10,
    20,
    50,
    100,
    200,
    500,
    1000,
    2000,
    5000,
    10000,
    20000,
  ];
  static const List<double> _hourSteps = <double>[
    1,
    2,
    4,
    5,
    8,
    10,
    12,
    16,
    24,
  ];

  @override
  Widget build(BuildContext context) {
    final Color primary = Theme.of(context).colorScheme.primary;
    if (points.isEmpty) {
      return const SizedBox(
        height: 200,
        child: Center(
          child: Text(
            '暂无数据',
            style: TextStyle(fontSize: 13, color: AppTheme.subtitleColor),
          ),
        ),
      );
    }

    final List<double> values = <double>[
      for (final TrendPoint p in points) isIncome ? p.income : p.hours,
    ];
    final double rawMax = values.fold<double>(0, math.max);
    final double step = niceStep(rawMax, isIncome ? _incomeSteps : _hourSteps);
    final double maxY = math.max(step, (rawMax / step).ceil() * step);
    final int divisions = (maxY / step).round().clamp(1, 10);

    final int labelStep = (points.length / 6).ceil().clamp(1, 100);
    final double maxX = math.max(1, points.length - 1).toDouble();

    return SizedBox(
      height: 200,
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: maxX,
          minY: 0,
          maxY: maxY,
          clipData: const FlClipData.all(),
          borderData: FlBorderData(show: false),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: maxY / divisions,
            getDrawingHorizontalLine: (double value) => FlLine(
              color: AppTheme.dividerColor,
              strokeWidth: 1,
              dashArray: <int>[4, 4],
            ),
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 36,
                interval: maxY / divisions,
                getTitlesWidget: (double value, TitleMeta meta) {
                  if (value == 0) {
                    return Text(
                      '0',
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppTheme.subtitleColor,
                      ),
                    );
                  }
                  final String text = isIncome
                      ? (value >= 1000
                            ? '${formatMoney(value / 1000)}k'
                            : formatMoney(value))
                      : formatMoney(value);
                  return Text(
                    text,
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppTheme.subtitleColor,
                    ),
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 22,
                interval: 1,
                getTitlesWidget: (double value, TitleMeta meta) {
                  final int index = value.round();
                  if (index < 0 || index >= points.length) {
                    return const SizedBox.shrink();
                  }
                  final bool show =
                      index % labelStep == 0 || index == points.length - 1;
                  if (!show) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      points[index].label,
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppTheme.subtitleColor,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (LineBarSpot spot) =>
                  primary.withValues(alpha: 0.92),
              getTooltipItems: (List<LineBarSpot> spots) {
                return <LineTooltipItem?>[
                  for (final LineBarSpot spot in spots)
                    LineTooltipItem(
                      '${points[spot.x.round()].label}  '
                      '${isIncome ? formatYuan(spot.y) : '${formatMoney(spot.y)}h'}',
                      const TextStyle(
                        fontSize: 11,
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ];
              },
            ),
          ),
          lineBarsData: <LineChartBarData>[
            LineChartBarData(
              isCurved: true,
              curveSmoothness: 0.22,
              color: primary,
              barWidth: 2,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    primary.withValues(alpha: 0.20),
                    primary.withValues(alpha: 0),
                  ],
                ),
              ),
              spots: <FlSpot>[
                for (var i = 0; i < values.length; i++)
                  FlSpot(i.toDouble(), values[i]),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
