import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/date_x.dart';
import '../../core/duration.dart';
import '../../core/enums.dart';
import '../../core/money.dart';
import '../../data/database/app_daos.dart';
import '../../data/database/app_database.dart';
import '../../domain/payroll/payroll_calculator.dart';
import '../../providers/project_providers.dart';
import '../../providers/worklog_providers.dart';
import '../../theme/app_theme.dart';
import '../allowance/allowance_editor_sheet.dart';
import '../../widgets/app_snack_bar.dart';

/// 打卡弹窗的计薪模式（对应顶部 4 个 Tab）。
enum ClockMode { hourly, daily, timeRange, piece }

extension ClockModeX on ClockMode {
  String get label => switch (this) {
    ClockMode.hourly => '工时',
    ClockMode.daily => '日结',
    ClockMode.timeRange => '时间',
    ClockMode.piece => '计件',
  };

  SalaryType get salaryType => switch (this) {
    ClockMode.hourly => SalaryType.hourly,
    ClockMode.daily => SalaryType.daily,
    ClockMode.timeRange => SalaryType.hourly,
    ClockMode.piece => SalaryType.piece,
  };

  String get regularDurationLabel => switch (this) {
    ClockMode.hourly => '正班时长',
    ClockMode.daily => '正班天数',
    ClockMode.timeRange => '正班时长',
    ClockMode.piece => '正班件数',
  };

  String get overtimeDurationLabel => switch (this) {
    ClockMode.hourly => '加班时长',
    ClockMode.daily => '加班天数',
    ClockMode.timeRange => '加班时长',
    ClockMode.piece => '加班件数',
  };

  String get unit => switch (this) {
    ClockMode.hourly => '小时',
    ClockMode.daily => '天',
    ClockMode.timeRange => '小时',
    ClockMode.piece => '件',
  };
}

/// 打开打卡表单；返回用户最终保存的日期（取消/删除返回 null）。
Future<DateTime?> showEntryEditor(
  BuildContext context,
  WidgetRef ref, {
  DateTime? date,
  TimeEntry? entry,
}) {
  return showModalBottomSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (BuildContext sheetContext) {
      return Padding(
        // 键盘弹起时把整张表单顶上去，确认按钮不被遮住
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: EntryEditorSheet(initialDate: date, entry: entry),
      );
    },
  );
}

class EntryEditorSheet extends ConsumerStatefulWidget {
  const EntryEditorSheet({super.key, this.initialDate, this.entry});

  final DateTime? initialDate;
  final TimeEntry? entry;

  @override
  ConsumerState<EntryEditorSheet> createState() => _EntryEditorSheetState();
}

class _EntryEditorSheetState extends ConsumerState<EntryEditorSheet> {
  late DateTime _date;
  late ClockMode _mode;

  late final TextEditingController _note;

  Salary? _regularSalary;
  Salary? _overtimeSalary;

  int _regularMinutes = 0;
  int _overtimeMinutes = 0;

  bool _hasOvertime = false;
  bool _onlyOvertime = false;
  bool _saving = false;

  /// 编辑时发现原薪水已被删除：先照常展示，选中兜底薪水后提示一次。
  bool _salaryMissing = false;

  TimeOfDay? _startTime;
  TimeOfDay? _endTime;

  bool get _isEditing => widget.entry != null;

