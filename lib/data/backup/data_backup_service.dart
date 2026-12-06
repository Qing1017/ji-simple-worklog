import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Rect;

import 'package:csv/csv.dart';
import 'package:drift/drift.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/date_x.dart';
import '../../core/duration.dart';
import '../../core/enums.dart';
import '../../core/setting_keys.dart';
import '../database/app_daos.dart';
import '../database/app_database.dart';

/// 备份文件格式版本。以后表结构变化时 +1，并在 [importBackupJson] 里做兼容。
const int kBackupVersion = 1;

/// 导出结果：文件 + 里面有多少条业务数据（用于提示）。
class BackupFile {
  const BackupFile({required this.file, required this.recordCount});

  final File file;
  final int recordCount;
}

/// 导入结果：各表实际新增了多少行，以及因重复被跳过了多少行。
class ImportResult {
  const ImportResult({
    required this.salaries,
    required this.timeEntries,
    required this.adjustments,
    required this.projects,
    this.skipped = 0,
  });

  final int salaries;
  final int timeEntries;
  final int adjustments;
  final int projects;

  /// 按「内容相同」判定为已存在、没有重复插入的行数。
  final int skipped;

  int get total => salaries + timeEntries + adjustments + projects;
}

String _stamp() {
  final DateTime now = DateTime.now();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${now.year}${two(now.month)}${two(now.day)}_'
      '${two(now.hour)}${two(now.minute)}${two(now.second)}';
}

// ---------------------------------------------------------------------------
// 导出
// ---------------------------------------------------------------------------

/// 全量 JSON 备份：Salary / TimeEntry / AllowanceDeduction / Settings / Project。
///
/// Project 也要带上：TimeEntry 的 project_id 是外键，缺了项目就重建不了。
Future<BackupFile> exportBackupJson(AppDatabase db) async {
  final List<Salary> salaries = await db.select(db.salaries).get();
  final List<TimeEntry> timeEntries = await db.select(db.timeEntries).get();
  final List<AllowanceDeduction> allowances = await db
      .select(db.allowanceDeductions)
      .get();
  final List<SettingEntry> settings = await db.select(db.settingEntries).get();
  final List<Project> projects = await db.select(db.projects).get();

  final Map<String, dynamic> payload = <String, dynamic>{
    'version': kBackupVersion,
    'app': 'ji_simple_worklog',
    'exportedAt': DateTime.now().toUtc().toIso8601String(),
    'data': <String, dynamic>{
      'projects': <Map<String, dynamic>>[
        for (final Project p in projects) p.toJson(),
      ],
      'salaries': <Map<String, dynamic>>[
        for (final Salary s in salaries) s.toJson(),
      ],
      'timeEntries': <Map<String, dynamic>>[
        for (final TimeEntry e in timeEntries) e.toJson(),
      ],
      'allowances': <Map<String, dynamic>>[
        for (final AllowanceDeduction a in allowances) a.toJson(),
      ],
      'settings': <Map<String, dynamic>>[
        for (final SettingEntry s in settings)
          <String, dynamic>{'key': s.key, 'value': s.value},
      ],
    },
  };

  final Directory dir = await getTemporaryDirectory();
  final File file = File('${dir.path}/backup_${_stamp()}.json');
  await file.writeAsString(
    const JsonEncoder.withIndent('  ').convert(payload),
    flush: true,
  );

  return BackupFile(
    file: file,
    recordCount: salaries.length + timeEntries.length + allowances.length,
  );
}

