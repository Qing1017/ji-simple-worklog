import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/date_x.dart';
import '../../providers/stats_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glass_card.dart';
import 'stats_models.dart';
import 'widgets/donut_chart.dart';
import 'widgets/stats_summary_grid.dart';
import 'widgets/trend_chart.dart';

class StatsPage extends ConsumerWidget {
  const StatsPage({super.key});

  static const List<(StatsPeriod, String)> _periods = <(StatsPeriod, String)>[
    (StatsPeriod.month, '月度'),
    (StatsPeriod.year, '年度'),
    (StatsPeriod.custom, '自定义'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final StatsRange range = ref.watch(statsRangeProvider);
    final StatsData data = ref.watch(statsDataProvider);
    final Color primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      backgroundColor: Colors.transparent,
      // 与首页一致：不用 SafeArea 在状态栏底边裁切，
      // 而是用 padding 让首屏从状态栏下方开始、滚动时从状态栏后面穿过。
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          MediaQuery.paddingOf(context).top + 10,
          16,
          134,
        ),
          children: <Widget>[
            _PeriodSwitcher(
              periods: _periods,
              current: range.period,
              primary: primary,
              onChanged: (StatsPeriod period) => _switchPeriod(ref, period),
            ),
            const SizedBox(height: 8),
            _RangeBar(
              label: rangeLabel(range),
              primary: primary,
              onPrev: () => _shift(ref, range, -1),
              onNext: () => _shift(ref, range, 1),
              onTap: range.period == StatsPeriod.custom
                  ? () => _pickRange(context, ref, range)
                  : null,
            ),
            const SizedBox(height: 18),
            const _SectionTitle('数据汇总'),
            const SizedBox(height: 8),
            GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: StatsSummaryGrid(metrics: data.metrics),
            ),
          ],
        ),
    );
  }

  void _switchPeriod(WidgetRef ref, StatsPeriod period) {
    final DateTime now = DateTime.now();
    final StateController<StatsRange> notifier = ref.read(
      statsRangeProvider.notifier,
    );
    switch (period) {
      case StatsPeriod.month:
        final DateTime start = monthStart(now);
        notifier.state = StatsRange(
          period: period,
          start: start,
          end: nextMonthStart(start),
        );
      case StatsPeriod.year:
        notifier.state = StatsRange(
          period: period,
          start: DateTime.utc(now.year, 1, 1),
          end: DateTime.utc(now.year + 1, 1, 1),
        );
      case StatsPeriod.custom:
        final DateTime start = monthStart(now);
        notifier.state = StatsRange(
          period: period,
          start: start,
          end: nextMonthStart(start),
        );
    }
  }

  void _shift(WidgetRef ref, StatsRange range, int delta) {
    final StateController<StatsRange> notifier = ref.read(
      statsRangeProvider.notifier,
    );
    switch (range.period) {
      case StatsPeriod.month:
        final DateTime start = DateTime.utc(
          range.start.year,
          range.start.month + delta,
          1,
        );
        notifier.state = StatsRange(
          period: StatsPeriod.month,
          start: start,
          end: nextMonthStart(start),
        );
      case StatsPeriod.year:
        final int year = range.start.year + delta;
        notifier.state = StatsRange(
          period: StatsPeriod.year,
          start: DateTime.utc(year, 1, 1),
          end: DateTime.utc(year + 1, 1, 1),
        );
      case StatsPeriod.custom:
        final int days = range.dayCount;
        notifier.state = StatsRange(
          period: StatsPeriod.custom,
          start: range.start.add(Duration(days: delta * days)),
          end: range.end.add(Duration(days: delta * days)),
        );
    }
  }

  Future<void> _pickRange(
    BuildContext context,
    WidgetRef ref,
    StatsRange range,
  ) async {
    final DateTime last = range.end.subtract(const Duration(days: 1));
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: DateTimeRange(start: range.start, end: last),
    );
    if (picked == null) return;
    ref.read(statsRangeProvider.notifier).state = StatsRange(
      period: StatsPeriod.custom,
      start: utcDay(picked.start),
      end: utcDay(picked.end).add(const Duration(days: 1)),
    );
  }
}

class _PeriodSwitcher extends StatelessWidget {
  const _PeriodSwitcher({
    required this.periods,
    required this.current,
    required this.primary,
    required this.onChanged,
  });

  final List<(StatsPeriod, String)> periods;
  final StatsPeriod current;
  final Color primary;
  final ValueChanged<StatsPeriod> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 38,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFEFEFEF),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: <Widget>[
          for (final (StatsPeriod period, String label) in periods)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(period),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  decoration: BoxDecoration(
                    color: period == current ? primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: period == current
                          ? Colors.white
                          : AppTheme.subtitleColor,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RangeBar extends StatelessWidget {
  const _RangeBar({
    required this.label,
    required this.primary,
    required this.onPrev,
    required this.onNext,
    this.onTap,
  });

  final String label;
  final Color primary;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        _RoundButton(icon: Icons.chevron_left, onTap: onPrev),
        const SizedBox(width: 14),
        GestureDetector(
          onTap: onTap,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: primary,
            ),
          ),
        ),
        const SizedBox(width: 14),
        _RoundButton(icon: Icons.chevron_right, onTap: onNext),
      ],
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 28,
        height: 28,
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 18, color: AppTheme.subtitleColor),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: AppTheme.titleColor,
      ),
    );
  }
}
