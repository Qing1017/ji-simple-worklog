import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/date_x.dart';
import '../../core/enums.dart';
import '../../core/money.dart';

import '../../data/database/app_daos.dart';
import '../../data/database/app_database.dart';
import '../../theme/app_theme.dart';
import '../../providers/worklog_providers.dart';

import '../../widgets/app_snack_bar.dart';

Future<void> showAllowanceEditor(
  BuildContext context,
  WidgetRef ref, {
  AllowanceDeduction? adjustment,
  AdjustmentType? initialType,
  DateTime? initialMonth,
  bool manageMode = false,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (BuildContext sheetContext) {
      return Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: AllowanceEditorSheet(
          adjustment: adjustment,
          initialType: initialType,
          initialMonth: initialMonth,
          manageMode: manageMode,
        ),
      );
    },
  );
}

class AllowanceEditorSheet extends ConsumerStatefulWidget {
  const AllowanceEditorSheet({
    super.key,
    this.adjustment,
    this.initialType,
    this.initialMonth,
    this.manageMode = false,
  });

  final AllowanceDeduction? adjustment;
  final AdjustmentType? initialType;

  /// 补扣管理页专用：独立配色、金额主输入的全新布局；
  /// 工时打卡入口保持原来的经典布局。
  final bool manageMode;

  /// 新增时归属的月份（补扣页当前浏览月 / 首页日历月），统一落在该月 1 号。
  final DateTime? initialMonth;

  @override
  ConsumerState<AllowanceEditorSheet> createState() =>
      _AllowanceEditorSheetState();
}