  @override
  void initState() {
    super.initState();
    final TimeEntry? entry = widget.entry;
    // 每次打开都是全新的 State：日期/备注/开关全部从 0 或传入的 entry 重建，
    // 不残留上一次打卡的临时状态。
    _date = utcDay(widget.initialDate ?? entry?.date ?? DateTime.now());
    _note = TextEditingController(text: entry?.note ?? '');
    _mode = ClockMode.hourly;
    _regularMinutes = entry?.durationMinutes ?? 0;

    if (entry != null) {
      final List<Salary> salaries =
          ref.read(salaryListProvider).valueOrNull ?? const <Salary>[];
      Salary? matched;
      for (final Salary salary in salaries) {
        if (salary.id == entry.salaryId) {
          matched = salary;
          break;
        }
      }
      if (matched == null) {
        // 薪水已被删除：不崩，交给 _applyDefaults 兜底默认薪水。
        _salaryMissing = true;
      } else {
        _mode = _modeOf(matched.type);
        if (matched.salaryType == SalaryKind.overtime) {
          // 这条记录本身就是加班行：按「仅加班」回填，保存时更新同一条。
          _onlyOvertime = true;
          _hasOvertime = true;
          _overtimeSalary = matched;
          _overtimeMinutes = entry.durationMinutes;
          _regularMinutes = 0;
        } else {
          _regularSalary = matched;
        }
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => _applyDefaults());
  }

  ClockMode _modeOf(SalaryType type) => switch (type) {
    SalaryType.hourly => ClockMode.hourly,
    SalaryType.daily => ClockMode.daily,
    SalaryType.piece => ClockMode.piece,
  };

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- helpers

  void _toast(String message) {
    showAppSnackBar(context, message);
  }

  String _durationText(int minutes) {
    // 0 是合法时长：显示成「0 小时 / 0 天 / 0 件」，不再提示「请选择」
    return switch (_mode) {
      ClockMode.daily => '${_daysText(minutes)} 天',
      ClockMode.piece => '$minutes 件',
      _ => '${formatHoursShort(minutes)} 小时',
    };
  }

  String _daysText(int minutes) {
    final double days = minutes / standardDailyMinutes;
    return days == days.roundToDouble()
        ? '${days.round()}'
        : days.toStringAsFixed(1);
  }

  int _toMinutes(double value) => switch (_mode) {
    ClockMode.hourly => (value * 60).round(),
    ClockMode.timeRange => (value * 60).round(),
    ClockMode.daily => (value * standardDailyMinutes).round(),
    ClockMode.piece => value.round(),
  };

  double _toInputValue(int minutes) => switch (_mode) {
    ClockMode.hourly => minutes / 60,
    ClockMode.timeRange => minutes / 60,
    ClockMode.daily => minutes / standardDailyMinutes,
    ClockMode.piece => minutes.toDouble(),
  };

  /// 默认选中当前模式下「默认薪水」或第一条。
  void _applyDefaults() {
    if (_onlyOvertime) return;
    final List<Salary> salaries =
        ref.read(salaryListProvider).valueOrNull ?? const <Salary>[];
    final List<Salary> candidates = salaries
        .where(
          (Salary s) =>
              s.salaryType == SalaryKind.regular && s.type == _mode.salaryType,
        )
        .toList();
    if (candidates.isEmpty) return;
    setState(() {
      _regularSalary ??= candidates.firstWhere(
        (Salary s) => s.isDefault,
        orElse: () => candidates.first,
      );
    });
    if (_salaryMissing) {
      _salaryMissing = false;
      _toast('原薪水已删除，已改用默认薪水');
    }
  }

  int _timeDiffMinutes() {
    final TimeOfDay? start = _startTime;
    final TimeOfDay? end = _endTime;
    if (start == null || end == null) return 0;
    int begin = start.hour * 60 + start.minute;
    int finish = end.hour * 60 + end.minute;
    if (finish < begin) finish += 24 * 60;
    return finish - begin;
  }

  // ---------------------------------------------------------------- pickers

  Future<void> _pickTime({required bool start}) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: start
          ? (_startTime ?? const TimeOfDay(hour: 9, minute: 0))
          : (_endTime ?? const TimeOfDay(hour: 18, minute: 0)),
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _startTime = picked;
      } else {
        _endTime = picked;
      }
      _regularMinutes = _timeDiffMinutes();
    });
  }

  Future<void> _pickDuration({required bool overtime}) async {
    final int current = overtime ? _overtimeMinutes : _regularMinutes;
    final double? value = await _showNumberSheet(
      title: overtime
          ? _mode.overtimeDurationLabel
          : _mode.regularDurationLabel,
      unit: _mode.unit,
      initial: _toInputValue(current),
      decimal: _mode != ClockMode.piece,
    );
    if (value == null || value < 0) return;
    final int minutes = _toMinutes(value);
    setState(() {
      if (overtime) {
        _overtimeMinutes = minutes;
      } else {
        _regularMinutes = minutes;
      }
    });
  }

  Future<double?> _showNumberSheet({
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
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.titleColor,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          controller: controller,
                          autofocus: true,
                          keyboardType: TextInputType.numberWithOptions(
                            decimal: decimal,
                          ),
                          inputFormatters: <TextInputFormatter>[
                            FilteringTextInputFormatter.allow(
                              RegExp(decimal ? r'[0-9.]' : r'[0-9]'),
                            ),
                          ],
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                          ),
                          decoration: const InputDecoration(
                            hintText: '0',
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                      Text(
                        unit,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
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
                      child: const Text(
                        '确定',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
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

  Future<void> _pickSalary({required bool overtime}) async {
    final List<Salary> salaries =
        ref.read(salaryListProvider).valueOrNull ?? const <Salary>[];
    final List<Salary> options = salaries.where((Salary s) {
      if (overtime) return s.salaryType == SalaryKind.overtime;
      return s.salaryType == SalaryKind.regular && s.type == _mode.salaryType;
    }).toList();

    if (options.isEmpty) {
      _toast(overtime ? '还没有加班薪水，请先到薪水页添加' : '当前模式没有可用薪水，请先到薪水页添加');
      return;
    }

    final Salary? picked = await showModalBottomSheet<Salary>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        return Container(
          margin: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                  child: Row(
                    children: <Widget>[
                      Text(
                        overtime ? '选择加班薪水' : '选择正班薪水',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.titleColor,
                        ),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.only(bottom: 12),
                    itemCount: options.length,
                    separatorBuilder: (_, __) =>
                        const Divider(height: 1, indent: 20, endIndent: 20),
                    itemBuilder: (BuildContext ctx, int index) {
                      final Salary salary = options[index];
                      final bool selected = overtime
                          ? salary.id == _overtimeSalary?.id
                          : salary.id == _regularSalary?.id;
                      return ListTile(
                        title: Text(
                          salary.name,
                          style: const TextStyle(fontSize: 17),
                        ),
                        subtitle: Text(
                          '${formatMoney(salary.rate)}${salary.type.rateUnit}',
                          style: TextStyle(
                            fontSize: 13,
                            color: Theme.of(ctx).colorScheme.primary,
                          ),
                        ),
                        trailing: selected
                            ? Icon(
                                Icons.check,
                                color: Theme.of(ctx).colorScheme.primary,
                              )
                            : null,
                        onTap: () => Navigator.of(ctx).pop(salary),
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

    if (picked == null) return;
    setState(() {
      if (overtime) {
        _overtimeSalary = picked;
      } else {
        _regularSalary = picked;
      }
    });
  }

  Future<void> _editNote() async {
    final TextEditingController controller = TextEditingController(
      text: _note.text,
    );
    final String? result = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('备注'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          minLines: 1,
          decoration: const InputDecoration(hintText: '请输入备注'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: const Text('确定'),
          ),
        ],
      ),
    );
    if (result == null) return;
    setState(() => _note.text = result.trim());
  }

  // ------------------------------------------------------------ validation

  String? _validate() {
    if (_mode == ClockMode.timeRange &&
        (_startTime == null || _endTime == null)) {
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

  Future<void> _save() async {
    if (_saving) return;
    final String? error = _validate();
    if (error != null) {
      _toast(error);
      return;
    }

    // 时长允许为 0；但「开了加班却没有加班时长」先提醒一次，用户确认后仍可保存
    if ((_onlyOvertime || _hasOvertime) && _overtimeMinutes == 0) {
      final bool? confirmed = await showDialog<bool>(
        context: context,
        builder: (BuildContext dialogContext) => AlertDialog(
          title: const Text('加班时长为 0'),
          content: const Text('加班时长不能为0，请确认是否继续保存。'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('返回修改'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('仍然保存'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    setState(() => _saving = true);
    final AppDatabase db = ref.read(appDatabaseProvider);
    final int? projectId = ref.read(currentProjectIdProvider);
    final String? note = _note.text.trim().isEmpty ? null : _note.text.trim();

    try {
      await db.transaction(() async {
        if (_onlyOvertime) {
          final Salary salary = _overtimeSalary!;
          final double amount = computeAmount(
            type: salary.type,
            rate: salary.rate,
            durationMinutes: _overtimeMinutes,
          );
          if (_isEditing) {
            // 编辑加班行：严格按主键更新，绝不新增
            await db.updateEntryRow(
              origin: widget.entry!,
              salaryId: salary.id,
              date: _date,
              durationMinutes: _overtimeMinutes,
              amount: amount,
              note: note,
              isSettled: false,
            );
          } else {
            await db.insertEntry(
              salaryId: salary.id,
              projectId: projectId,
              date: _date,
              durationMinutes: _overtimeMinutes,
              amount: amount,
              note: note,
              isSettled: false,
            );
          }
        } else {
          final Salary salary = _regularSalary!;
          // 金额按“当前选中的费率 × 当前时长”重算，不沿用旧 amount
          final double amount = computeAmount(
            type: salary.type,
            rate: salary.rate,
            durationMinutes: _regularMinutes,
          );
          if (_isEditing) {
            await db.updateEntryRow(
              origin: widget.entry!,
              salaryId: salary.id,
              date: _date,
              durationMinutes: _regularMinutes,
              amount: amount,
              note: note,
              isSettled: false,
            );
          } else {
            await db.insertEntry(
              salaryId: salary.id,
              projectId: projectId,
              date: _date,
              durationMinutes: _regularMinutes,
              amount: amount,
              note: note,
              isSettled: false,
            );
          }

          // 编辑单条记录时不再追加加班行；新建时仍支持“正班 + 加班”两条。
          if (_hasOvertime && !_isEditing) {
            final Salary overtime = _overtimeSalary!;
            final double overtimeAmount = computeAmount(
              type: overtime.type,
              rate: overtime.rate,
              durationMinutes: _overtimeMinutes,
            );
            await db.insertEntry(
              salaryId: overtime.id,
              projectId: projectId,
              date: _date,
              durationMinutes: _overtimeMinutes,
              amount: overtimeAmount,
              note: note,
              isSettled: false,
            );
          }
        }
      });
      if (!mounted) return;
      Navigator.of(context).pop(_date);
    } catch (error) {
      if (mounted) _toast('保存失败：$error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final TimeEntry? entry = widget.entry;
    if (entry == null) return;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('删除记录'),
        content: const Text('确定要删除这条工时记录吗？'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.danger),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await ref.read(appDatabaseProvider).deleteEntry(entry.id);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (error) {
      if (mounted) _toast('删除失败：$error');
    }
  }

  // ---------------------------------------------------------------- ui bits

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 8, 4),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              _isEditing ? '${ymdOf(_date)} 编辑工时' : '${ymdOf(_date)} 工时打卡',
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: AppTheme.titleColor,
              ),
            ),
          ),
          TextButton(
            onPressed: _isEditing ? _delete : () => _toast('打卡设置功能开发中'),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (_isEditing) const Icon(Icons.delete_outline, size: 18),
                if (_isEditing) const SizedBox(width: 4),
                Text(
                  _isEditing ? '删除' : '打卡设置',
                  style: TextStyle(
                    fontSize: 14,
                    color: _isEditing
                        ? AppTheme.danger
                        : Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 打卡方式只剩「工时」；这里换成三个并列的快捷动作：补贴 / 扣款 / 休息。
  Widget _quickActions() {
    final Color primary = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 2),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _quickAction(
              label: '补贴',
              icon: Icons.add_circle_outline,
              color: primary,
              onTap: () => _openAdjustment(AdjustmentType.allowance),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _quickAction(
              label: '扣款',
              icon: Icons.remove_circle_outline,
              color: AppTheme.danger,
              onTap: () => _openAdjustment(AdjustmentType.deduction),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _quickAction(
              label: '休息',
              icon: Icons.bedtime_outlined,
              color: AppTheme.subtitleColor,
              onTap: _clockRest,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openAdjustment(AdjustmentType type) async {
    await showAllowanceEditor(
      context,
      ref,
      initialType: type,
      initialMonth: monthStart(DateTime.now()),
    );
  }

  Future<void> _clockRest() async {
    final List<Salary> salaries =
        ref.read(salaryListProvider).valueOrNull ?? const <Salary>[];
    if (salaries.isEmpty) {
      _toast('请先添加一条薪水，再打卡休息');
      return;
    }
    final Salary salary = salaries.firstWhere(
      (Salary s) => s.isDefault,
      orElse: () => salaries.first,
    );
    try {
      await ref
          .read(appDatabaseProvider)
          .insertRestEntry(
            salaryId: salary.id,
            date: _date,
            projectId: ref.read(currentProjectIdProvider),
          );
      if (!mounted) return;
      _toast('已打卡 ${dateLabel(_date)} 休息');
      Navigator.of(context).pop();
    } catch (error) {
      if (mounted) _toast('打卡失败：$error');
    }
  }

  Widget _quickAction({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppTheme.fieldFill,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          height: 44,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(icon, size: 17, color: color),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _formRow({
    required String label,
    required String value,
    VoidCallback? onTap,
  }) {
    final bool empty = value == '请选择' || value == '请输入';
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        height: 54,
        child: Row(
          children: <Widget>[
            Text(
              label,
              style: const TextStyle(fontSize: 16, color: AppTheme.titleColor),
            ),
            const Spacer(),
            Text(
              value,
              style: TextStyle(
                fontSize: 16,
                color: empty ? AppTheme.subtitleColor : AppTheme.titleColor,
              ),
            ),
            if (onTap != null)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: AppTheme.subtitleColor.withValues(alpha: 0.7),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _switchRow({
    required String label,
    required bool value,
    required ValueChanged<bool>? onChanged,
  }) {
    final bool enabled = onChanged != null;
    return SizedBox(
      height: 54,
      child: Row(
        children: <Widget>[
          Text(
            label,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: enabled ? AppTheme.titleColor : AppTheme.subtitleColor,
            ),
          ),
          const Spacer(),
          Switch(
            value: value,
            onChanged: onChanged,
            activeTrackColor: Theme.of(context).colorScheme.primary,
            activeThumbColor: Colors.white,
            inactiveThumbColor: Colors.white,
            inactiveTrackColor: AppTheme.fieldFill,
            trackOutlineColor: WidgetStateProperty.resolveWith<Color?>(
              (Set<WidgetState> states) => states.contains(WidgetState.selected)
                  ? Colors.transparent
                  : AppTheme.dividerColor,
            ),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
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
          if (_mode == ClockMode.timeRange) ...<Widget>[
            _formRow(
              label: '开始时间',
              value: _startTime == null ? '请选择' : _startTime!.format(context),
              onTap: () => _pickTime(start: true),
            ),
            _formRow(
              label: '结束时间',
              value: _endTime == null ? '请选择' : _endTime!.format(context),
              onTap: () => _pickTime(start: false),
            ),
            _formRow(
              label: '正班时长',
              value: _durationText(_regularMinutes),
              onTap: null,
            ),
          ] else
            _formRow(
              label: _mode.regularDurationLabel,
              value: _durationText(_regularMinutes),
              onTap: () => _pickDuration(overtime: false),
            ),
          _formRow(
            label: '正班薪水',
            value: _regularSalary?.name ?? '请选择',
            onTap: () => _pickSalary(overtime: false),
          ),
        ],
        _switchRow(
          label: '是否加班',
          value: _hasOvertime,
          // 编辑单条记录时不允许再勾「加班」：否则一条记录变两条，语义不清。
          onChanged: _isEditing
              ? null
              : (bool value) {
                  setState(() {
                    _hasOvertime = value;
                    if (!value) {
                      // 关闭加班：连带关掉「仅加班」，并清空暂存的加班数据，
                      // 防止隐藏的旧值被错误提交。
                      _onlyOvertime = false;
                      _overtimeMinutes = 0;
                      _overtimeSalary = null;
                    }
                  });
                },
        ),
        if (!_isEditing)
          _switchRow(
            label: '仅加班',
            value: _onlyOvertime,
            onChanged: (bool value) {
              setState(() {
                _onlyOvertime = value;
                // 开「仅加班」必须同时开「是否加班」，只保留加班两行。
                if (value) _hasOvertime = true;
              });
            },
          ),
        // 加班行：只要「是否加班」或「仅加班」任一开启就展示。
        if (_hasOvertime || _onlyOvertime) ...<Widget>[
          const Divider(height: 1, color: AppTheme.dividerColor),
          _formRow(
            label: _mode.overtimeDurationLabel,
            value: _durationText(_overtimeMinutes),
            onTap: () => _pickDuration(overtime: true),
          ),
          _formRow(
            label: '加班薪水',
            value: _overtimeSalary?.name ?? '请选择',
            onTap: () => _pickSalary(overtime: true),
          ),
        ],
        _formRow(
          label: '备注',
          value: _note.text.isEmpty ? '请输入' : _note.text,
          onTap: _editNote,
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buttons() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      child: Row(
        children: <Widget>[
          Expanded(
            child: SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: _saving ? null : () => Navigator.of(context).pop(),
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.fieldFill,
                  foregroundColor: AppTheme.titleColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusButton),
                  ),
                ),
                child: const Text(
                  '取消',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                      )
                    : Text(
                        _isEditing ? '保存修改' : '确认',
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final double maxHeight = MediaQuery.sizeOf(context).height * 0.92;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _header(),
          _quickActions(),
          const SizedBox(height: 6),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
              child: _form(),
            ),
          ),
          _buttons(),
        ],
      ),
    );
  }
}
