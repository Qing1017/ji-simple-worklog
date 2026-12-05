import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/enums.dart';
import '../../core/money.dart';
import '../../core/text_input.dart';
import '../../data/database/app_daos.dart';
import '../../data/database/app_database.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_snack_bar.dart';

Future<void> showSalaryEditor(
  BuildContext context,
  WidgetRef ref, {
  Salary? salary,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (BuildContext sheetContext) {
      return Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: SalaryEditorSheet(salary: salary),
      );
    },
  );
}

class SalaryEditorSheet extends ConsumerStatefulWidget {
  const SalaryEditorSheet({super.key, this.salary});

  final Salary? salary;

  @override
  ConsumerState<SalaryEditorSheet> createState() => _SalaryEditorSheetState();
}

class _SalaryEditorSheetState extends ConsumerState<SalaryEditorSheet> {
  late final TextEditingController _name;
  late final TextEditingController _rate;
  late SalaryType _type;
  late bool _isOvertime;
  late bool _isDefault;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final Salary? salary = widget.salary;
    _name = TextEditingController(text: salary?.name ?? '');
    _rate = TextEditingController(
      text: salary == null ? '' : formatMoney(salary.rate),
    );
    _type = salary?.type ?? SalaryType.hourly;
    _isOvertime = salary?.isOvertime ?? false;
    _isDefault = salary?.isDefault ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    _rate.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final String name = cleanUserText(_name.text);
    final double? rate = double.tryParse(_rate.text.trim());
    if (name.isEmpty) {
      _toast('请填写名称');
      return;
    }
    if (rate == null || rate <= 0) {
      _toast('请填写大于 0 的费率');
      return;
    }
    setState(() => _saving = true);
    final AppDatabase db = ref.read(appDatabaseProvider);

    if (widget.salary == null) {
      final int id = await db.createSalary(
        name: name,
        type: _type,
        rate: rate,
        salaryKind: _isOvertime ? SalaryKind.overtime : SalaryKind.regular,
        calcType: _isOvertime ? SalaryCalcType.fixed : null,
      );
      if (_isDefault) {
        await db.setDefaultSalary(id);
      }
    } else {
      await db.updateSalaryRow(
        origin: widget.salary!,
        name: name,
        type: _type,
        rate: rate,
        salaryKind: _isOvertime ? SalaryKind.overtime : SalaryKind.regular,
        calcType: _isOvertime ? SalaryCalcType.fixed : null,
      );
      if (_isDefault && !widget.salary!.isDefault) {
        await db.setDefaultSalary(widget.salary!.id);
      }
    }
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final Salary? salary = widget.salary;
    if (salary == null) return;
    final bool ok = await ref.read(appDatabaseProvider).deleteSalary(salary);
    if (!mounted) return;
    if (!ok) {
      _toast('这条薪水已被工时记录引用，不能删除');
      return;
    }
    Navigator.of(context).pop();
  }

  void _toast(String message) {
    showAppSnackBar(context, message);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              widget.salary == null ? '添加薪水' : '编辑薪水',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppTheme.titleColor,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              maxLength: 50,
              textInputAction: TextInputAction.next,
              inputFormatters: plainTextFormatters,
              decoration: const InputDecoration(
                labelText: '名称',
                hintText: '例如 1.5倍 / 白班',
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),
            SegmentedButton<SalaryType>(
              segments: <ButtonSegment<SalaryType>>[
                for (final SalaryType type in SalaryType.values)
                  ButtonSegment<SalaryType>(
                    value: type,
                    label: Text(type.label),
                  ),
              ],
              selected: <SalaryType>{_type},
              onSelectionChanged: (Set<SalaryType> value) {
                setState(() => _type = value.first);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _rate,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              decoration: InputDecoration(
                labelText: '费率',
                suffixText: _type.rateUnit,
                hintText: '例如 23.1',
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('加班费率', style: TextStyle(fontSize: 14)),
              subtitle: const Text(
                '打开后，这条薪水产生的工时计入“加班工时”',
                style: TextStyle(fontSize: 11, color: AppTheme.subtitleColor),
              ),
              value: _isOvertime,
              onChanged: (bool value) => setState(() => _isOvertime = value),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('设为默认', style: TextStyle(fontSize: 14)),
              subtitle: const Text(
                '补记工时时优先选中',
                style: TextStyle(fontSize: 11, color: AppTheme.subtitleColor),
              ),
              value: _isDefault,
              onChanged: (bool value) => setState(() => _isDefault = value),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? '保存中…' : '保存'),
            ),
            if (widget.salary != null)
              Center(
                child: TextButton(
                  onPressed: _saving ? null : _delete,
                  style: TextButton.styleFrom(foregroundColor: AppTheme.danger),
                  child: const Text('删除这条薪水'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
