import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/enums.dart';
import '../../core/money.dart';
import '../../core/text_input.dart';
import '../../data/database/app_daos.dart';
import '../../data/database/app_database.dart';
import '../../domain/payroll/payroll_calculator.dart';
import '../../domain/payroll/salary_rate.dart';
import '../../providers/worklog_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glass_card.dart';
import 'hourly_calculator_sheet.dart';
import '../../widgets/app_snack_bar.dart';

/// 参考图里的紫色“时薪计算器”按钮。
///
/// 这是唯一一处不随主题色走的颜色（参考图就是紫色），
/// 其余颜色仍然全部来自 AppTheme / colorScheme.primary。
const Color _calculatorAccent = Color(0xFF8B7BB8);

/// 全屏「添加/编辑薪水」页面。
///
/// 状态机：
///   salaryKind = regular  → 名称 / 薪水类型 / 时薪 / [计算器按钮]
///   salaryKind = overtime → 名称 / 薪水类型 / 计算类型
///       calcType = multiplier → 基础薪水 + 倍数
///       calcType = fixed      → 时薪
class SalaryAddPage extends ConsumerStatefulWidget {
  const SalaryAddPage({super.key, this.salary});

  /// 传 null 表示新增，传值表示编辑。
  final Salary? salary;

  @override
  ConsumerState<SalaryAddPage> createState() => _SalaryAddPageState();
}

/// 校验通过后的落库草稿（rate 已经算好）。
typedef _SalaryDraft = ({
  double rate,
  double? multiplier,
  int? baseSalaryId,
  SalaryCalcType? calcType,
});

class _SalaryAddPageState extends ConsumerState<SalaryAddPage> {
  late final TextEditingController _name;
  late final TextEditingController _rate;
  late final TextEditingController _multiplier;

  late SalaryType _type;
  late SalaryKind _kind;
  late SalaryCalcType _calcType;
  Salary? _base;

  bool _saving = false;

  bool get _isEditing => widget.salary != null;