class _AllowanceEditorSheetState extends ConsumerState<AllowanceEditorSheet> {
  late final TextEditingController _name;
  late final TextEditingController _amount;
  late AdjustmentType _type;
  late DateTime _date;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final AllowanceDeduction? item = widget.adjustment;
    _name = TextEditingController(text: item?.name ?? '');
    // 名称可能以空格开头/结尾：把光标放到末尾，回显时能看见（也能继续输入）
    _name.selection = TextSelection.collapsed(offset: _name.text.length);
    _amount = TextEditingController(
      text: item == null ? '' : item.amount.toStringAsFixed(2),
    );
    _type = item?.type ?? widget.initialType ?? AdjustmentType.allowance;
    // 补扣按「月」归属：编辑保留原日期；新增若目标月是本月就记今天
    // （这样“当日打卡详情”能按天查到），否则记目标月 1 号。
    final DateTime fallbackMonth =
        monthStart(widget.initialMonth ?? ref.read(allowanceMonthProvider));
    final DateTime now = DateTime.now();
    final bool inCurrentMonth =
        fallbackMonth.year == now.year && fallbackMonth.month == now.month;
    _date = utcDay(
      item?.date ?? (inCurrentMonth ? now : fallbackMonth),
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  /// 最近用过的补扣项目：按名称+类型去重，最多 8 个，最新在前。
  List<_RecentAllowance> get _recent {
    final List<AllowanceDeduction> all =
        ref.watch(allAdjustmentsProvider).valueOrNull ??
            const <AllowanceDeduction>[];
    final Set<String> seen = <String>{};
    final List<_RecentAllowance> items = <_RecentAllowance>[];
    for (final AllowanceDeduction item in all) {
      final String name = item.name;
      final String key = '${item.type.name}|${name.trim()}';
      if (name.trim().isEmpty || !seen.add(key)) continue;
      items.add(
        _RecentAllowance(
          name: name,
          type: item.type,
          amount: item.amount,
        ),
      );
      if (items.length >= 8) break;
    }
    return items;
  }

  /// 白底 + 极淡灰边，聚焦时描边变主色。
  InputDecoration _fieldDecoration(
    String label, {
    String? hint,
    String? suffix,
  }) {
    final OutlineInputBorder border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppTheme.radiusButton),
      borderSide: const BorderSide(color: AppTheme.dividerColor),
    );
    return InputDecoration(
      labelText: label,
      hintText: hint,
      suffixText: suffix,
      counterText: '',
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: BorderSide(
          color: Theme.of(context).colorScheme.primary,
          width: 1.4,
        ),
      ),
    );
  }

  Future<void> _save() async {
    // 名称原样入库：允许首尾空格、内部空格，甚至纯空格（列表里由 NameText 兜底显示 [空格]）
    final String name = _name.text;
    final double? amount = double.tryParse(_amount.text.trim());
    if (name.isEmpty) {
      _toast('请填写名称');
      return;
    }
    if (amount == null || amount <= 0) {
      _toast('请填写大于 0 的金额');
      return;
    }
    if (_saving) return;
    setState(() => _saving = true);
    final AppDatabase db = ref.read(appDatabaseProvider);
    try {
      if (widget.adjustment == null) {
        await db.insertAdjustment(
          name: name,
          type: _type,
          amount: amount,
          date: _date,
        );
      } else {
        await db.updateAdjustmentRow(
          origin: widget.adjustment!,
          name: name,
          type: _type,
          amount: amount,
          date: _date,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (error) {
      if (mounted) _toast('保存失败：$error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final AllowanceDeduction? item = widget.adjustment;
    if (item == null) return;
    await ref.read(appDatabaseProvider).deleteAdjustment(item.id);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  void _toast(String message) {
    showAppSnackBar(context, message);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: widget.manageMode
          ? _buildManage(context)
          : _buildClassic(context),
    );
  }

  Widget _buildClassic(BuildContext context) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              widget.adjustment == null ? '添加补扣' : '编辑补扣',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppTheme.titleColor,
              ),
            ),
            const SizedBox(height: 16),
            SegmentedButton<AdjustmentType>(
              segments: const <ButtonSegment<AdjustmentType>>[
                ButtonSegment<AdjustmentType>(
                  value: AdjustmentType.allowance,
                  label: Text('补贴'),
                  icon: Icon(Icons.add_circle_outline, size: 18),
                ),
                ButtonSegment<AdjustmentType>(
                  value: AdjustmentType.deduction,
                  label: Text('扣款'),
                  icon: Icon(Icons.remove_circle_outline, size: 18),
                ),
              ],
              selected: <AdjustmentType>{_type},
              onSelectionChanged: (Set<AdjustmentType> value) {
                setState(() => _type = value.first);
              },
            ),
            const SizedBox(height: 14),
            if (_recent.isNotEmpty) ...<Widget>[
              const Text(
                '常用项目（点击直接填入）',
                style: TextStyle(fontSize: 13, color: AppTheme.subtitleColor),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final _RecentAllowance item in _recent)
                    ActionChip(
                      avatar: Icon(
                        item.type.isAllowance
                            ? Icons.add_circle_outline
                            : Icons.remove_circle_outline,
                        size: 16,
                        color: item.type.isAllowance
                            ? Theme.of(context).colorScheme.primary
                            : AppTheme.danger,
                      ),
                      label: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 180),
                        child: Text(
                          '${item.name} · ${formatMoney(item.amount)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                      onPressed: () => setState(() {
                        _name.text = item.name;
                        _name.selection =
                            TextSelection.collapsed(offset: _name.text.length);
                        _amount.text = formatMoney(item.amount);
                        _amount.selection = TextSelection.collapsed(
                          offset: _amount.text.length,
                        );
                        _type = item.type;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 14),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              maxLength: 50,
              // 名称允许任意字符（含中英文空格）：不挂任何 inputFormatters，
              // 避免中文输入法在组词/候选阶段被过滤器吞掉空格。
              keyboardType: TextInputType.text,
              textInputAction: TextInputAction.next,
              maxLines: 1,
              minLines: 1,
              decoration: _fieldDecoration('名称', hint: '例如 餐补 / 迟到扣款'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              decoration: _fieldDecoration('金额', hint: '例如 300', suffix: '元'),
            ),
            const SizedBox(height: 20),
            Row(
              children: <Widget>[
                Expanded(
                  child: SizedBox(
                    height: 52,
                    child: OutlinedButton(
                      onPressed: _saving
                          ? null
                          : () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.titleColor,
                        side: const BorderSide(color: AppTheme.dividerColor),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            AppTheme.radiusButton,
                          ),
                        ),
                      ),
                      child: const Text('取消', style: TextStyle(fontSize: 16)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: SizedBox(
                    height: 52,
                    child: FilledButton(
                      onPressed: _saving ? null : _save,
                      child: Text(
                        _saving ? '保存中…' : '保存',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (widget.adjustment != null)
              Center(
                child: TextButton(
                  onPressed: _saving ? null : _delete,
                  style: TextButton.styleFrom(foregroundColor: AppTheme.danger),
                  child: const Text('删除这条记录'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Color _accentOf(BuildContext context) {
    return _type.isAllowance
        ? Theme.of(context).colorScheme.primary
        : AppTheme.danger;
  }

  Widget _buildManage(BuildContext context) {
    final Color accent = _accentOf(context);
    final String title = widget.adjustment == null
        ? (_type.isAllowance ? '添加补贴' : '添加扣款')
        : (_type.isAllowance ? '编辑补贴' : '编辑扣款');

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                title,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.titleColor,
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: _saving ? null : () => Navigator.of(context).pop(),
                icon: const Icon(
                  Icons.close,
                  size: 20,
                  color: AppTheme.subtitleColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: _TypeTile(
                  label: '补贴',
                  icon: Icons.add_circle_outline,
                  color: Theme.of(context).colorScheme.primary,
                  selected: _type.isAllowance,
                  onTap: () => setState(
                    () => _type = AdjustmentType.allowance,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _TypeTile(
                  label: '扣款',
                  icon: Icons.remove_circle_outline,
                  color: AppTheme.danger,
                  selected: !_type.isAllowance,
                  onTap: () => setState(
                    () => _type = AdjustmentType.deduction,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            decoration: BoxDecoration(
              color: AppTheme.fieldFill,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: accent.withValues(alpha: 0.18)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Text(
                  '¥',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _amount,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                    ],
                    style: TextStyle(
                      fontSize: 28,
                      height: 1.15,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                    decoration: const InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: '0.00',
                      hintStyle: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.subtitleColor,
                      ),
                    ),
                  ),
                ),
                const Text(
                  '元',
                  style: TextStyle(
                    fontSize: 14,
                    color: AppTheme.subtitleColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _name,
            maxLength: 50,
            keyboardType: TextInputType.text,
            textInputAction: TextInputAction.done,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: AppTheme.titleColor,
            ),
            decoration: InputDecoration(
              counterText: '',
              hintText: '名称，例如 餐补 / 迟到扣款',
              hintStyle: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w400,
                color: AppTheme.subtitleColor,
              ),
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: const UnderlineInputBorder(
                borderSide: BorderSide(color: AppTheme.dividerColor),
              ),
              enabledBorder: const UnderlineInputBorder(
                borderSide: BorderSide(color: AppTheme.dividerColor),
              ),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: accent, width: 1.6),
              ),
            ),
          ),
          if (_recent.isNotEmpty) ...<Widget>[
            const SizedBox(height: 18),
            const Text(
              '常用项目',
              style: TextStyle(fontSize: 12.5, color: AppTheme.subtitleColor),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final _RecentAllowance item in _recent)
                  ActionChip(
                    avatar: Icon(
                      item.type.isAllowance
                          ? Icons.add_circle_outline
                          : Icons.remove_circle_outline,
                      size: 16,
                      color: item.type.isAllowance
                          ? Theme.of(context).colorScheme.primary
                          : AppTheme.danger,
                    ),
                    label: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 180),
                      child: Text(
                        '${item.name} · ${formatMoney(item.amount)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    onPressed: () => setState(() {
                      _name.text = item.name;
                      _name.selection = TextSelection.collapsed(
                        offset: _name.text.length,
                      );
                      _amount.text = formatMoney(item.amount);
                      _amount.selection = TextSelection.collapsed(
                        offset: _amount.text.length,
                      );
                      _type = item.type;
                    }),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 26),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppTheme.radiusButton),
                ),
              ),
              child: Text(
                _saving ? '保存中…' : '保存',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          if (widget.adjustment != null)
            Center(
              child: TextButton(
                onPressed: _saving ? null : _delete,
                style: TextButton.styleFrom(foregroundColor: AppTheme.danger),
                child: const Text('删除这条记录'),
              ),
            ),
        ],
      ),
    );
  }
}

/// 补扣管理页的「补贴 / 扣款」二选一色块。
class _TypeTile extends StatelessWidget {
  const _TypeTile({
    required this.label,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? color : AppTheme.fieldFill,
      borderRadius: BorderRadius.circular(AppTheme.radiusButton),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusButton),
        onTap: onTap,
        child: Container(
          height: 52,
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(
                icon,
                size: 18,
                color: selected ? Colors.white : color,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : AppTheme.titleColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

}

class _RecentAllowance {
  const _RecentAllowance({
    required this.name,
    required this.type,
    required this.amount,
  });

  final String name;
  final AdjustmentType type;
  final double amount;
}
