import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/enums.dart';

part 'app_database.g.dart';

@TableIndex(name: 'idx_time_entries_date', columns: {#date})
@TableIndex(name: 'idx_time_entries_salary', columns: {#salaryId})
@TableIndex(name: 'idx_time_entries_project', columns: {#projectId})
class TimeEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get salaryId => integer().references(Salaries, #id)();
  IntColumn get projectId => integer().nullable().references(
    Projects,
    #id,
    onDelete: KeyAction.setNull,
  )();
  DateTimeColumn get date => dateTime()();
  IntColumn get durationMinutes => integer()();
  RealColumn get amount => real()();
  BoolColumn get isSettled => boolean().withDefault(const Constant(false))();
  TextColumn get note => text().nullable()();
}

/// 工时项目（对应“记工时项目”底部弹窗）。
///
/// [isCurrent] 全局最多只有一个 true，由部分唯一索引
/// `idx_projects_current` 在数据库层兜底保证。
/// [recordCount] 是缓存的记录条数，由触发器在 time_entries
/// 增删/改 project_id 时自动维护，读取时无需实时 COUNT。
class Projects extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 50)();
  BoolColumn get isCurrent => boolean().withDefault(const Constant(false))();
  IntColumn get recordCount => integer().withDefault(const Constant(0))();

  @override
  List<String> get customConstraints => const <String>[
    'CHECK (record_count >= 0)',
  ];
}

class Salaries extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 50)();
  TextColumn get type => textEnum<SalaryType>()();
  RealColumn get rate => real()();

  /// 正班 / 加班，取代旧的 `is_overtime`。
  TextColumn get salaryType =>
      textEnum<SalaryKind>().withDefault(const Constant<String>('regular'))();

  /// 仅加班薪水有意义：按倍数 / 固定费用。
  TextColumn get calcType => textEnum<SalaryCalcType>().nullable()();

  /// 按倍数计价时，指向作为基准的正班薪水。
  IntColumn get baseSalaryId => integer().nullable().references(
    Salaries,
    #id,
    onDelete: KeyAction.setNull,
  )();

  /// 倍数，例如 1.5。仅 [SalaryCalcType.multiplier] 时使用。
  RealColumn get multiplier => real().nullable()();

  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

class AllowanceDeductions extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 50)();
  TextColumn get type => textEnum<AdjustmentType>()();
  RealColumn get amount => real()();

  /// 绑定到具体哪一天（存当地日期的 UTC 零点）。
  DateTimeColumn get date => dateTime()();

  /// 是否隐藏：只是状态位，绝不删除数据。
  /// 默认 false，历史数据迁移后全部可见。
  BoolColumn get isHidden => boolean().withDefault(const Constant(false))();
}

class SettingEntries extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{key};
}

@DriftDatabase(
  tables: <Type>[
    Salaries,
    Projects,
    TimeEntries,
    AllowanceDeductions,
    SettingEntries,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) => m.createAll(),
    onUpgrade: (Migrator m, int from, int to) async {
      if (from < 2) {
        await m.createTable(projects);
        await m.addColumn(timeEntries, timeEntries.projectId);
        // 回填缓存条数（历史记录默认未分类，这里通常是 0）
        await customStatement(
          'UPDATE projects SET record_count = '
          '(SELECT COUNT(*) FROM time_entries WHERE time_entries.project_id = projects.id)',
        );
      }
      if (from < 3) {
        await m.addColumn(salaries, salaries.salaryType);
        await m.addColumn(salaries, salaries.calcType);
        await m.addColumn(salaries, salaries.baseSalaryId);
        await m.addColumn(salaries, salaries.multiplier);

        // 旧的 is_overtime 平移成 salary_type；历史加班薪水都是“固定费用”。
        await customStatement(
          "UPDATE salaries SET salary_type = "
          "CASE WHEN is_overtime = 1 THEN 'overtime' ELSE 'regular' END",
        );
        await customStatement(
          "UPDATE salaries SET calc_type = 'fixed' WHERE salary_type = 'overtime'",
        );

        // 删除旧列（sqlite 3.35+，sqlite3_flutter_libs 自带 3.4x）。
        await m.dropColumn(salaries, 'is_overtime');
      }
      if (from < 4) {
        // 新增 is_hidden：只加列 + 默认 false，绝不删除/重建补扣数据。
        // 历史记录迁移后全部可见（is_hidden = 0）。
        await m.addColumn(allowanceDeductions, allowanceDeductions.isHidden);
      }
    },
    beforeOpen: (OpeningDetails details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      await _ensureProjectInfra();
    },
  );

  /// 幂等创建项目相关的索引与触发器。
  ///
  /// 放在 beforeOpen 里，新建库与旧库升级都能覆盖，重复执行无副作用。
  Future<void> _ensureProjectInfra() async {
    // 全局唯一“当前项目”：SQLite 部分唯一索引，is_current=1 最多一行。
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_projects_current '
      'ON projects(is_current) WHERE is_current = 1',
    );

    // record_count 由触发器维护，避免 UI 层漏更新。
    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS trg_time_entries_project_ai
      AFTER INSERT ON time_entries
      WHEN NEW.project_id IS NOT NULL
      BEGIN
        UPDATE projects SET record_count = record_count + 1 WHERE id = NEW.project_id;
      END
    ''');
    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS trg_time_entries_project_ad
      AFTER DELETE ON time_entries
      WHEN OLD.project_id IS NOT NULL
      BEGIN
        UPDATE projects SET record_count = record_count - 1 WHERE id = OLD.project_id;
      END
    ''');
    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS trg_time_entries_project_au
      AFTER UPDATE OF project_id ON time_entries
      BEGIN
        UPDATE projects SET record_count = record_count - 1
          WHERE id = OLD.project_id AND OLD.project_id IS NOT NULL;
        UPDATE projects SET record_count = record_count + 1
          WHERE id = NEW.project_id AND NEW.project_id IS NOT NULL;
      END
    ''');

    // 自愈：任何异常退出导致的计数漂移，下次启动自动纠正。
    await customStatement(
      'UPDATE projects SET record_count = '
      '(SELECT COUNT(*) FROM time_entries WHERE time_entries.project_id = projects.id)',
    );
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final Directory dir = await getApplicationDocumentsDirectory();
    final File file = File(p.join(dir.path, 'ji_simple_worklog.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}

final Provider<AppDatabase> appDatabaseProvider = Provider<AppDatabase>((
  Ref ref,
) {
  final AppDatabase db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

/// 兼容旧调用点：以前读 `Salary.isOvertime`，现在由 [SalaryKind] 推导。
///
/// 定义在数据库文件里，所有拿到 [Salary] 的地方（import app_database.dart）
/// 都会自动带上，避免 UI 层大改。
extension SalaryKindCompat on Salary {
  bool get isOvertime => salaryType == SalaryKind.overtime;
}
