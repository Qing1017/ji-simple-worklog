import 'dart:io';

void main() {
  final File file = File('lib/features/allowance/allowance_editor_sheet.dart');
  String text = file.readAsStringSync();

  // 1) 公开入口增加 manageMode，并透传。
  text = text.replaceFirst(
    "  AdjustmentType? initialType,\n  DateTime? initialMonth,\n}) {",
    "  AdjustmentType? initialType,\n  DateTime? initialMonth,\n  bool manageMode = false,\n}) {",
  );
  text = text.replaceFirst(
    "          initialType: initialType,\n          initialMonth: initialMonth,\n        ),",
    "          initialType: initialType,\n          initialMonth: initialMonth,\n          manageMode: manageMode,\n        ),",
  );

  // 2) Widget 构造参数 + 字段。
  text = text.replaceFirst(
    "    this.adjustment,\n    this.initialType,\n    this.initialMonth,\n  });",
    "    this.adjustment,\n    this.initialType,\n    this.initialMonth,\n    this.manageMode = false,\n  });",
  );
  text = text.replaceFirst(
    "  final AdjustmentType? initialType;\n",
    "  final AdjustmentType? initialType;\n\n"
        "  /// 补扣管理页专用：独立配色、金额主输入的全新布局；\n"
        "  /// 工时打卡入口保持原来的经典布局。\n"
        "  final bool manageMode;\n",
  );

  // 3) build 分流。
  text = text.replaceFirst(
    "  @override\n  Widget build(BuildContext context) {",
    "  @override\n  Widget build(BuildContext context) {\n"
        "    return SafeArea(\n"
        "      top: false,\n"
        "      child: widget.manageMode\n"
        "          ? _buildManage(context)\n"
        "          : _buildClassic(context),\n"
        "    );\n"
        "  }\n\n"
        "  Widget _buildClassic(BuildContext context) {",
  );

  // 4) 新布局插在 _RecentAllowance 之前。
  const String manage = r'''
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

''';

  text = text.replaceFirst('class _RecentAllowance {', manage + 'class _RecentAllowance {');

  file.writeAsStringSync(text);
  stdout.writeln('patched allowance_editor_sheet.dart');
}