import 'dart:async';
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/duration.dart';
import '../../core/enums.dart';
import '../../core/money.dart';
import '../../data/database/app_daos.dart';
import '../../data/database/app_database.dart';
import '../../domain/payroll/payroll_calculator.dart';
import '../../providers/project_providers.dart';
import '../../providers/worklog_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_snack_bar.dart';

class TimerPage extends ConsumerStatefulWidget {
  const TimerPage({super.key});

  @override
  ConsumerState<TimerPage> createState() => _TimerPageState();
}

class _TimerPageState extends ConsumerState<TimerPage> {
  Timer? _ticker;
  int? _salaryId;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<Salary> salaries =
        ref.watch(salaryListProvider).valueOrNull ?? const <Salary>[];
    final RunningTimer? timer = ref.watch(runningTimerProvider).valueOrNull;
    final Color primary = Theme.of(context).colorScheme.primary;

    if (timer == null && _salaryId == null && salaries.isNotEmpty) {
      final Salary? def = salaries
          .where((Salary s) => s.isDefault)
          .cast<Salary?>()
          .firstWhere((Salary? s) => s != null, orElse: () => salaries.first);
      _salaryId = def?.id;
    }
    final Salary? selected = salaries.cast<Salary?>().firstWhere(
      (Salary? s) => s?.id == _salaryId,
      orElse: () => null,
    );

    final int seconds = timer == null
        ? 0
        : timer.elapsedSeconds(DateTime.now());

    return Scaffold(
      backgroundColor: AppTheme.canvas,
      appBar: AppBar(
        title: const Text('计时'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: <Widget>[
              const Spacer(),
              Text(
                formatClock(seconds),
                style: TextStyle(
                  fontSize: 56,
                  fontWeight: FontWeight.w300,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                  color: primary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                timer == null
                    ? (salaries.isEmpty ? '先去“薪水”页添加计薪方式' : '选择计薪方式后开始')
                    : '正在按「${selected?.name ?? '已删除'}」计时',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppTheme.subtitleColor,
                ),
              ),
              const SizedBox(height: 24),
              if (timer == null)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: <Widget>[
                    for (final Salary item in salaries)
                      ChoiceChip(
                        label: Text(
                          '${item.name} ${formatMoney(item.rate)}${item.type.rateUnit}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        selected: _salaryId == item.id,
                        onSelected: (_) => setState(() => _salaryId = item.id),
                      ),
                  ],
                ),
              const Spacer(),
              if (timer == null)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: salaries.isEmpty || selected == null
                        ? null
                        : () async {
                            await ref
                                .read(runningTimerProvider.notifier)
                                .start(salaryId: selected.id);
                            if (mounted) setState(() {});
                          },
                    child: const Text('开始计时'),
                  ),
                )
              else ...<Widget>[
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => _finish(timer, selected),
                    child: const Text('结束并保存'),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () async {
                    await ref.read(runningTimerProvider.notifier).cancel();
                    if (mounted) setState(() {});
                  },
                  style: TextButton.styleFrom(foregroundColor: AppTheme.danger),
                  child: const Text('放弃本次计时'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _finish(RunningTimer timer, Salary? salary) async {
    if (salary == null) {
      showAppSnackBar(context, '计薪方式已被删除，无法保存');
      return;
    }
    final int minutes = timer.elapsedSeconds(DateTime.now()) ~/ 60;
    final int duration = minutes <= 0 ? 1 : minutes;
    final double amount = computeAmount(
      type: salary.type,
      rate: salary.rate,
      durationMinutes: duration,
    );
    final AppDatabase db = ref.read(appDatabaseProvider);
    await db.insertEntry(
      salaryId: salary.id,
      projectId: ref.read(currentProjectIdProvider),
      date: DateTime.utc(
        timer.startedAt.year,
        timer.startedAt.month,
        timer.startedAt.day,
      ),
      durationMinutes: duration,
      amount: amount,
      note: timer.note,
    );
    await ref.read(runningTimerProvider.notifier).stop();
    if (!mounted) return;
    showAppSnackBar(
      context,
      '已记录 ${formatHoursShort(duration)} 小时 · ${formatYuan(amount)}',
    );
    Navigator.of(context).pop();
  }
}
