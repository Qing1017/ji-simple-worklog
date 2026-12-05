import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/text_input.dart';
import '../../../data/database/app_daos.dart';
import '../../../data/database/app_database.dart';
import '../../../providers/project_providers.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/status_tag.dart';

/// 「选择记工时项目」底部弹窗（对照参考图3）。
Future<void> showProjectPickerSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (BuildContext ctx) => const _ProjectPickerSheet(),
  );
}

class _ProjectPickerSheet extends ConsumerWidget {
  const _ProjectPickerSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<Project>> async = ref.watch(projectListProvider);
    final List<Project> projects = async.valueOrNull ?? const <Project>[];
    final Color primary = Theme.of(context).colorScheme.primary;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // 标题 + 管理
              Row(
                children: <Widget>[
                  const Expanded(
                    child: Text(
                      '选择记工时项目',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.titleColor,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _showManageDialog(context),
                    style: TextButton.styleFrom(
                      foregroundColor: primary,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text(
                      '管理',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              if (async.isLoading && projects.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else if (projects.isEmpty)
                _EmptyProjects(onCreate: () => _createProject(context, ref))
              else
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * 0.5,
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    itemCount: projects.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (BuildContext ctx, int index) {
                      return _ProjectTile(
                        project: projects[index],
                        primary: primary,
                        onTap: () async {
                          // 只置为 true，不再做“再点取消”，与参考图行为一致
                          await ref
                              .read(projectActionsProvider)
                              .select(projects[index].id);
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        },
                      );
                    },
                  ),
                ),

              // 底部统计（对照参考图3的“共1条记录”）
              if (projects.isNotEmpty) ...<Widget>[
                const SizedBox(height: 18),
                Center(
                  child: Text(
                    '共${projects.length}条记录',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.subtitleColor,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _createProject(BuildContext context, WidgetRef ref) async {
    final String? name = await askProjectName(context);
    if (name == null || cleanUserText(name).isEmpty || !context.mounted) return;
    await createProjectFlow(context, ref, name);
  }

  Future<void> _showManageDialog(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => const _ManageProjectsDialog(),
    );
  }
}

class _ProjectTile extends StatelessWidget {
  const _ProjectTile({
    required this.project,
    required this.primary,
    required this.onTap,
  });

  final Project project;
  final Color primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.fieldFill,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Flexible(
                    child: Text(
                      project.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.titleColor,
                      ),
                    ),
                  ),
                  if (project.isCurrent) ...<Widget>[
                    const SizedBox(width: 8),
                    StatusTag(label: '当前项目', color: primary, filled: true),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${project.recordCount}条工时记录',
                style: TextStyle(
                  fontSize: 13,
                  color: primary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyProjects extends StatelessWidget {
  const _EmptyProjects({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Column(
        children: <Widget>[
          const Text(
            '还没有记工时项目',
            style: TextStyle(fontSize: 14, color: AppTheme.subtitleColor),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onCreate,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('新建项目'),
          ),
        ],
      ),
    );
  }
}

/// 项目管理：新建 / 重命名 / 删除。
class _ManageProjectsDialog extends ConsumerWidget {
  const _ManageProjectsDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<Project> projects =
        ref.watch(projectListProvider).valueOrNull ?? const <Project>[];
    final Color primary = Theme.of(context).colorScheme.primary;

    return AlertDialog(
      title: const Text('项目管理'),
      contentPadding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (projects.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  '还没有项目',
                  style: TextStyle(color: AppTheme.subtitleColor),
                ),
              )
            else
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: <Widget>[
                    for (final Project project in projects)
                      ListTile(
                        dense: true,
                        title: Text(project.name),
                        subtitle: Text('${project.recordCount}条工时记录'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            IconButton(
                              tooltip: '重命名',
                              icon: const Icon(Icons.edit_outlined, size: 20),
                              onPressed: () async {
                                final String? name = await askProjectName(
                                  context,
                                  initial: project.name,
                                );
                                if (name == null || cleanUserText(name).isEmpty) return;
                                await ref
                                    .read(projectActionsProvider)
                                    .rename(project.id, name);
                              },
                            ),
                            IconButton(
                              tooltip: '删除',
                              icon: const Icon(Icons.delete_outline, size: 20),
                              onPressed: () async {
                                final bool? ok = await showDialog<bool>(
                                  context: context,
                                  builder: (BuildContext ctx) => AlertDialog(
                                    title: const Text('删除项目'),
                                    content: Text(
                                      '删除「${project.name}」后，其下工时记录会保留并归为未分类。',
                                    ),
                                    actions: <Widget>[
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.of(ctx).pop(false),
                                        child: const Text('取消'),
                                      ),
                                      FilledButton(
                                        onPressed: () =>
                                            Navigator.of(ctx).pop(true),
                                        child: const Text('删除'),
                                      ),
                                    ],
                                  ),
                                );
                                if (ok != true) return;
                                await ref
                                    .read(projectActionsProvider)
                                    .delete(project.id);
                              },
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () async {
                  final String? name = await askProjectName(context);
                  if (name == null || cleanUserText(name).isEmpty) return;
                  await createProjectFlow(context, ref, name);
                },
                icon: Icon(Icons.add, size: 18, color: primary),
                label: Text('新建项目', style: TextStyle(color: primary)),
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('完成'),
        ),
      ],
    );
  }
}

/// 新建项目流程：创建后若存在未分类工时，询问是否一次性归入新项目。
Future<void> createProjectFlow(
  BuildContext context,
  WidgetRef ref,
  String name,
) async {
  final AppDatabase db = ref.read(appDatabaseProvider);
  final int id = await ref.read(projectActionsProvider).create(name);
  if (!context.mounted) return;

  final int unclassified = await db.countUnclassifiedEntries();
  if (unclassified == 0 || !context.mounted) return;

  final bool? adopt = await showDialog<bool>(
    context: context,
    builder: (BuildContext ctx) => AlertDialog(
      title: const Text('已有未分类工时'),
      content: Text('当前有 $unclassified 条未分类工时记录，是否全部归入「${cleanUserText(name)}」？'),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('保持未分类'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('全部归入'),
        ),
      ],
    ),
  );
  if (adopt == true) {
    await db.moveUnclassifiedEntriesTo(id);
  }
}

/// 新建 / 重命名项目时复用的小输入框。
Future<String?> askProjectName(BuildContext context, {String initial = ''}) {
  final TextEditingController controller = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (BuildContext ctx) {
      return AlertDialog(
        title: Text(initial.isEmpty ? '新建项目' : '重命名项目'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 20,
          textInputAction: TextInputAction.done,
          inputFormatters: plainTextFormatters,
          decoration: const InputDecoration(hintText: '例如：捷盟 / 自家装修'),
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
      );
    },
  ).whenComplete(controller.dispose);
}