/// CSV 只导出工时流水（给人看/给 Excel 算），不承担备份职责。
Future<BackupFile> exportRecordsCsv(AppDatabase db) async {
  final List<TimeEntry> entries = await db.select(db.timeEntries).get();
  final List<Salary> salaries = await db.select(db.salaries).get();
  final List<Project> projects = await db.select(db.projects).get();

  final Map<int, Salary> salaryById = <int, Salary>{
    for (final Salary s in salaries) s.id: s,
  };
  final Map<int, String> projectName = <int, String>{
    for (final Project p in projects) p.id: p.name,
  };

  // 按日期正序，导出后一眼能看出时间线
  entries.sort((TimeEntry a, TimeEntry b) => a.date.compareTo(b.date));

  final List<List<dynamic>> rows = <List<dynamic>>[
    <String>['日期', '薪水', '计薪方式', '时长(分钟)', '工时', '金额(元)', '备注', '结算状态', '项目'],
    for (final TimeEntry e in entries)
      <String>[
        dateLabel(e.date),
        salaryById[e.salaryId]?.name ?? '已删除的薪水',
        salaryById[e.salaryId]?.type.label ?? '',
        e.durationMinutes.toString(),
        salaryById[e.salaryId]?.type.isPiece ?? false
            ? '${e.durationMinutes}件'
            : formatHoursShort(e.durationMinutes),
        e.amount.toStringAsFixed(2),
        e.note ?? '',
        e.isSettled ? '已结算' : '待结算',
        e.projectId == null ? '未分类' : (projectName[e.projectId] ?? '未分类'),
      ],
  ];

  final String csv = Csv().encode(rows);
  final Directory dir = await getTemporaryDirectory();
  final File file = File('${dir.path}/records_${_stamp()}.csv');
  // BOM 让 Excel 正确识别 UTF-8 中文
  await file.writeAsString('\uFEFF$csv', flush: true);

  return BackupFile(file: file, recordCount: entries.length);
}

/// 调起系统分享面板。
Future<ShareResult> shareBackupFile(
  File file, {
  required String subject,
  Rect? origin,
}) {
  return SharePlus.instance.share(
    ShareParams(
      files: <XFile>[XFile(file.path)],
      subject: subject,
      text: subject,
      sharePositionOrigin: origin,
    ),
  );
}

// ---------------------------------------------------------------------------
// 导入
// ---------------------------------------------------------------------------

