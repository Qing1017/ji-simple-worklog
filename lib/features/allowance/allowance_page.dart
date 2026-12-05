import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/date_x.dart';
import '../../core/enums.dart';
import '../../core/money.dart';
import '../../core/text_display.dart';
import '../../data/database/app_daos.dart';
import '../../data/database/app_database.dart';
import '../../providers/worklog_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_snack_bar.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/name_text.dart';
import '../../widgets/status_tag.dart';
import '../worklog/widgets/month_picker_sheet.dart';
import 'allowance_editor_sheet.dart';

/// 补扣管理：不绑定日期，按「名称 + 类型 + 金额」聚合展示。
/// 同一组合只显示一条，右侧 + 可再记一笔（等同于快捷打卡）。
class AllowancePage extends ConsumerWidget {
  const AllowancePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<AllowanceDeduction> items =
        ref.watch(allowanceListProvider).valueOrNull ??
        const <AllowanceDeduction>[];
    final bool showHidden = ref.watch(allowanceShowHiddenProvider);
    final DateTime allowanceMonth = ref.watch(allowanceMonthProvider);
    final Color primary = Theme.of(context).colorScheme.primary;
    final List<_AllowanceGroup> groups = _groupAdjustments(items);

    // 补贴 / 扣款二次分化：各成一段，段头显示笔数与合计。
    final List<Widget> rows = <Widget>[];
    void addSection(
      String label,
      List<_AllowanceGroup> list,
      Color color,
    ) {
      if (list.isEmpty) return;
      final double total = list.fold<double>(
        0,
        (double sum, _AllowanceGroup g) => sum + g.amount * g.items.length,
      );
      rows.add(
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 8),
          child: Row(
            children: <Widget>[
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.titleColor,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '${list.length} 项',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.subtitleColor,
                ),
              ),
              const Spacer(),
              Text(
                '${label == '补贴' ? '+' : '-'}${formatYuan(total)}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      );
      for (final _AllowanceGroup group in list) {
        rows.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _AdjustmentGroupCard(group: group),
          ),
        );
      }
    }

    addSection(
      '补贴',
      groups.where((g) => g.type == AdjustmentType.allowance).toList(),
      primary,
    );
    addSection(
      '扣款',
      groups.where((g) => g.type == AdjustmentType.deduction).toList(),
      AppTheme.danger,
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('补扣管理'),
        actions: <Widget>[
          // 唯一的状态入口：眼睛图标切换「是否显示已隐藏项」
          IconButton(
            tooltip: showHidden ? '不再显示已隐藏的补扣' : '显示已隐藏的补扣',
            color: showHidden ? primary : AppTheme.subtitleColor,
            onPressed: () {
              ref.read(allowanceShowHiddenProvider.notifier).state =
                  !showHidden;
            },
            icon: Icon(
              showHidden ? Icons.visibility : Icons.visibility_off,
            ),
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: <Widget>[
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
            sliver: SliverToBoxAdapter(
              child: _AllowanceMonthBar(
                month: allowanceMonth,
                onPrev: () => _shiftMonth(ref, allowanceMonth, -1),
                onNext: () => _shiftMonth(ref, allowanceMonth, 1),
                onPick: () async {
                  final DateTime? picked = await showMonthPickerSheet(
                    context,
                    initialMonth: allowanceMonth,
                  );
                  if (picked != null) {
                    ref.read(allowanceMonthProvider.notifier).state =
                        monthStart(picked);
                  }
                },
              ),
            ),
          ),
          if (showHidden)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              sliver: SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.info_outline,
                        size: 14,
                        color: AppTheme.subtitleColor,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '正在显示已隐藏的记录（半透明），点右侧眼睛可恢复',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.subtitleColor.withValues(
                              alpha: 0.9,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (groups.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 72, bottom: 16),
                child: Center(
                  child: Text(
                    '暂无补贴或扣款记录',
                    style: TextStyle(
                      fontSize: 14,
                      color: AppTheme.subtitleColor,
                    ),
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              sliver: SliverList(
                delegate: SliverChildListDelegate(rows),
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 136),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: GlassCard(
                      onTap: () => showAllowanceEditor(
                        context,
                        ref,
                        initialType: AdjustmentType.allowance,
                        initialMonth: allowanceMonth,
                        manageMode: true,
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      child: Center(
                        child: Text(
                          '添加补贴',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GlassCard(
                      onTap: () => showAllowanceEditor(
                        context,
                        ref,
                        initialType: AdjustmentType.deduction,
                        initialMonth: allowanceMonth,
                        manageMode: true,
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      child: const Center(
                        child: Text(
                          '添加扣款',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.danger,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 按「名称 + 类型 + 金额」把记录聚合成一条；顺序沿用传入顺序（日期倒序）。
List<_AllowanceGroup> _groupAdjustments(List<AllowanceDeduction> items) {
  final Map<String, _AllowanceGroup> groups = <String, _AllowanceGroup>{};
  for (final AllowanceDeduction item in items) {
    final String key =
        '${item.type.name}|${item.name}|${item.amount.toStringAsFixed(2)}';
    groups
        .putIfAbsent(
          key,
          () => _AllowanceGroup(
            name: item.name,
            type: item.type,
            amount: item.amount,
          ),
        )
        .items
        .add(item);
  }
  return groups.values.toList(growable: false);
}

class _AllowanceGroup {
  _AllowanceGroup({
    required this.name,
    required this.type,
    required this.amount,
  });

  final String name;
  final AdjustmentType type;
  final double amount;
  final List<AllowanceDeduction> items = <AllowanceDeduction>[];

  AllowanceDeduction get latest => items.first;

  bool get allHidden => items.every((AllowanceDeduction e) => e.isHidden);
}

class _AdjustmentGroupCard extends ConsumerWidget {
  const _AdjustmentGroupCard({required this.group});

  final _AllowanceGroup group;

  /// 快捷打卡：再记一笔（名称/类型/金额沿用，日期取今天，仅作内部存储）。
  Future<void> _quickAdd(BuildContext context, WidgetRef ref) async {
    final AppDatabase db = ref.read(appDatabaseProvider);
    try {
      final DateTime month = monthStart(ref.read(allowanceMonthProvider));
      final DateTime now = DateTime.now();
      final bool inCurrentMonth =
          month.year == now.year && month.month == now.month;
      await db.insertAdjustment(
        name: group.name,
        type: group.type,
        amount: group.amount,
        date: utcDay(inCurrentMonth ? now : month),
      );
      if (!context.mounted) return;
      showAppSnackBar(
        context,
        '已记录一次「${displayName(group.name)}」',
      );
    } catch (error) {
      if (!context.mounted) return;
      showAppSnackBar(context, '记录失败：$error');
    }
  }

  /// 隐藏 / 恢复整组（同名称同类型同金额的所有记录）。
  Future<void> _setGroupHidden(
    BuildContext context,
    WidgetRef ref, {
    required bool hidden,
  }) async {
    final AppDatabase db = ref.read(appDatabaseProvider);

    try {
      for (final AllowanceDeduction item in group.items) {
        await db.setAdjustmentHidden(item.id, hidden: hidden);
      }
    } catch (error) {
      if (!context.mounted) return;
      showAppSnackBar(
        context,
        '操作失败：$error',
        duration: const Duration(seconds: 3),
      );
      return;
    }

    if (!context.mounted) return;
    showAppSnackBar(
      context,
      hidden
          ? '已隐藏「${displayName(group.name)}」'
          : '已恢复「${displayName(group.name)}」',
      duration: const Duration(seconds: 3),
      undoLabel: '撤销',
      onUndo: () {
        for (final AllowanceDeduction item in group.items) {
          unawaited(
            ref
                .read(appDatabaseProvider)
                .setAdjustmentHidden(item.id, hidden: !hidden),
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Color primary = Theme.of(context).colorScheme.primary;
    final Color tagColor = group.type.isAllowance ? primary : AppTheme.danger;
    final bool hidden = group.allHidden;
    final int count = group.items.length;

    final Widget card = GlassCard(
      onTap: () =>
          showAllowanceEditor(context, ref, adjustment: group.latest),
      padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Row(
              children: <Widget>[
                Flexible(
                  child: NameText(
                    group.name,
                    color: hidden
                        ? AppTheme.subtitleColor
                        : AppTheme.titleColor,
                  ),
                ),
                const SizedBox(width: 6),
                StatusTag(
                  label: group.type.label,
                  color: tagColor,
                  filled: true,
                ),
                if (count > 1) ...<Widget>[
                  const SizedBox(width: 6),
                  Text(
                    '×$count',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.subtitleColor,
                    ),
                  ),
                ],
                if (hidden) ...<Widget>[
                  const SizedBox(width: 6),
                  const StatusTag(label: '已隐藏', color: AppTheme.subtitleColor),
                ],
              ],
            ),
          ),
          const SizedBox(width: 4),
          Text(
            formatYuan(group.amount),
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: hidden ? primary.withValues(alpha: 0.45) : primary,
            ),
          ),
          IconButton(
            tooltip: '再记一笔',
            visualDensity: VisualDensity.compact,
            onPressed: hidden ? null : () => _quickAdd(context, ref),
            icon: Icon(
              Icons.add_circle_outline,
              size: 20,
              color: hidden ? AppTheme.dividerColor : primary,
            ),
          ),
          IconButton(
            tooltip: hidden ? '取消隐藏（恢复显示）' : '隐藏这条补扣',
            visualDensity: VisualDensity.compact,
            onPressed: () => _setGroupHidden(context, ref, hidden: !hidden),
            icon: Icon(
              hidden
                  ? Icons.remove_red_eye_outlined
                  : Icons.visibility_off_outlined,
              size: 20,
              color: hidden ? primary : AppTheme.subtitleColor,
            ),
          ),
        ],
      ),
    );

    // 已隐藏的记录整行降到 50% 透明度，一眼能区分
    return Opacity(opacity: hidden ? 0.5 : 1, child: card);
  }
}

void _shiftMonth(WidgetRef ref, DateTime month, int delta) {
  ref.read(allowanceMonthProvider.notifier).state =
      DateTime.utc(month.year, month.month + delta, 1);
}

class _AllowanceMonthBar extends StatelessWidget {
  const _AllowanceMonthBar({
    required this.month,
    required this.onPrev,
    required this.onNext,
    required this.onPick,
  });

  final DateTime month;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final Color primary = Theme.of(context).colorScheme.primary;
    return Row(
      children: <Widget>[
        IconButton(
          tooltip: '上个月',
          visualDensity: VisualDensity.compact,
          onPressed: onPrev,
          icon: const Icon(Icons.chevron_left,
              size: 22, color: AppTheme.subtitleColor),
        ),
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onPick,
            child: Center(
              child: Text(
                monthLabel(month),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: primary,
                ),
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: '下个月',
          visualDensity: VisualDensity.compact,
          onPressed: onNext,
          icon: const Icon(Icons.chevron_right,
              size: 22, color: AppTheme.subtitleColor),
        ),
      ],
    );
  }
}
