import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/duration.dart';
import '../../core/enums.dart';
import '../../core/money.dart';
import '../../data/database/app_database.dart';
import '../../domain/payroll/payroll_calculator.dart';
import '../../providers/worklog_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_snack_bar.dart';

/// 批量打卡的四种计薪方式，与单条「工时打卡」保持一致。
enum BatchClockMode { hourly, daily, timeRange, piece }

extension _BatchModeX on BatchClockMode {
  String get label => switch (this) {
    BatchClockMode.hourly => '工时',
    BatchClockMode.daily => '日结',
    BatchClockMode.timeRange => '时间',
    BatchClockMode.piece => '计件',
  };

  SalaryType get salaryType => switch (this) {
    BatchClockMode.daily => SalaryType.daily,
    BatchClockMode.piece => SalaryType.piece,
    _ => SalaryType.hourly,
  };

  String get regularLabel => switch (this) {
    BatchClockMode.daily => '正班天数',
    BatchClockMode.piece => '正班件数',
    _ => '正班时长',
  };

  String get overtimeLabel => switch (this) {
    BatchClockMode.daily => '加班天数',
    BatchClockMode.piece => '加班件数',
    _ => '加班时长',
  };

  String get unit => switch (this) {
    BatchClockMode.hourly => '小时',
    BatchClockMode.daily => '天',
    BatchClockMode.piece => '件',
    BatchClockMode.timeRange => '小时',
  };
}

/// 批量设置表单的返回值：正班 / 加班两组参数，由页面按天展开写入。
class BatchEntryDraft {
  const BatchEntryDraft({
    required this.salaryId,
    required this.minutes,
    this.overtimeSalaryId,
    this.overtimeMinutes = 0,
    this.hasOvertime = false,
    this.onlyOvertime = false,
    this.settled = false,
    this.note,
  });

  final int salaryId;
  final int minutes;
  final int? overtimeSalaryId;
  final int overtimeMinutes;
  final bool hasOvertime;
  final bool onlyOvertime;
  final bool settled;
  final String? note;
}

/// 底部弹出「批量设置工时」表单，样式与工时页的打卡表单一致。
Future<BatchEntryDraft?> showBatchEntrySheet(
  BuildContext context, {
  required int dayCount,
}) {
  return showModalBottomSheet<BatchEntryDraft>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.35),
    builder: (BuildContext sheetContext) {
      return Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: _BatchEntrySheet(dayCount: dayCount),
      );
    },
  );
}

class _BatchEntrySheet extends ConsumerStatefulWidget {
  const _BatchEntrySheet({required this.dayCount});

  final int dayCount;

  @override
  ConsumerState<_BatchEntrySheet> createState() => _BatchEntrySheetState();
}

class _BatchEntrySheetState extends ConsumerState<_BatchEntrySheet> {
  final TextEditingController _note = TextEditingController();

