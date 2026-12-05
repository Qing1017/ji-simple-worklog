import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database/app_daos.dart';
import '../data/database/app_database.dart';

/// 项目列表：当前项目排最前，其余按创建顺序。
final StreamProvider<List<Project>> projectListProvider =
    StreamProvider<List<Project>>((Ref ref) {
      return ref.watch(appDatabaseProvider).watchProjects();
    });

/// 当前项目；null 表示未分类（没有选中任何项目）。
final Provider<Project?> currentProjectProvider = Provider<Project?>((Ref ref) {
  final List<Project> list =
      ref.watch(projectListProvider).valueOrNull ?? const <Project>[];
  for (final Project project in list) {
    if (project.isCurrent) return project;
  }
  return null;
});

/// 当前项目 id，补记/计时器默认带入它。
final Provider<int?> currentProjectIdProvider = Provider<int?>((Ref ref) {
  return ref.watch(currentProjectProvider)?.id;
});

/// 项目写操作入口。
final Provider<ProjectActions> projectActionsProvider =
    Provider<ProjectActions>((Ref ref) {
      return ProjectActions(ref.watch(appDatabaseProvider));
    });

class ProjectActions {
  ProjectActions(this._db);

  final AppDatabase _db;

  Future<int> create(String name) => _db.createProject(name);

  Future<void> rename(int id, String name) => _db.renameProject(id, name);

  /// 选中某个项目为“当前项目”（其余自动置 false）。
  Future<void> select(int id) => _db.setCurrentProject(id);

  /// 回到未分类。
  Future<void> clearSelection() => _db.setCurrentProject(null);

  /// 点同一个项目 = 取消选中。
  Future<void> toggle(Project project) => _db.toggleCurrentProject(project);

  /// 删除项目，历史工时保留并回到未分类。
  Future<void> delete(int id) => _db.deleteProject(id);

  /// 把某条工时归到项目（或传 null 取消归属）。
  Future<void> assignEntry(int entryId, int? projectId) =>
      _db.assignEntryProject(entryId, projectId);
}
