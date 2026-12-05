import 'dart:io';

void main() {
  // 1) DAO: 同名称 + 同类型 + 同一天 的查重（编辑时排除自身）
  final File dao = File('lib/data/database/app_daos.dart');
  String s = dao.readAsStringSync();
  const String anchor =
      "  Future<void> deleteAdjustment(int id) {\n"
      "    return (delete(allowanceDeductions)..where((t) => t.id.equals(id))).go();\n"
      "  }\n";
  if (!s.contains(anchor)) {
    stderr.writeln('DAO anchor not found');
    exit(1);
  }
  const String added = anchor +
      "\n  /// 查重：名称完全一致 + 类型一致 + 同一天（按自然日区间比较，忽略时分秒）。\n"
      "  /// [excludeId] 用于编辑场景，排除记录自身。\n"
      "  Future<bool> hasSameAdjustmentOnDay({\n"
      "    required String name,\n"
      "    required AdjustmentType type,\n"
      "    required DateTime date,\n"
      "    int? excludeId,\n"
      "  }) async {\n"
      "    final DateTime start = DateTime.utc(date.year, date.month, date.day);\n"
      "    final DateTime end = start.add(const Duration(days: 1));\n"
      "    final SimpleSelectStatement<\$AllowanceDeductionsTable, AllowanceDeduction> q =\n"
      "        select(allowanceDeductions)\n"
      "          ..where(\n"
      "            (t) =>\n"
      "                t.name.equals(name) &\n"
      "                t.type.equals(type) &\n"
      "                t.date.isBiggerOrEqualValue(start) &\n"
      "                t.date.isSmallerThanValue(end),\n"
      "          );\n"
      "    if (excludeId != null) {\n"
      "      q.where((t) => t.id.equals(excludeId).not());\n"
      "    }\n"
      "    return await q.getSingleOrNull() != null;\n"
      "  }\n";
  s = s.replaceFirst(anchor, added);
  dao.writeAsStringSync(s);

  // 2) 编辑器保存：防连点 + 先查后插 + 编辑排除自身 + 异常复位
  final File editor = File('lib/features/allowance/allowance_editor_sheet.dart');
  String e = editor.readAsStringSync();
  const String oldSave =
      "    setState(() => _saving = true);\n"
      "    final AppDatabase db = ref.read(appDatabaseProvider);\n"
      "\n"
      "    if (widget.adjustment == null) {\n"
      "      await db.insertAdjustment(\n"
      "        name: name,\n"
      "        type: _type,\n"
      "        amount: amount,\n"
      "        date: _date,\n"
      "      );\n"
      "    } else {\n"
      "      await db.updateAdjustmentRow(\n"
      "        origin: widget.adjustment!,\n"
      "        name: name,\n"
      "        type: _type,\n"
      "        amount: amount,\n"
      "        date: _date,\n"
      "      );\n"
      "    }\n"
      "    if (!mounted) return;\n"
      "    Navigator.of(context).pop();\n";
  if (!e.contains(oldSave)) {
    stderr.writeln('editor save anchor not found');
    exit(1);
  }
  const String newSave =
      "    if (_saving) return;\n"
      "    setState(() => _saving = true);\n"
      "    final AppDatabase db = ref.read(appDatabaseProvider);\n"
      "    try {\n"
      "      // 先查后插：同名称 + 同类型 + 同一天视为重复；编辑时排除自身。\n"
      "      final bool duplicated = await db.hasSameAdjustmentOnDay(\n"
      "        name: name,\n"
      "        type: _type,\n"
      "        date: _date,\n"
      "        excludeId: widget.adjustment?.id,\n"
      "      );\n"
      "      if (!mounted) return;\n"
      "      if (duplicated) {\n"
      "        _toast('当日已存在名为「\$name」的\${_type.label}，请勿重复添加');\n"
      "        return;\n"
      "      }\n"
      "      if (widget.adjustment == null) {\n"
      "        await db.insertAdjustment(\n"
      "          name: name,\n"
      "          type: _type,\n"
      "          amount: amount,\n"
      "          date: _date,\n"
      "        );\n"
      "      } else {\n"
      "        await db.updateAdjustmentRow(\n"
      "          origin: widget.adjustment!,\n"
      "          name: name,\n"
      "          type: _type,\n"
      "          amount: amount,\n"
      "          date: _date,\n"
      "        );\n"
      "      }\n"
      "      if (!mounted) return;\n"
      "      Navigator.of(context).pop();\n"
      "    } catch (error) {\n"
      "      if (mounted) _toast('保存失败：\$error');\n"
      "    } finally {\n"
      "      if (mounted) setState(() => _saving = false);\n"
      "    }\n";
  e = e.replaceFirst(oldSave, newSave);
  editor.writeAsStringSync(e);
  stdout.writeln('patched DAO + editor');
}
