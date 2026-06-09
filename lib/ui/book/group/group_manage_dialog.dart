import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/entities/book_group.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'group_edit_dialog.dart';

/// 分组管理对话框 - 对应原 Android 项目的 GroupManageDialog
class GroupManageDialog extends ConsumerStatefulWidget {
  const GroupManageDialog({super.key});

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
    _loadGroups();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  /// 加载分组列表（使用 Flow 实时监听）
  Future<void> _loadGroups() async {
    try {
      // 使用 watchAll 流式监听（对应原项目 Line 78-84）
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
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text('加载分组失败: $e')));
          }
        },
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('加载分组失败: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('分组管理'),
      content: SizedBox(
        width: double.maxFinite,
        height: 400,
        child: ReorderableListView.builder(
          itemCount: _groups.length,
          onReorder: _onReorder,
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
        // 添加按钮
        IconButton(
          icon: const Icon(Icons.add),
          tooltip: '添加分组',
          onPressed: _addGroup,
        ),
        const Spacer(),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('关闭'),
        ),
      ],
    );
  }

  /// 构建分组项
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
          // 拖拽手柄
          ReorderableDragStartListener(
            index: index,
            child: const Icon(Icons.drag_handle, color: Colors.grey),
          ),

          const SizedBox(width: 8),

          // 分组名称
          Expanded(
            child: Text(
              group.getManageName(),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),

          // 显示/隐藏开关
          Switch(
            value: group.show,
            onChanged: (value) {
              _toggleShow(group, value);
            },
          ),

          // 编辑按钮
          IconButton(
            icon: const Icon(Icons.edit),
            tooltip: '编辑',
            onPressed: () {
              _editGroup(group);
            },
          ),
        ],
      ),
    );
  }

  /// 添加分组
  Future<void> _addGroup() async {
    // 检查是否可以添加（最多 64 个分组）
    if (_groups.length >= 64) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('分组已达上限(64个)')));
      return;
    }

    if (!mounted) return;
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => GroupEditDialog(
        onSave: (groupName, bookSort, enableRefresh, cover) async {
          final messenger = ScaffoldMessenger.of(context);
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
            await appDb.bookGroupDao.insertBookGroup(bookGroup: bookGroup);
          } catch (e) {
            if (!mounted) return;
            messenger.showSnackBar(SnackBar(content: Text('添加分组失败: $e')));
          }
        },
      ),
    );

    if (result == true) {
      // 流式监听会自动更新 UI，无需手动重新加载
    }
  }

  /// 编辑分组
  Future<void> _editGroup(BookGroup group) async {
    if (!mounted) return;
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => GroupEditDialog(
        group: group,
        onSave: (groupName, bookSort, enableRefresh, cover) async {
          final messenger = ScaffoldMessenger.of(context);
          try {
            // 更新分组（对应原项目 GroupViewModel.upGroup）
            final updatedGroup = group.copyWith(
              groupName: groupName,
              bookSort: bookSort,
              enableRefresh: enableRefresh,
              cover: cover,
            );
            await appDb.bookGroupDao.updateBookGroup(bookGroup: updatedGroup);
          } catch (e) {
            if (!mounted) return;
            messenger.showSnackBar(SnackBar(content: Text('更新分组失败: $e')));
          }
        },
      ),
    );

    if (result == true) {
      // 流式监听会自动更新 UI，无需手动重新加载
    }
  }

  /// 切换显示/隐藏状态
  Future<void> _toggleShow(BookGroup group, bool show) async {
    try {
      final updatedGroup = group.copyWith(show: show);
      await appDb.bookGroupDao.insertBookGroup(bookGroup: updatedGroup);

      // 更新本地列表
      setState(() {
        final index = _groups.indexWhere((g) => g.groupId == group.groupId);
        if (index != -1) {
          _groups[index] = updatedGroup;
        }
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('更新失败: $e')));
    }
  }

  /// 拖拽重排序
  Future<void> _onReorder(int oldIndex, int newIndex) async {
    setState(() {
      if (newIndex > oldIndex) {
        newIndex -= 1;
      }
      final item = _groups.removeAt(oldIndex);
      _groups.insert(newIndex, item);
      _isMoved = true;
    });

    // 更新所有分组的 order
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
          await appDb.bookGroupDao.insertBookGroup(
            bookGroupList: updatedGroups,
          );
        }

        _isMoved = false;
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('更新顺序失败: $e')));
      }
    }
  }
}