/// 从 JSON 备份导入（追加模式，所有 ID 重新生成）。
///
/// 规则：
/// 1. 只接受 .json，CSV 一律拒绝；
/// 2. 原 ID 全部丢弃，插入后建立「旧 ID → 新 ID」映射，再修外键；
/// 3. 整段包在 transaction 里，任何一条失败都整体回滚；
/// 4. Settings 只恢复 theme_color（背景图路径、运行中的计时器不属于可迁移数据）。
Future<ImportResult> importBackupJson(
  AppDatabase db, {
  required String fileName,
  required String jsonText,
}) async {
  if (!fileName.toLowerCase().endsWith('.json')) {
    throw const FormatException('只支持导入 .json 备份文件，CSV 无法恢复表之间的关联');
  }
  if (jsonText.trim().isEmpty) {
    throw const FormatException('文件内容为空');
  }

  final dynamic decoded = jsonDecode(jsonText);
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('备份文件格式不正确');
  }

  final int version = _asInt(decoded['version'], 'version');
  if (version > kBackupVersion) {
    throw FormatException(
      '备份版本($version)高于当前 App 支持的版本($kBackupVersion)，请升级 App',
    );
  }

  final Map<String, dynamic> data = _asMap(
    decoded['data'],
    'data',
    allowNull: false,
  )!;

  final List<dynamic> projectRows = _asList(data['projects'], 'projects');
  final List<dynamic> salaryRows = _asList(data['salaries'], 'salaries');
  final List<dynamic> entryRows = _asList(data['timeEntries'], 'timeEntries');
  final List<dynamic> allowanceRows = _asList(data['allowances'], 'allowances');

  final ImportResult result = await db.transaction<ImportResult>(() async {
    int skipped = 0;
    int addedSalaries = 0;
    int addedEntries = 0;
    int addedAdjustments = 0;
    int addedProjects = 0;

    // ---- 1. 项目：同名复用 ------------------------------------------------
    final Map<int, int> projectIdMap = <int, int>{};
    final Map<String, int> projectByName = <String, int>{};
    for (final Project p in await db.select(db.projects).get()) {
      projectByName[p.name] = p.id;
    }
    for (final dynamic raw in projectRows) {
      final Map<String, dynamic> row = _asMap(
        raw,
        'project',
        allowNull: false,
      )!;
      final int oldId = _asInt(row['id'], 'project.id');
      final String name = _asString(row['name'], 'project.name');

      final int? existingId = projectByName[name];
      if (existingId != null) {
        projectIdMap[oldId] = existingId;
        continue;
      }

      final int newId = await db.into(db.projects).insert(
            ProjectsCompanion.insert(
              name: name,
              isCurrent: const Value<bool>(false),
              recordCount: const Value<int>(0),
            ),
          );
      projectByName[name] = newId;
      projectIdMap[oldId] = newId;
      addedProjects++;
    }

    // ---- 2. 薪水：名称 + 计薪方式 + 费率 相同则复用 ------------------------
    final Map<int, int> salaryIdMap = <int, int>{};
    final Map<int, int> pendingBase = <int, int>{};
    final Map<String, int> salaryByKey = <String, int>{};
    String salaryKey(String name, SalaryType type, double rate) =>
        '${name.trim()}|${type.name}|${rate.toStringAsFixed(4)}';

    for (final Salary salary in await db.select(db.salaries).get()) {
      salaryByKey[salaryKey(salary.name, salary.type, salary.rate)] = salary.id;
    }

    for (final dynamic raw in salaryRows) {
      final Map<String, dynamic> row = _asMap(raw, 'salary', allowNull: false)!;
      final int oldId = _asInt(row['id'], 'salary.id');
      final int? oldBase = _asIntOrNull(row['baseSalaryId']);
      final String name = _asString(row['name'], 'salary.name');
      final SalaryType type = _salaryType(row['type']);
      final double rate = _asDouble(row['rate'], 'salary.rate');

      final int? existingId = salaryByKey[salaryKey(name, type, rate)];
      if (existingId != null) {
        salaryIdMap[oldId] = existingId;
        continue;
      }

      final int newId = await db.into(db.salaries).insert(
            SalariesCompanion.insert(
              name: name,
              type: type,
              rate: rate,
              salaryType: Value<SalaryKind>(_salaryKind(row['salaryType'])),
              calcType: Value<SalaryCalcType?>(_calcType(row['calcType'])),
              baseSalaryId: const Value<int?>(null),
              multiplier: Value<double?>(_asDoubleOrNull(row['multiplier'])),
              isDefault: Value<bool>(row['isDefault'] as bool? ?? false),
              sortOrder: Value<int>(_asIntOrNull(row['sortOrder']) ?? 0),
            ),
          );
      salaryByKey[salaryKey(name, type, rate)] = newId;
      salaryIdMap[oldId] = newId;
      addedSalaries++;
      if (oldBase != null) pendingBase[newId] = oldBase;
    }

    for (final MapEntry<int, int> pair in pendingBase.entries) {
      final int? newBase = salaryIdMap[pair.value];
      if (newBase == null) {
        throw const FormatException('倍数薪水引用的基础薪水在备份里缺失');
      }
      await (db.update(db.salaries)..where((t) => t.id.equals(pair.key)))
          .write(SalariesCompanion(baseSalaryId: Value<int?>(newBase)));
    }

    // ---- 3. 工时：同一天 + 同薪水 + 同时长 + 同金额 视为已存在 -------------
    for (final dynamic raw in entryRows) {
      final Map<String, dynamic> row = _asMap(raw, 'entry', allowNull: false)!;
      final int oldSalaryId = _asInt(row['salaryId'], 'entry.salaryId');
      final int? newSalaryId = salaryIdMap[oldSalaryId];
      if (newSalaryId == null) {
        throw const FormatException('有工时记录找不到对应薪水，已整体回滚');
      }

      final int? oldProjectId = _asIntOrNull(row['projectId']);
      int? newProjectId;
      if (oldProjectId != null) {
        newProjectId = projectIdMap[oldProjectId];
      }

      final DateTime date = _parseDate(row['date']);
      final int minutes = _asInt(row['durationMinutes'], 'entry.duration');
      final double amount = _asDouble(row['amount'], 'entry.amount');

      final bool exists = await (db.select(db.timeEntries)..where(
            (t) =>
                t.date.equals(date) &
                t.salaryId.equals(newSalaryId) &
                t.durationMinutes.equals(minutes) &
                t.amount.equals(amount),
          ))
          .getSingleOrNull() !=
          null;
      if (exists) {
        skipped++;
        continue;
      }

      await db.into(db.timeEntries).insert(
            TimeEntriesCompanion.insert(
              salaryId: newSalaryId,
              date: date,
              durationMinutes: minutes,
              amount: amount,
              isSettled: Value<bool>(row['isSettled'] as bool? ?? false),
              note: Value<String?>(row['note'] as String?),
              projectId: Value<int?>(newProjectId),
            ),
          );
      addedEntries++;
    }

    // ---- 4. 补扣：同一天 + 同名称 + 同类型 + 同金额 视为已存在 -------------
    for (final dynamic raw in allowanceRows) {
      final Map<String, dynamic> row = _asMap(
        raw,
        'allowance',
        allowNull: false,
      )!;
      final String name = _asString(row['name'], 'allowance.name');
      final AdjustmentType type = _adjustmentType(row['type']);
      final double amount = _asDouble(row['amount'], 'allowance.amount');
      final DateTime date = _parseDate(row['date']);

      final bool exists = await (db.select(db.allowanceDeductions)..where(
            (t) =>
                t.name.equals(name) &
                t.type.equalsValue(type) &
                t.amount.equals(amount) &
                t.date.equals(date),
          ))
          .getSingleOrNull() !=
          null;
      if (exists) {
        skipped++;
        continue;
      }

      await db.into(db.allowanceDeductions).insert(
            AllowanceDeductionsCompanion.insert(
              name: name,
              type: type,
              amount: amount,
              date: date,
              isHidden: Value<bool>(row['isHidden'] as bool? ?? false),
            ),
          );
      addedAdjustments++;
    }

    return ImportResult(
      salaries: addedSalaries,
      timeEntries: addedEntries,
      adjustments: addedAdjustments,
      projects: addedProjects,
      skipped: skipped,
    );
  });

  // 本机没有「当前项目」时默认选第一个，避免恢复后首页空日历。
  final List<Project> projects = await db.select(db.projects).get();
  if (projects.isNotEmpty && !projects.any((Project p) => p.isCurrent)) {
    await db.setCurrentProject(projects.first.id);
  }

  return result;
}

