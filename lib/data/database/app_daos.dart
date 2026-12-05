import 'package:drift/drift.dart';

import '../../core/enums.dart';
import 'app_database.dart';

extension SalaryDao on AppDatabase {
  Stream<List<Salary>> watchSalaries() {
    final SimpleSelectStatement<$SalariesTable, Salary> q = select(salaries)
      ..orderBy(<OrderClauseGenerator<$SalariesTable>>[
        (t) => OrderingTerm(expression: t.sortOrder),
        (t) => OrderingTerm(expression: t.id),
      ]);
    return q.watch();
  }

  Future<List<Salary>> fetchSalaries() {
    final SimpleSelectStatement<$SalariesTable, Salary> q = select(salaries)
      ..orderBy(<OrderClauseGenerator<$SalariesTable>>[
        (t) => OrderingTerm(expression: t.sortOrder),
        (t) => OrderingTerm(expression: t.id),
      ]);
    return q.get();
  }

  Future<Salary?> findSalary(int id) {
    return (select(salaries)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<int> countSalaries() async {
    final countExp = salaries.id.count();
    final q = selectOnly(salaries)..addColumns(<Expression<Object>>[countExp]);
    return (await q.getSingle()).read(countExp) ?? 0;
  }

  Future<int> createSalary({
    required String name,
    required SalaryType type,
    required double rate,
    required SalaryKind salaryKind,
    SalaryCalcType? calcType,
    int? baseSalaryId,
    double? multiplier,
  }) async {
    final int count = await countSalaries();
    return into(salaries).insert(
      SalariesCompanion.insert(
        name: name,
        type: type,
        rate: rate,
        salaryType: Value<SalaryKind>(salaryKind),
        calcType: Value<SalaryCalcType?>(calcType),
        baseSalaryId: Value<int?>(baseSalaryId),
        multiplier: Value<double?>(multiplier),
        isDefault: Value<bool>(count == 0),
        sortOrder: Value<int>(count),
      ),
    );
  }

  Future<void> updateSalaryRow({
    required Salary origin,
    required String name,
    required SalaryType type,
    required double rate,
    required SalaryKind salaryKind,
    SalaryCalcType? calcType,
    int? baseSalaryId,
    double? multiplier,
  }) {
    return (update(salaries)..where((t) => t.id.equals(origin.id))).write(
      SalariesCompanion(
        name: Value<String>(name),
        type: Value<SalaryType>(type),
        rate: Value<double>(rate),
        salaryType: Value<SalaryKind>(salaryKind),
        calcType: Value<SalaryCalcType?>(calcType),
        baseSalaryId: Value<int?>(baseSalaryId),
        multiplier: Value<double?>(multiplier),
      ),
    );
  }

  Future<bool> isSalaryInUse(int salaryId) async {
    final q = selectOnly(timeEntries)
      ..addColumns(<Expression<Object>>[timeEntries.id]);
    q.where(timeEntries.salaryId.equals(salaryId));
    q.limit(1);
    return (await q.get()).isNotEmpty;
  }

  Future<bool> deleteSalary(Salary salary) async {
    if (await isSalaryInUse(salary.id)) return false;
    await transaction(() async {
      await (delete(salaries)..where((t) => t.id.equals(salary.id))).go();
      if (salary.isDefault) {
        final Salary? next =
            await (select(salaries)
                  ..orderBy(<OrderClauseGenerator<$SalariesTable>>[
                    (t) => OrderingTerm(expression: t.sortOrder),
                    (t) => OrderingTerm(expression: t.id),
                  ])
                  ..limit(1))
                .getSingleOrNull();
        if (next != null) {
          await (update(salaries)..where((t) => t.id.equals(next.id))).write(
            const SalariesCompanion(isDefault: Value<bool>(true)),
          );
        }
      }
    });
    return true;
  }

  Future<void> setDefaultSalary(int id) {
    return transaction(() async {
      await update(
        salaries,
      ).write(const SalariesCompanion(isDefault: Value<bool>(false)));
      await (update(salaries)..where((t) => t.id.equals(id))).write(
        const SalariesCompanion(isDefault: Value<bool>(true)),
      );
    });
  }

  Future<void> reorderSalaries(List<int> ids) {
    return transaction(() async {
      for (var i = 0; i < ids.length; i++) {
        await (update(salaries)..where((t) => t.id.equals(ids[i]))).write(
          SalariesCompanion(sortOrder: Value<int>(i)),
        );
      }
    });
  }

  /// 批量替换费率：给 ratio 就按倍数，给 absolute 就统一改成固定值。
  Future<void> replaceRates({
    double? ratio,
    double? absolute,
    SalaryType? onlyType,
  }) async {
    final List<Salary> rows = await fetchSalaries();
    for (final Salary row in rows) {
      if (onlyType != null && row.type != onlyType) continue;
      final double next = absolute ?? row.rate * (ratio ?? 1);
      if (next <= 0) continue;
      await (update(salaries)..where((t) => t.id.equals(row.id))).write(
        SalariesCompanion(rate: Value<double>(next)),
      );
    }
  }
}

extension TimeEntryDao on AppDatabase {
  /// [filterByProject] 为 true 时只返回属于 [projectId] 的记录；
  /// [projectId] 为 null 表示“未分类”（project_id IS NULL）。
  Stream<List<TimeEntry>> watchEntriesBetween(
    DateTime start,
    DateTime end, {
    int? projectId,
    bool filterByProject = false,
  }) {
    final q = select(timeEntries)
      ..where((t) {
        Expression<bool> cond =
            t.date.isBiggerOrEqualValue(start) & t.date.isSmallerThanValue(end);
        if (filterByProject) {
          cond =
              cond &
              (projectId == null
                  ? t.projectId.isNull()
                  : t.projectId.equals(projectId));
        }
        return cond;
      })
      ..orderBy(<OrderClauseGenerator<$TimeEntriesTable>>[
        (t) => OrderingTerm(expression: t.date, mode: OrderingMode.desc),
        (t) => OrderingTerm(expression: t.id, mode: OrderingMode.desc),
      ]);
    return q.watch();
  }

  Future<List<TimeEntry>> fetchEntriesBetween(DateTime start, DateTime end) {
    final q = select(timeEntries)
      ..where(
        (t) =>
            t.date.isBiggerOrEqualValue(start) & t.date.isSmallerThanValue(end),
      );
    return q.get();
  }

  Future<int> insertEntry({
    required int salaryId,
    required DateTime date,
    required int durationMinutes,
    required double amount,
    String? note,
    int? projectId,
    bool isSettled = false,
  }) {
    return into(timeEntries).insert(
      TimeEntriesCompanion.insert(
        salaryId: salaryId,
        projectId: Value<int?>(projectId),
        date: date,
        durationMinutes: durationMinutes,
        amount: amount,
        isSettled: Value<bool>(isSettled),
        note: Value<String?>(note),
      ),
    );
  }

  /// 批量写入工时（批量设置工时用）：一次 batch 事务提交，避免逐条 IO。
  Future<void> batchInsertEntries(List<TimeEntriesCompanion> rows) async {
    if (rows.isEmpty) return;
    await batch((Batch b) => b.insertAll(timeEntries, rows));
  }

  /// 一键休息：插入一条 0 时长、0 金额的“休息”记录。
  ///
  /// 表里 salary_id 非空，这里由调用方挑一条默认薪水挂上；
  /// 金额与时长都是 0，不会影响计薪与工时统计。
  Future<int> insertRestEntry({
    required int salaryId,
    required DateTime date,
    int? projectId,
  }) {
    return insertEntry(
      salaryId: salaryId,
      date: date,
      durationMinutes: 0,
      amount: 0,
      note: '休息',
      projectId: projectId,
    );
  }

  /// 单独改某条工时所属项目（记录编辑弹窗保存后调用）。
  Future<void> assignEntryProject(int entryId, int? projectId) {
    return (update(timeEntries)..where((t) => t.id.equals(entryId))).write(
      TimeEntriesCompanion(projectId: Value<int?>(projectId)),
    );
  }

  /// 未分类（project_id 为空）的工时条数。
  Future<int> countUnclassifiedEntries() async {
    final count = timeEntries.id.count();
    final q = selectOnly(timeEntries)
      ..addColumns(<Expression<Object>>[count])
      ..where(timeEntries.projectId.isNull());
    final row = await q.getSingle();
    return row.read(count) ?? 0;
  }

  /// 把全部未分类工时归入某个项目（新建项目时的引导迁移）。
  Future<void> moveUnclassifiedEntriesTo(int projectId) {
    return (update(timeEntries)..where((t) => t.projectId.isNull())).write(
      TimeEntriesCompanion(projectId: Value<int?>(projectId)),
    );
  }

  Future<void> updateEntryRow({
    required TimeEntry origin,
    required int salaryId,
    required DateTime date,
    required int durationMinutes,
    required double amount,
    String? note,
    bool isSettled = false,
  }) {
    return (update(timeEntries)..where((t) => t.id.equals(origin.id))).write(
      TimeEntriesCompanion(
        salaryId: Value<int>(salaryId),
        date: Value<DateTime>(date),
        durationMinutes: Value<int>(durationMinutes),
        amount: Value<double>(amount),
        isSettled: Value<bool>(isSettled),
        note: Value<String?>(note),
      ),
    );
  }

  Future<void> deleteEntry(int id) {
    return (delete(timeEntries)..where((t) => t.id.equals(id))).go();
  }

  Future<void> setSettled(int id, bool settled) {
    return (update(timeEntries)..where((t) => t.id.equals(id))).write(
      TimeEntriesCompanion(isSettled: Value<bool>(settled)),
    );
  }
}

/// 项目（记工时项目）读写。
///
/// “当前项目”全局唯一：SQLite 侧有部分唯一索引兜底，
/// 这里所有写入口都先清空再置位，保证不会出现两个 true。
extension ProjectDao on AppDatabase {
  Stream<List<Project>> watchProjects() {
    final q = select(projects)
      ..orderBy(<OrderClauseGenerator<$ProjectsTable>>[
        (t) => OrderingTerm(expression: t.isCurrent, mode: OrderingMode.desc),
        (t) => OrderingTerm(expression: t.id),
      ]);
    return q.watch();
  }

  Future<List<Project>> fetchProjects() => select(projects).get();

  Future<Project?> findProject(int id) {
    return (select(projects)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<Project?> currentProject() {
    return (select(
      projects,
    )..where((t) => t.isCurrent.equals(true))).getSingleOrNull();
  }

  Stream<Project?> watchCurrentProject() {
    return (select(
      projects,
    )..where((t) => t.isCurrent.equals(true))).watchSingleOrNull();
  }

  /// 新建项目；若当前还没有任何“当前项目”，新项目自动成为当前。
  Future<int> createProject(String name) {
    final String trimmed = name.trim();
    return transaction<int>(() async {
      final int id = await into(
        projects,
      ).insert(ProjectsCompanion.insert(name: trimmed));
      final Project? current = await currentProject();
      if (current == null) {
        await (update(projects)..where((t) => t.id.equals(id))).write(
          const ProjectsCompanion(isCurrent: Value<bool>(true)),
        );
      }
      return id;
    });
  }

  Future<void> renameProject(int id, String name) {
    return (update(projects)..where((t) => t.id.equals(id))).write(
      ProjectsCompanion(name: Value<String>(name.trim())),
    );
  }

  /// 切换当前项目；传 null 表示回到“未分类”，不选任何项目。
  ///
  /// 先整体置 false，再置目标为 true，事务内完成，
  /// 即使并发调用也不会出现双当前。
  Future<void> setCurrentProject(int? id) {
    return transaction<void>(() async {
      await (update(projects)..where((t) => t.isCurrent.equals(true))).write(
        const ProjectsCompanion(isCurrent: Value<bool>(false)),
      );
      if (id != null) {
        await (update(projects)..where((t) => t.id.equals(id))).write(
          const ProjectsCompanion(isCurrent: Value<bool>(true)),
        );
      }
    });
  }

  /// 点同一个项目时取消选中（回到未分类）。
  Future<void> toggleCurrentProject(Project project) {
    return setCurrentProject(project.isCurrent ? null : project.id);
  }

  /// 删除项目：该项目下的工时保留，project_id 置空（回到未分类）。
  Future<void> deleteProject(int id) {
    return transaction<void>(() async {
      await (update(timeEntries)..where((t) => t.projectId.equals(id))).write(
        const TimeEntriesCompanion(projectId: Value<int?>(null)),
      );
      await (delete(projects)..where((t) => t.id.equals(id))).go();
    });
  }
}

extension AllowanceDao on AppDatabase {
  Stream<List<AllowanceDeduction>> watchAdjustmentsBetween(
    DateTime start,
    DateTime end,
  ) {
    final q = select(allowanceDeductions)
      ..where(
        (t) =>
            t.date.isBiggerOrEqualValue(start) & t.date.isSmallerThanValue(end),
      )
      ..orderBy(<OrderClauseGenerator<$AllowanceDeductionsTable>>[
        (t) => OrderingTerm(expression: t.date, mode: OrderingMode.desc),
        (t) => OrderingTerm(expression: t.id, mode: OrderingMode.desc),
      ]);
    return q.watch();
  }

  /// 全量「未隐藏」补扣：补扣管理页是全局视图，不按月过滤。
  Stream<List<AllowanceDeduction>> watchVisibleAdjustments() {
    final q = select(allowanceDeductions)
      ..where((t) => t.isHidden.equals(false))
      ..orderBy(<OrderClauseGenerator<$AllowanceDeductionsTable>>[
        (t) => OrderingTerm(expression: t.date, mode: OrderingMode.desc),
        (t) => OrderingTerm(expression: t.id, mode: OrderingMode.desc),
      ]);
    return q.watch();
  }

  Stream<List<AllowanceDeduction>> watchAllAdjustments() {
    final q = select(allowanceDeductions)
      ..orderBy(<OrderClauseGenerator<$AllowanceDeductionsTable>>[
        (t) => OrderingTerm(expression: t.date, mode: OrderingMode.desc),
        (t) => OrderingTerm(expression: t.id, mode: OrderingMode.desc),
      ]);
    return q.watch();
  }

  Future<int> insertAdjustment({
    required String name,
    required AdjustmentType type,
    required double amount,
    required DateTime date,
  }) {
    return into(allowanceDeductions).insert(
      AllowanceDeductionsCompanion.insert(
        name: name,
        type: type,
        amount: amount,
        date: date,
      ),
    );
  }

  Future<void> updateAdjustmentRow({
    required AllowanceDeduction origin,
    required String name,
    required AdjustmentType type,
    required double amount,
    required DateTime date,
  }) {
    return (update(
      allowanceDeductions,
    )..where((t) => t.id.equals(origin.id))).write(
      AllowanceDeductionsCompanion(
        name: Value<String>(name),
        type: Value<AdjustmentType>(type),
        amount: Value<double>(amount),
        date: Value<DateTime>(date),
      ),
    );
  }

  Future<void> deleteAdjustment(int id) {
    return (delete(allowanceDeductions)..where((t) => t.id.equals(id))).go();
  }

  /// 查重：名称完全一致 + 类型一致 + 同一天（按自然日区间比较，忽略时分秒）。
  /// [excludeId] 用于编辑场景，排除记录自身。
  Future<bool> hasSameAdjustmentOnDay({
    required String name,
    required AdjustmentType type,
    required DateTime date,
    int? excludeId,
  }) async {
    final DateTime start = DateTime.utc(date.year, date.month, date.day);
    final DateTime end = start.add(const Duration(days: 1));
    final SimpleSelectStatement<$AllowanceDeductionsTable, AllowanceDeduction> q =
        select(allowanceDeductions)
          ..where(
            (t) =>
                t.name.equals(name) &
                t.type.equalsValue(type) &
                t.date.isBiggerOrEqualValue(start) &
                t.date.isSmallerThanValue(end),
          );
    if (excludeId != null) {
      q.where((t) => t.id.equals(excludeId).not());
    }
    return await q.getSingleOrNull() != null;
  }

  /// 隐藏/取消隐藏：只改状态位，永远不删除数据。
  Future<void> setAdjustmentHidden(int id, {required bool hidden}) {
    return (update(allowanceDeductions)..where((t) => t.id.equals(id))).write(
      AllowanceDeductionsCompanion(isHidden: Value<bool>(hidden)),
    );
  }

  /// 指定区间内“未隐藏”的补扣（补扣页、统计页默认用这个）。
  Stream<List<AllowanceDeduction>> watchVisibleAdjustmentsBetween(
    DateTime start,
    DateTime end,
  ) {
    final q = select(allowanceDeductions)
      ..where(
        (t) =>
            t.date.isBiggerOrEqualValue(start) &
            t.date.isSmallerThanValue(end) &
            t.isHidden.equals(false),
      )
      ..orderBy(<OrderClauseGenerator<$AllowanceDeductionsTable>>[
        (t) => OrderingTerm(expression: t.date, mode: OrderingMode.desc),
        (t) => OrderingTerm(expression: t.id, mode: OrderingMode.desc),
      ]);
    return q.watch();
  }

  /// 全部“已隐藏”的补扣，供「已隐藏」管理页恢复。
  Stream<List<AllowanceDeduction>> watchHiddenAdjustments() {
    final q = select(allowanceDeductions)
      ..where((t) => t.isHidden.equals(true))
      ..orderBy(<OrderClauseGenerator<$AllowanceDeductionsTable>>[
        (t) => OrderingTerm(expression: t.date, mode: OrderingMode.desc),
        (t) => OrderingTerm(expression: t.id, mode: OrderingMode.desc),
      ]);
    return q.watch();
  }
}

extension SettingsDao on AppDatabase {
  Future<Map<String, String>> readAllSettings() async {
    final List<SettingEntry> rows = await select(settingEntries).get();
    return <String, String>{
      for (final SettingEntry row in rows) row.key: row.value,
    };
  }

  Future<String?> readSetting(String key) async {
    final SettingEntry? row = await (select(
      settingEntries,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> putSetting(String key, String value) {
    return into(settingEntries).insertOnConflictUpdate(
      SettingEntriesCompanion.insert(key: key, value: value),
    );
  }

  Future<void> removeSetting(String key) {
    return (delete(settingEntries)..where((t) => t.key.equals(key))).go();
  }
}
