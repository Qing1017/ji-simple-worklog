import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/enums.dart';
import '../../core/money.dart';
import '../../data/database/app_daos.dart';
import '../../data/database/app_database.dart';
import '../../providers/worklog_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/status_tag.dart';
import 'salary_add_page.dart';

class SalaryPage extends ConsumerWidget {
  const SalaryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<Salary> salaries =
        ref.watch(salaryListProvider).valueOrNull ?? const <Salary>[];

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('薪水管理')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: <Widget>[
          if (salaries.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  '还没有薪水，点下面“添加薪水”开始',
                  style: TextStyle(fontSize: 13, color: AppTheme.subtitleColor),
                ),
              ),
            )
          else
            for (final Salary salary in salaries) ...<Widget>[
              _SalaryCard(salary: salary),
              const SizedBox(height: 10),
            ],
          const SizedBox(height: 6),
          GlassCard(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<bool>(builder: (_) => const SalaryAddPage()),
            ),
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: const Center(
              child: Text(
                '添加薪水',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.titleColor,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: salaries.length < 2
                  ? null
                  : () => _showSort(context, ref, salaries),
              child: const Text('薪水排序'),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '当前共 ${salaries.length} 条计薪方式',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, color: AppTheme.subtitleColor),
          ),
        ],
      ),
    );
  }

  void _showSort(BuildContext context, WidgetRef ref, List<Salary> salaries) {
    final List<Salary> working = List<Salary>.of(salaries);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) {
            return SafeArea(
              top: false,
              child: SizedBox(
                height: 420,
                child: Column(
                  children: <Widget>[
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text(
                        '拖动调整顺序',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.titleColor,
                        ),
                      ),
                    ),
                    Expanded(
                      child: ReorderableListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: working.length,
                        onReorder: (int oldIndex, int newIndex) {
                          setSheetState(() {
                            if (newIndex > oldIndex) newIndex -= 1;
                            final Salary moved = working.removeAt(oldIndex);
                            working.insert(newIndex, moved);
                          });
                        },
                        itemBuilder: (BuildContext context, int index) {
                          final Salary salary = working[index];
                          return ListTile(
                            key: ValueKey<int>(salary.id),
                            title: Text(salary.name),
                            trailing: const Icon(Icons.drag_handle),
                          );
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: () async {
                            await ref
                                .read(appDatabaseProvider)
                                .reorderSalaries(
                                  working.map((Salary s) => s.id).toList(),
                                );
                            if (sheetContext.mounted) {
                              Navigator.of(sheetContext).pop();
                            }
                          },
                          child: const Text('保存顺序'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _SalaryCard extends ConsumerWidget {
  const _SalaryCard({required this.salary});

  final Salary salary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Color primary = Theme.of(context).colorScheme.primary;
    return GlassCard(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<bool>(builder: (_) => SalaryAddPage(salary: salary)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Row(
              children: <Widget>[
                Flexible(
                  child: Text(
                    salary.name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.titleColor,
                    ),
                  ),
                ),
                if (salary.isOvertime) ...<Widget>[
                  const SizedBox(width: 6),
                  StatusTag(label: '加班', color: primary, filled: true),
                ],
                if (salary.isDefault) ...<Widget>[
                  const SizedBox(width: 6),
                  const StatusTag(label: '默认', color: AppTheme.subtitleColor),
                ],
              ],
            ),
          ),
          Text(
            formatMoney(salary.rate),
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: primary,
            ),
          ),
          const SizedBox(width: 2),
          Text(
            salary.type.rateUnit,
            style: TextStyle(fontSize: 12, color: primary),
          ),
        ],
      ),
    );
  }
}