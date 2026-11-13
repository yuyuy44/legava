import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/data/entities/book_group.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/utils/app_i18n.dart';

import 'group_edit_dialog.dart';

/// 分组管理对话框 - 对应原 Android 项目的 GroupManageDialog.kt
///
/// 原项目架构：GroupManageDialog : BaseDialogFragment
/// - 使用 GroupViewModel 统一处理增删改
/// - 对话框尺寸占屏幕 90% x 90%
/// - 使用 flowAll() 流式监听分组数据变化
/// - 点击外部区域不关闭（对齐原项目行为）
class GroupManageDialog extends ConsumerStatefulWidget {
  const GroupManageDialog({super.key});

  /// 统一显示分组管理对话框，确保 barrierDismissible: false
  static Future<void> show(BuildContext context) {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const GroupManageDialog(),
    );
  }

  @override
  ConsumerState<GroupManageDialog> createState() => _GroupManageDialogState();
}

class _GroupManageDialogState extends ConsumerState<GroupManageDialog> {
  List<BookGroup> _groups = [];
  bool _isMoved = false; // 标记是否有拖拽移动
  StreamSubscription<List<BookGroup>>? _subscription;

  @override
  void initState() {
    super.initState();
    unawaited(_loadGroups());
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  /// 加载分组列表（使用 Flow 实时监听，对应原项目 Line 78-84）
  Future<void> _loadGroups() async {
    try {
      _subscription = appDb.bookGroupDao.flowAll().listen(
        (groups) {
          if (mounted) {
            setState(() {
              _groups = groups;
            });
          }
        },
        onError: (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(AppI18n.tFormat('load_group_failed_arg', [e])),
              ),
            );
          }
        },
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('load_group_failed_arg', [e]))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // 对应原项目 setLayout(0.9f, 0.9f) — 宽高各占屏幕90%
    final screenSize = MediaQuery.of(context).size;
    final dialogWidth = screenSize.width * 0.9;
    final dialogHeight = screenSize.height * 0.9;

    return AlertDialog(
      title: Row(
        children: [
          Expanded(child: Text('group_manage'.getString(context))),
          // 添加按钮（对应原项目 Toolbar 右上角 menu_add）
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'add_group'.getString(context),
            onPressed: _addGroup,
          ),
        ],
      ),
      content: SizedBox(
        width: dialogWidth,
        height: dialogHeight - 120, // 减去标题和按钮区域高度
        child: ReorderableListView.builder(
          itemCount: _groups.length,
          onReorderItem: _onReorder,
          itemBuilder: (context, index) {
            final group = _groups[index];
            return Dismissible(
              key: Key(group.groupId.toString()),
              direction: DismissDirection.none, // 禁用滑动删除，只允许拖拽
              child: _buildGroupAdapter(group, index),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('confirm'.getString(context)),
        ),
      ],
    );
  }