  BatchClockMode _mode = BatchClockMode.hourly;
  Salary? _regularSalary;
  Salary? _overtimeSalary;
  int _minutes = 0;
  int _overtimeMinutes = 0;
  bool _hasOvertime = false;
  bool _onlyOvertime = false;
  bool _settled = false;
  TimeOfDay? _start;
  TimeOfDay? _end;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _applyDefaults());
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _toast(String message) => showAppSnackBar(context, message);

  void _applyDefaults() {
    if (!mounted || _onlyOvertime) return;
    final List<Salary> salaries =
        ref.read(salaryListProvider).valueOrNull ?? const <Salary>[];
    final List<Salary> candidates = salaries
        .where((Salary s) =>
            s.salaryType == SalaryKind.regular && s.type == _mode.salaryType)
        .toList();
    if (candidates.isEmpty) return;
    setState(() {
      _regularSalary ??= candidates.firstWhere(
        (Salary s) => s.isDefault,
        orElse: () => candidates.first,
      );
    });
  }

  // ───────────────────────────── 取值 ─────────────────────────────

  String _durationText(int minutes) => switch (_mode) {
    BatchClockMode.daily => '${_daysText(minutes)} 天',
    BatchClockMode.piece => '$minutes 件',
    _ => '${formatHoursShort(minutes)} 小时',
  };

  String _daysText(int minutes) {
    final double days = minutes / standardDailyMinutes;
    return days == days.roundToDouble()
        ? '${days.round()}'
        : days.toStringAsFixed(1);
  }

  int _toMinutes(double value) => switch (_mode) {
    BatchClockMode.hourly => (value * 60).round(),
    BatchClockMode.timeRange => (value * 60).round(),
    BatchClockMode.daily => (value * standardDailyMinutes).round(),
    BatchClockMode.piece => value.round(),
  };

  double _toInputValue(int minutes) => switch (_mode) {
    BatchClockMode.hourly => minutes / 60,
    BatchClockMode.timeRange => minutes / 60,
    BatchClockMode.daily => minutes / standardDailyMinutes,
    BatchClockMode.piece => minutes.toDouble(),
  };

  int _timeDiff() {
    final TimeOfDay? start = _start;
    final TimeOfDay? end = _end;
    if (start == null || end == null) return 0;
    int begin = start.hour * 60 + start.minute;
    int finish = end.hour * 60 + end.minute;
    if (finish < begin) finish += 24 * 60;
    return finish - begin;
  }

  // ───────────────────────────── 交互 ─────────────────────────────

  Future<double?> _numberSheet({
    required String title,
    required String unit,
    required double initial,
    required bool decimal,
  }) {
    // 0 时留空，只显示占位提示；直接点“确定”仍按 0 处理，不再预填一个 0。
    final TextEditingController controller = TextEditingController(
      text: initial <= 0
          ? ''
          : (initial == initial.roundToDouble()
              ? initial.round().toString()
              : initial.toStringAsFixed(1)),
    );
    return showModalBottomSheet<double>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        final Color primary = Theme.of(context).colorScheme.primary;
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(title,
                      style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.titleColor)),
                  const SizedBox(height: 18),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          controller: controller,
                          autofocus: true,
                          keyboardType: TextInputType.numberWithOptions(
                              decimal: decimal),
                          inputFormatters: <TextInputFormatter>[
                            FilteringTextInputFormatter.allow(
                                RegExp(decimal ? r'[0-9.]' : r'[0-9]')),
                          ],
                          style: const TextStyle(
                              fontSize: 28, fontWeight: FontWeight.w700),
                          decoration: const InputDecoration(
                              hintText: '0', border: InputBorder.none),
                        ),
                      ),
                      Text(unit,
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: primary)),
                    ],
                  ),
                  const Divider(height: 1),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 52,
                    child: FilledButton(
                      onPressed: () {
                        final String raw = controller.text.trim();
                        final double? parsed =
                            raw.isEmpty ? 0 : double.tryParse(raw);
                        Navigator.of(ctx).pop(parsed);
                      },
                      child: const Text('确定',
                          style: TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickDuration({required bool overtime}) async {
    final int current = overtime ? _overtimeMinutes : _minutes;
    final double? value = await _numberSheet(
      title: overtime ? _mode.overtimeLabel : _mode.regularLabel,
      unit: _mode.unit,
      initial: _toInputValue(current),
      decimal: _mode != BatchClockMode.piece,
    );
    if (value == null || value < 0) return;
    setState(() {
      if (overtime) {
        _overtimeMinutes = _toMinutes(value);
      } else {
        _minutes = _toMinutes(value);
      }
    });
  }

  Future<void> _pickSalary({required bool overtime}) async {
    final List<Salary> all =
        ref.read(salaryListProvider).valueOrNull ?? const <Salary>[];
    final List<Salary> candidates = overtime
        ? all.where((Salary s) => s.salaryType == SalaryKind.overtime).toList()
        : all
            .where((Salary s) =>
                s.salaryType == SalaryKind.regular &&
                s.type == _mode.salaryType)
            .toList();
    if (candidates.isEmpty) {
      _toast(overtime ? '还没有加班薪水，请先去薪水页添加' : '当前计薪方式还没有薪水');
      return;
    }
    final Salary? picked = await showModalBottomSheet<Salary>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext ctx) {
        return SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const SizedBox(height: 8),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.dividerColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 16, 20, 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('选择薪水',
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.titleColor)),
                ),
              ),
              for (final Salary salary in candidates)
                ListTile(
                  title: Text(salary.name,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    '${formatMoney(salary.rate)}${salary.type.rateUnit}'
                    '${salary.isDefault ? ' · 默认' : ''}',
                    style: const TextStyle(
                        fontSize: 12, color: AppTheme.subtitleColor),
                  ),
                  trailing: salary.id ==
                          (overtime ? _overtimeSalary?.id : _regularSalary?.id)
                      ? Icon(Icons.check_circle_rounded,
                          color: Theme.of(ctx).colorScheme.primary)
                      : null,
                  onTap: () => Navigator.of(ctx).pop(salary),
                ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
    if (picked == null) return;
    setState(() {
      if (overtime) {
        _overtimeSalary = picked;
      } else {
        _regularSalary = picked;
      }
    });
  }

  Future<void> _pickTime({required bool start}) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: start
          ? (_start ?? const TimeOfDay(hour: 9, minute: 0))
          : (_end ?? const TimeOfDay(hour: 18, minute: 0)),
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _start = picked;
      } else {
        _end = picked;
      }
      _minutes = _timeDiff();
    });
  }

  void _switchMode(BatchClockMode mode) {
    setState(() {
      _mode = mode;
      _minutes = 0;
      _overtimeMinutes = 0;
      _regularSalary = null;
      _overtimeSalary = null;
      _hasOvertime = false;
      _onlyOvertime = false;
      _start = null;
      _end = null;
    });
    _applyDefaults();
  }

  String? _validate() {
    if (_mode == BatchClockMode.timeRange && (_start == null || _end == null)) {
      return '请选择开始时间和结束时间';
    }
    if (_onlyOvertime) {
      if (_overtimeSalary == null) return '请选择加班薪水';
      return null;
    }
    if (_regularSalary == null) return '请选择正班薪水';
    if (_hasOvertime && _overtimeSalary == null) return '请选择加班薪水';
    return null;
  }

  Future<void> _submit() async {
    final String? error = _validate();
    if (error != null) {
      _toast(error);
      return;
    }
    if ((_onlyOvertime || _hasOvertime) && _overtimeMinutes == 0) {
      final bool? go = await showDialog<bool>(
        context: context,
        builder: (BuildContext ctx) => AlertDialog(
          title: const Text('加班时长为 0'),
          content: const Text('加班时长不能为0，请确认是否继续保存。'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('返回修改'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('仍然保存'),
            ),
          ],
        ),
      );
      if (go != true) return;
    }
    final String note = _note.text.trim();
    Navigator.of(context).pop<BatchEntryDraft>(BatchEntryDraft(
      salaryId: _onlyOvertime ? _overtimeSalary!.id : _regularSalary!.id,
      minutes: _onlyOvertime ? 0 : _minutes,
      overtimeSalaryId: _overtimeSalary?.id,
      overtimeMinutes: _overtimeMinutes,
      hasOvertime: _hasOvertime,
      onlyOvertime: _onlyOvertime,
      settled: _settled,
      note: note.isEmpty ? null : note,
    ));
  }

  // ───────────────────────────── UI ─────────────────────────────

  static const TextStyle _labelStyle = TextStyle(
    fontSize: 15,
    color: AppTheme.subtitleColor,
  );

  static const TextStyle _valueStyle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: AppTheme.titleColor,
  );

  Widget _row({required String label, required String value, VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: <Widget>[
            Text(label, style: _labelStyle),
            const Spacer(),
            Text(value, style: _valueStyle),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded,
                size: 18, color: AppTheme.subtitleColor),
          ],
        ),
      ),
    );
  }

  Widget _switchRow({
    required String label,
    required bool value,
    ValueChanged<bool>? onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          Text(label, style: _labelStyle),
          const Spacer(),
          Switch.adaptive(
            value: value,
            activeTrackColor: Theme.of(context).colorScheme.primary,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _modeTabs() {
    final Color primary = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppTheme.fieldFill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: <Widget>[
          for (final BatchClockMode mode in BatchClockMode.values)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _switchMode(mode),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _mode == mode ? primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    mode.label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: _mode == mode ? Colors.white : AppTheme.titleColor,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _form() {
    final bool showRegular = !_onlyOvertime;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (showRegular) ...<Widget>[
          if (_mode == BatchClockMode.timeRange) ...<Widget>[
            _row(
              label: '开始时间',
              value: _start == null ? '请选择' : _start!.format(context),
              onTap: () => _pickTime(start: true),
            ),
            _row(
              label: '结束时间',
              value: _end == null ? '请选择' : _end!.format(context),
              onTap: () => _pickTime(start: false),
            ),
            _row(
              label: '正班时长',
              value: _durationText(_minutes),
            ),
          ] else
            _row(
              label: _mode.regularLabel,
              value: _durationText(_minutes),
              onTap: () => _pickDuration(overtime: false),
            ),
          _row(
            label: '正班薪水',
            value: _regularSalary?.name ?? '请选择',
            onTap: () => _pickSalary(overtime: false),
          ),
        ],
        _switchRow(
          label: '是否加班',
          value: _hasOvertime,
          onChanged: (bool v) => setState(() {
            _hasOvertime = v;
            if (!v) _onlyOvertime = false;
          }),
        ),
        if (_hasOvertime) ...<Widget>[
          _row(
            label: _mode.overtimeLabel,
            value: _durationText(_overtimeMinutes),
            onTap: () => _pickDuration(overtime: true),
          ),
          _row(
            label: '加班薪水',
            value: _overtimeSalary?.name ?? '请选择',
            onTap: () => _pickSalary(overtime: true),
          ),
          _switchRow(
            label: '仅加班',
            value: _onlyOvertime,
            onChanged: (bool v) => setState(() {
              _onlyOvertime = v;
              if (v) _hasOvertime = true;
            }),
          ),
        ],
        _row(
          label: '备注',
          value: _note.text.isEmpty ? '请输入' : _note.text,
          onTap: () async {
            final TextEditingController controller =
                TextEditingController(text: _note.text);
            final String? text = await showDialog<String>(
              context: context,
              builder: (BuildContext ctx) => AlertDialog(
                title: const Text('备注'),
                content: TextField(
                  controller: controller,
                  autofocus: true,
                  maxLines: 3,
                  decoration: const InputDecoration(hintText: '例如：夜班、外勤'),
                ),
                actions: <Widget>[
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('取消'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.of(ctx).pop(controller.text),
                    child: const Text('确定'),
                  ),
                ],
              ),
            );
            if (text != null) setState(() => _note.text = text);
          },
        ),
        _switchRow(
          label: '已结算',
          value: _settled,
          onChanged: (bool v) => setState(() => _settled = v),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.dividerColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  const Expanded(
                    child: Text('批量设置工时',
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.titleColor)),
                  ),
                  Text('共 ${widget.dayCount} 天',
                      style: TextStyle(
                          fontSize: 14,
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w600)),
                ],
              ),
              const SizedBox(height: 14),
              _modeTabs(),
              const SizedBox(height: 6),
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: _form(),
              ),
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  Expanded(
                    child: SizedBox(
                      height: 52,
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.titleColor,
                          side: const BorderSide(color: AppTheme.dividerColor),
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusButton),
                          ),
                        ),
                        child: const Text('取消',
                            style: TextStyle(fontSize: 16)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: 52,
                      child: FilledButton(
                        onPressed: _submit,
                        child: Text('应用到 ${widget.dayCount} 天',
                            style: const TextStyle(
                                fontSize: 17, fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}