  @override
  void initState() {
    super.initState();
    final Salary? salary = widget.salary;
    _name = TextEditingController(text: salary?.name ?? '');
    _rate = TextEditingController(
      text: salary == null ? '' : formatMoney(salary.rate),
    );
    _multiplier = TextEditingController(
      text: salary?.multiplier == null
          ? ''
          : formatSalaryMultiplier(salary!.multiplier!),
    );
    _type = salary?.type ?? SalaryType.hourly;
    _kind = salary?.salaryType ?? SalaryKind.regular;
    _calcType = salary?.calcType ?? SalaryCalcType.multiplier;

    // 编辑态回填基础薪水（需要异步读库）。
    final int? baseId = salary?.baseSalaryId;
    if (baseId != null) {
      Future<void>.microtask(() async {
        final Salary? base = await ref
            .read(appDatabaseProvider)
            .findSalary(baseId);
        if (mounted && base != null) {
          setState(() => _base = base);
        }
      });
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _rate.dispose();
    _multiplier.dispose();
    super.dispose();
  }

  void _toast(String message) {
    showAppSnackBar(context, message);
  }

  double? _parse(TextEditingController controller) {
    return double.tryParse(controller.text.trim());
  }

  /// 校验并计算最终要落库的字段。
  ///
  /// 返回 null 表示校验没过（已经 toast 过原因）。
  _SalaryDraft? _buildDraft() {
    final String name = cleanUserText(_name.text);
    if (name.isEmpty) {
      _toast('请填写名称');
      return null;
    }
    if (name.length > 50) {
      _toast('名称最多 50 个字');
      return null;
    }

    // 正班：直接用输入的费率。
    if (_kind.isRegular) {
      final double? input = _parse(_rate);
      if (input == null || input <= 0) {
        _toast('请填写大于 0 的${_type.label}');
        return null;
      }
      return (
        rate: round2(input),
        multiplier: null,
        baseSalaryId: null,
        calcType: null,
      );
    }

    // 加班 + 按倍数：用基础薪水推导，rate 只作为快照保存。
    if (_calcType == SalaryCalcType.multiplier) {
      final Salary? base = _base;
      if (base == null) {
        _toast('请选择基础薪水');
        return null;
      }
      if (!base.salaryType.isRegular) {
        _toast('基础薪水必须是正班薪水');
        return null;
      }
      final double? multiplier = _parse(_multiplier);
      if (multiplier == null || multiplier <= 0) {
        _toast('请填写大于 0 的倍数');
        return null;
      }
      return (
        rate: deriveMultiplierRate(base: base, multiplier: multiplier),
        multiplier: multiplier,
        baseSalaryId: base.id,
        calcType: SalaryCalcType.multiplier,
      );
    }

    // 加班 + 固定工时费：用户自己填费率。
    final double? input = _parse(_rate);
    if (input == null || input <= 0) {
      _toast('请填写大于 0 的${_type.label}');
      return null;
    }
    return (
      rate: round2(input),
      multiplier: null,
      baseSalaryId: null,
      calcType: SalaryCalcType.fixed,
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();

    final _SalaryDraft? draft = _buildDraft();
    if (draft == null) return;

    setState(() => _saving = true);
    final AppDatabase db = ref.read(appDatabaseProvider);
    try {
      if (_isEditing) {
        await db.updateSalaryRow(
          origin: widget.salary!,
          name: cleanUserText(_name.text),
          type: _type,
          rate: draft.rate,
          salaryKind: _kind,
          calcType: draft.calcType,
          baseSalaryId: draft.baseSalaryId,
          multiplier: draft.multiplier,
        );
      } else {
        await db.createSalary(
          name: cleanUserText(_name.text),
          type: _type,
          rate: draft.rate,
          salaryKind: _kind,
          calcType: draft.calcType,
          baseSalaryId: draft.baseSalaryId,
          multiplier: draft.multiplier,
        );
      }

      // salaryListProvider 是 StreamProvider，本来就会自动推送；
      // 这里再 invalidate 一次，保证依赖 salaryMap 的页面立刻重建。
      ref.invalidate(salaryMapProvider);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      _toast('保存失败：$error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// 时薪计算器：总工资 / 工作天数 / 每天工作时长，算完回填 [_rate]。
  Future<void> _openSalaryCalculator() async {
    final double? hourly = await showHourlyCalculatorSheet(context);
    if (!mounted || hourly == null) return;
    setState(() {
      _rate.text = formatMoney(hourly);
      _rate.selection = TextSelection.collapsed(offset: _rate.text.length);
    });
  }

  Future<void> _delete() async {
    final Salary? salary = widget.salary;
    if (salary == null) return;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('删除这条薪水？'),
        content: Text('「${salary.name}」删除后不可恢复，已被工时引用的薪水无法删除。'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.danger),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final bool ok = await ref.read(appDatabaseProvider).deleteSalary(salary);
    if (!mounted) return;
    if (!ok) {
      _toast('这条薪水已被工时记录引用，不能删除');
      return;
    }
    Navigator.of(context).pop(true);
  }

  Future<void> _pickBaseSalary() async {
    final List<Salary> all =
        ref.read(salaryListProvider).valueOrNull ?? const <Salary>[];
    final List<Salary> candidates = all
        .where(
          (Salary s) => s.salaryType.isRegular && s.id != widget.salary?.id,
        )
        .toList(growable: false);

    if (candidates.isEmpty) {
      _toast('还没有正班薪水，请先添加一条正班薪水');
      return;
    }

    final Salary? picked = await showModalBottomSheet<Salary>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.6,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(AppTheme.radiusCard),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 12, 10),
                  child: Row(
                    children: <Widget>[
                      const Expanded(
                        child: Text(
                          '选择基础薪水',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.titleColor,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        icon: const Icon(Icons.close, size: 20),
                        color: AppTheme.subtitleColor,
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    itemCount: candidates.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (BuildContext itemContext, int index) {
                      final Salary salary = candidates[index];
                      final bool active = salary.id == _base?.id;
                      return Material(
                        color: AppTheme.fieldFill,
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => Navigator.of(sheetContext).pop(salary),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    salary.name,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.titleColor,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${formatMoney(salary.rate)}${salary.type.rateUnit}',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(
                                      itemContext,
                                    ).colorScheme.primary,
                                  ),
                                ),
                                if (active) ...<Widget>[
                                  const SizedBox(width: 6),
                                  Icon(
                                    Icons.check_circle,
                                    size: 18,
                                    color: Theme.of(
                                      itemContext,
                                    ).colorScheme.primary,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (picked != null) setState(() => _base = picked);
  }

  @override
  Widget build(BuildContext context) {
    final Color primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      backgroundColor: AppTheme.canvas,
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(_isEditing ? '编辑' : '添加'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: <Widget>[
            GlassCard(
              radius: 14,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _FieldRow(
                    label: '名称',
                    child: _PlainTextField(
                      controller: _name,
                      hint: '请输入',
                      textInputAction: TextInputAction.next,
                    ),
                  ),
                  _SegmentRow<SalaryKind>(
                    label: '薪水类型',
                    values: const <SalaryKind>[
                      SalaryKind.regular,
                      SalaryKind.overtime,
                    ],
                    labels: const <String>['正班薪水', '加班薪水'],
                    selected: _kind,
                    onChanged: (SalaryKind value) {
                      setState(() {
                        _kind = value;
                        if (value.isOvertime &&
                            _calcType == SalaryCalcType.multiplier &&
                            _base == null) {
                          // 先清空，避免把上一次的倍数误当有效值。
                          _multiplier.clear();
                        }
                      });
                    },
                  ),
                  // 切换时只重建需要的那几行，配合 AnimatedSize 平滑撑开/收起。
                  AnimatedSize(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: _conditionalRows(),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusButton),
                  ),
                ),
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        '保存',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ),
            if (_kind.isRegular) ...<Widget>[
              const SizedBox(height: 12),
              SizedBox(
                height: 52,
                child: FilledButton(
                  onPressed: _openSalaryCalculator,
                  style: FilledButton.styleFrom(
                    backgroundColor: _calculatorAccent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        AppTheme.radiusButton,
                      ),
                    ),
                  ),
                  child: const Text(
                    '时薪不知道？用时薪计算器算下',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                  ),
                ),
              ),
            ],
            if (_isEditing) ...<Widget>[
              const SizedBox(height: 20),
              Center(
                child: TextButton(
                  onPressed: _delete,
                  style: TextButton.styleFrom(foregroundColor: AppTheme.danger),
                  child: const Text('删除这条薪水'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _conditionalRows() {
    if (_kind.isRegular) {
      return <Widget>[
        _FieldRow(
          label: _type.label,
          child: _PlainTextField(
            controller: _rate,
            hint: '请输入',
            keyboardType: TextInputType.numberWithOptions(decimal: true),
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
            ],
          ),
        ),
      ];
    }

    return <Widget>[
      _SegmentRow<SalaryCalcType>(
        label: '计算类型',
        values: const <SalaryCalcType>[
          SalaryCalcType.multiplier,
          SalaryCalcType.fixed,
        ],
        labels: const <String>['按倍数', '固定工时费'],
        selected: _calcType,
        onChanged: (SalaryCalcType value) => setState(() => _calcType = value),
      ),
      if (_calcType == SalaryCalcType.multiplier) ...<Widget>[
        _BaseSalaryRow(base: _base, onTap: _pickBaseSalary),
        _FieldRow(
          label: '倍数',
          child: _PlainTextField(
            controller: _multiplier,
            hint: '请输入',
            keyboardType: TextInputType.numberWithOptions(decimal: true),
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
            ],
          ),
        ),
      ] else
        _FieldRow(
          label: _type.label,
          child: _PlainTextField(
            controller: _rate,
            hint: '请输入',
            keyboardType: TextInputType.numberWithOptions(decimal: true),
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
            ],
          ),
        ),
    ];
  }
}

/// 左侧固定文案、右侧控件的表单行。
class _FieldRow extends StatelessWidget {
  const _FieldRow({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(fontSize: 16, color: AppTheme.titleColor),
          ),
          const SizedBox(width: 16),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// 右侧无边框输入框（提示词右对齐）。
class _PlainTextField extends StatelessWidget {
  const _PlainTextField({
    required this.controller,
    required this.hint,
    this.keyboardType,
    this.inputFormatters,
    this.textInputAction,
  });

  final TextEditingController controller;
  final String hint;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final TextInputAction? textInputAction;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters ?? plainTextFormatters,
      textInputAction: textInputAction,
      textAlign: TextAlign.right,
      style: const TextStyle(fontSize: 16, color: AppTheme.titleColor),
      decoration: InputDecoration(
        isDense: true,
        border: InputBorder.none,
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 16, color: AppTheme.subtitleColor),
      ),
    );
  }
}

/// 左侧文案 + 右侧分段选择器。
class _SegmentRow<T> extends StatelessWidget {
  const _SegmentRow({
    required this.label,
    required this.values,
    required this.labels,
    required this.selected,
    required this.onChanged,
  });

  final String label;
  final List<T> values;
  final List<String> labels;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(fontSize: 16, color: AppTheme.titleColor),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: AppTheme.fieldFill,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    for (int i = 0; i < values.length; i++)
                      _SegmentItem(
                        label: labels[i],
                        active: values[i] == selected,
                        onTap: () => onChanged(values[i]),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentItem extends StatelessWidget {
  const _SegmentItem({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color primary = Theme.of(context).colorScheme.primary;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: active ? primary : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: active ? FontWeight.w600 : FontWeight.w400,
            color: active ? Colors.white : AppTheme.titleColor,
          ),
        ),
      ),
    );
  }
}

/// 基础薪水选择行（点击弹出底部弹窗）。
class _BaseSalaryRow extends StatelessWidget {
  const _BaseSalaryRow({required this.base, required this.onTap});

  final Salary? base;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: <Widget>[
            const Text(
              '基础薪水',
              style: TextStyle(fontSize: 16, color: AppTheme.titleColor),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                base == null
                    ? '请选择'
                    : '${base!.name}（${formatMoney(base!.rate)}${base!.type.rateUnit}）',
                textAlign: TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  color: base == null
                      ? AppTheme.subtitleColor
                      : AppTheme.titleColor,
                ),
              ),
            ),
            const Icon(
              Icons.chevron_right,
              size: 18,
              color: AppTheme.subtitleColor,
            ),
          ],
        ),
      ),
    );
  }
}