  /// 构建分组项（对应原项目 GroupManageAdapter）
  Widget _buildGroupAdapter(BookGroup group, int index) {
    return Container(
      key: ValueKey(group.groupId),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.3),
            width: 0.5,
          ),
        ),
      ),
      child: Row(
        children: [
          // 拖拽手柄（对应原项目 ItemTouchHelper 整行可拖拽）
          ReorderableDragStartListener(
            index: index,
            child: const Icon(Icons.drag_handle, color: Colors.grey),
          ),

          const SizedBox(width: 8),

          // 分组名称（对应原项目 tvGroupName，使用 getManageName）
          Expanded(
            child: Text(
              group.getManageName(),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),

          // 显示/隐藏开关（对应原项目 swShow）
          Switch(
            value: group.show,
            onChanged: (value) {
              unawaited(_toggleShow(group, value));
            },
          ),

          // 编辑按钮（对应原项目 tvEdit）
          IconButton(
            icon: const Icon(Icons.edit),
            tooltip: 'edit'.getString(context),
            onPressed: () {
              unawaited(_editGroup(group));
            },
          ),
        ],
      ),
    );
  }

  /// 添加分组（对应原项目 GroupViewModel.addGroup）
  Future<void> _addGroup() async {
    // 检查是否可以添加（对应原项目 canAddGroup）
    final canAdd = await appDb.bookGroupDao.canAddGroup;
    if (!canAdd) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AppI18n.t('group_limit_reached'))));
      return;
    }

    if (!mounted) return;
    await showDialog<bool>(
      context: context,
      builder: (dialogContext) => GroupEditDialog(
        onSave: (groupName, bookSort, enableRefresh, cover) async {
          try {
            // 获取未使用的 ID（对应原项目 GroupViewModel.addGroup）
            final groupId = await appDb.bookGroupDao.getUnusedId();
            // 获取最大 order
            final maxOrder = await appDb.bookGroupDao.maxOrder;
            final bookGroup = BookGroup(
              groupId: groupId,
              groupName: groupName,
              cover: cover,
              bookSort: bookSort,
              enableRefresh: enableRefresh,
              order: (maxOrder ?? 0) + 1,
            );

            // 对应原项目 addGroup 中的逻辑：
            // 如果该 groupId 在数据库中不存在，先清理书籍中残留的该分组引用
            final existingGroup = await appDb.bookGroupDao.getByID(groupId);
            if (existingGroup == null) {
              await appDb.bookDao.removeGroup(groupId);
            }

            await appDb.bookGroupDao.insertBookGroup(bookGroup: bookGroup);
          } catch (e) {
            if (!dialogContext.mounted) return;
            ScaffoldMessenger.of(dialogContext).showSnackBar(
              SnackBar(
                content: Text(AppI18n.tFormat('add_group_failed_arg', [e])),
              ),
            );
          }
        },
      ),
    );
  }

  /// 编辑分组（对应原项目 GroupViewModel.upGroup）
  Future<void> _editGroup(BookGroup group) async {
    if (!mounted) return;
    await showDialog<bool>(
      context: context,
      builder: (dialogContext) => GroupEditDialog(
        group: group,
        // 传入 onDelete 回调，使删除按钮可用
        // 对应原项目：groupId > 0 或 groupId == Long.MIN_VALUE 时可删除
        onDelete: (group.groupId > 0 || group.groupId == -9223372036854775808)
            ? () async {
                try {
                  // 对应原项目 GroupViewModel.delGroup：
                  // 先删除分组，再清理书籍中该分组引用
                  await appDb.bookGroupDao.deleteBookGroup(bookGroup: group);
                  await appDb.bookDao.removeGroup(group.groupId);
                } catch (e) {
                  if (!dialogContext.mounted) return;
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    SnackBar(
                      content: Text(
                        AppI18n.tFormat('delete_group_failed_arg', [e]),
                      ),
                    ),
                  );
                }
              }
            : null,
        onSave: (groupName, bookSort, enableRefresh, cover) async {
          try {
            // 对应原项目 GroupViewModel.upGroup
            final updatedGroup = group.copyWith(
              groupName: groupName,
              bookSort: bookSort,
              enableRefresh: enableRefresh,
              cover: cover,
            );
            await appDb.bookGroupDao.updateBookGroup(bookGroup: updatedGroup);
          } catch (e) {
            if (!dialogContext.mounted) return;
            ScaffoldMessenger.of(dialogContext).showSnackBar(
              SnackBar(
                content: Text(AppI18n.tFormat('update_group_failed_arg', [e])),
              ),
            );
          }
        },
      ),
    );
  }

  /// 切换显示/隐藏状态（对应原项目 swShow.setOnUserCheckedChangeListener）
  Future<void> _toggleShow(BookGroup group, bool show) async {
    try {
      final updatedGroup = group.copyWith(show: show);
      // 对应原项目使用 update() 而非 insert()
      await appDb.bookGroupDao.updateBookGroup(bookGroup: updatedGroup);
      // Flow 监听会自动更新 UI，无需手动 setState
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('update_failed_arg', [e]))),
      );
    }
  }

  /// 拖拽重排序（对应原项目 ItemTouchCallback）
  /// onReorderItem 已自动调整 newIndex，无需手动减1
  Future<void> _onReorder(int oldIndex, int newIndex) async {
    setState(() {
      final item = _groups.removeAt(oldIndex);
      _groups.insert(newIndex, item);
      _isMoved = true;
    });

    // 更新所有分组的 order（对应原项目 onClearView 中批量更新）
    if (_isMoved) {
      try {
        final updatedGroups = <BookGroup>[];
        for (int i = 0; i < _groups.length; i++) {
          final group = _groups[i];
          if (group.order != i + 1) {
            updatedGroups.add(group.copyWith(order: i + 1));
          }
        }

        if (updatedGroups.isNotEmpty) {
          // 对应原项目使用 update() 批量更新
          await appDb.bookGroupDao.updateBookGroup(
            bookGroupList: updatedGroups,
          );
        }

        _isMoved = false;
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppI18n.tFormat('update_order_failed_arg', [e])),
          ),
        );
      }
    }
  }
}