// ---------------------------------------------------------------------------
// 解析小工具：全部抛 FormatException，交给 transaction 回滚
// ---------------------------------------------------------------------------

Map<String, dynamic>? _asMap(
  dynamic value,
  String field, {
  required bool allowNull,
}) {
  if (value == null && allowNull) return null;
  if (value is Map<String, dynamic>) return value;
  throw FormatException('$field 字段类型错误');
}

List<dynamic> _asList(dynamic value, String field) {
  if (value is List<dynamic>) return value;
  throw FormatException('$field 字段类型错误');
}

int _asInt(dynamic value, String field) {
  if (value is int) return value;
  if (value is num && value == value.roundToDouble()) return value.toInt();
  throw FormatException('$field 字段类型错误');
}

int? _asIntOrNull(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return null;
}

double _asDouble(dynamic value, String field) {
  if (value is num) return value.toDouble();
  throw FormatException('$field 字段类型错误');
}

double? _asDoubleOrNull(dynamic value) {
  if (value is num) return value.toDouble();
  return null;
}

String _asString(dynamic value, String field) {
  if (value is String && value.isNotEmpty) return value;
  throw FormatException('$field 字段类型错误');
}

DateTime _parseDate(dynamic value) {
  DateTime parsed;
  if (value is int) {
    parsed = DateTime.fromMillisecondsSinceEpoch(value, isUtc: true);
  } else if (value is String) {
    parsed = DateTime.parse(value).toUtc();
  } else {
    throw const FormatException('date 字段类型错误');
  }
  return DateTime.utc(parsed.year, parsed.month, parsed.day);
}

SalaryType _salaryType(dynamic value) {
  final String name = value as String;
  for (final SalaryType type in SalaryType.values) {
    if (type.name == name) return type;
  }
  throw FormatException('未知的计薪方式：$name');
}

SalaryKind _salaryKind(dynamic value) {
  final String name = value as String? ?? SalaryKind.regular.name;
  for (final SalaryKind kind in SalaryKind.values) {
    if (kind.name == name) return kind;
  }
  return SalaryKind.regular;
}

SalaryCalcType? _calcType(dynamic value) {
  if (value == null) return null;
  final String name = value as String;
  for (final SalaryCalcType type in SalaryCalcType.values) {
    if (type.name == name) return type;
  }
  return null;
}

AdjustmentType _adjustmentType(dynamic value) {
  final String name = value as String;
  for (final AdjustmentType type in AdjustmentType.values) {
    if (type.name == name) return type;
  }
  throw FormatException('未知的补贴/扣款类型：$name');
}

/// 生成与导出文件内容完全一致的 JSON 字符串，供 WebDAV 直接上传。
Future<String> buildBackupJson(AppDatabase db) async {
  final BackupFile file = await exportBackupJson(db);
  try {
    return await file.file.readAsString();
  } finally {
    try {
      await file.file.delete();
    } catch (_) {
      // 临时文件删不掉不影响备份结果
    }
  }
}

