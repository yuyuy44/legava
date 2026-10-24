/// 分组管理对话框 - 对应原项目的 GroupManageDialog.kt
///
/// 原项目使用 DialogFragment + setLayout(0.9f, 0.9f)（90% 宽高）。
/// Flutter 翻译使用 showModalBottomSheet + DraggableScrollableSheet，
/// 初始尺寸 0.85（接近原项目 90%），范围 0.5~0.95。
/// 对齐原项目 dialog_recycler_view.xml 布局：
///   Toolbar(标题"分组管理" + 添加菜单) + RecyclerView + 底部确定按钮(accentColor)
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/ui/rss/source/manage/rss_source_view_model.dart';

/// 分组管理对话框
/// 通过 showModalBottomSheet + DraggableScrollableSheet 实现
class GroupManageDialog extends ConsumerStatefulWidget {
  const GroupManageDialog({super.key});

  @override
  ConsumerState<GroupManageDialog> createState() => _GroupManageDialogState();
}

class _GroupManageDialogState extends ConsumerState<GroupManageDialog> {
  List<String> _groups = [];
  StreamSubscription<List<String>>? _groupsSubscription;
  // DraggableScrollableSheet 的初始尺寸（对应原项目 setLayout(0.9f, 0.9f)）
  static const double _initialChildSize = 0.85;
  static const double _minChildSize = 0.5;
  static const double _maxChildSize = 0.95;
  final DraggableScrollableController _dragController =
      DraggableScrollableController();

  @override
  void initState() {
    super.initState();
    _listenGroupsStream();
  }

  @override
  void dispose() {
    unawaited(_groupsSubscription?.cancel());
    _dragController.dispose();
    super.dispose();
  }

  /// 监听分组数据变化，使用 Stream 替代 .first
  void _listenGroupsStream() {
    unawaited(_groupsSubscription?.cancel());
    _groupsSubscription = appDb.rssSourceDao.flowGroups().listen((groups) {
      if (mounted) {
        setState(() {
          _groups = groups;
        });
      }
    });
  }

  /// 添加分组（对应原项目 Line 80-95）
  /// alert(title = R.string.add_group) { hint = R.string.group_name }
  /// R.string.add_group = "添加分组", R.string.group_name = "分组名称"
  void _addGroup() {
    final controller = TextEditingController();

    unawaited(
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('add_group'.getString(context)),
          content: TextField(
            controller: controller,
            decoration: InputDecoration(
              hintText: 'group_name'.getString(context),
            ),
            autofocus: true,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('cancel'.getString(context)),
            ),
            ElevatedButton(
              onPressed: () async {
                final groupName = controller.text.trim();
                if (groupName.isNotEmpty) {
                  // 提前捕获 navigator
                  final navigator = Navigator.of(context);
                  await ref
                      .read(rssSourceViewModelProvider.notifier)
                      .addGroup(groupName);
                  if (mounted) {
                    navigator.pop();
                    // Stream 监听会自动更新 UI
                  }
                }
              },
              child: Text('confirm'.getString(context)),
            ),
          ],
        ),
      ),
    );
  }

  /// 编辑分组（对应原项目 Line 98-110）
  /// alert(title = R.string.group_edit) { hint = R.string.group_name }
  /// R.string.group_edit = "编辑分组", R.string.group_name = "分组名称"
  void _editGroup(String oldGroupName) {
    final controller = TextEditingController(text: oldGroupName);

    unawaited(
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('group_edit'.getString(context)),
          content: TextField(
            controller: controller,
            decoration: InputDecoration(
              hintText: 'group_name'.getString(context),
            ),
            autofocus: true,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('cancel'.getString(context)),
            ),
            ElevatedButton(
              onPressed: () async {
                final newGroupName = controller.text.trim();
                if (newGroupName.isNotEmpty && newGroupName != oldGroupName) {
                  // 提前捕获 navigator
                  final navigator = Navigator.of(context);
                  await ref
                      .read(rssSourceViewModelProvider.notifier)
                      .upGroup(oldGroupName, newGroupName);
                  if (mounted) {
                    navigator.pop();
                    // Stream 监听会自动更新 UI
                  }
                }
              },
              child: Text('confirm'.getString(context)),
            ),
          ],
        ),
      ),
    );
  }

  /// 删除分组（对应原项目 Line 139-143）
  /// 注意：原项目直接调用 viewModel.delGroup(it)，无确认对话框
  Future<void> _delGroup(String groupName) async {
    await ref.read(rssSourceViewModelProvider.notifier).delGroup(groupName);
    // Stream 监听会自动更新 UI
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      controller: _dragController,
      initialChildSize: _initialChildSize,
      minChildSize: _minChildSize,
      maxChildSize: _maxChildSize,
      snap: true,
      builder: (context, scrollController) {
        return ColoredBox(
          // 对齐原项目 dialog_recycler_view.xml 的整体背景色（backgroundColor）
          color: Theme.of(context).scaffoldBackgroundColor,
          child: Column(
            children: [
              // 顶部拖拽手柄（项目规范：所有弹窗顶部居中可拖拽手柄）
              _buildDragHandle(),
              // Toolbar 区域（对应原项目 toolBar）
              _buildHeader(),
              // 列表区域（对应原项目 recyclerView）
              Expanded(
                child: _groups.isEmpty
                    ? EmptyView(text: 'no_groups'.getString(context))
                    : ListView.builder(
                        controller: scrollController,
                        itemCount: _groups.length,
                        itemBuilder: (context, index) {
                          final group = _groups[index];
                          return ListTile(
                            title: Text(group),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // tvEdit（对应原项目 tv_edit）
                                IconButton(
                                  icon: const Icon(Icons.edit),
                                  onPressed: () => _editGroup(group),
                                  tooltip: 'edit'.getString(context),
                                ),
                                // tvDel（对应原项目 tv_del）
                                IconButton(
                                  icon: const Icon(Icons.delete),
                                  onPressed: () => _delGroup(group),
                                  tooltip: 'delete'.getString(context),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
              // 底部确定按钮（对应原项目 tvOk，accentColor 文字色）
              _buildFooter(),
            ],
          ),
        );
      },
    );
  }

  /// 构建顶部拖拽手柄（项目规范：所有弹窗顶部居中可拖拽手柄）
  Widget _buildDragHandle() {
    return GestureDetector(
      // 手柄本身不响应点击，仅作为视觉提示
      onTap: () {},
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Center(
          child: Container(
            width: 32,
            height: 4,
            decoration: BoxDecoration(
              color: Theme.of(
                context,
              ).textTheme.bodyMedium?.color?.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
      ),
    );
  }

  /// 构建顶部标题栏（对应原项目 Toolbar）
  /// toolBar.title = R.string.group_manage = "分组管理"
  /// toolBar.inflateMenu(R.menu.group_manage) - 仅 menu_add（添加分组）
  Widget _buildHeader() {
    return AppBar(
      title: Text('group_manage'.getString(context)),
      automaticallyImplyLeading: false,
      actions: [
        // 对应原项目 R.menu.group_manage 的 menu_add（showAsAction="always"）
        // R.string.add_group = "添加分组"
        IconButton(
          icon: const Icon(Icons.add),
          tooltip: 'add_group'.getString(context),
          onPressed: _addGroup,
        ),
      ],
    );
  }

  /// 构建底部确定按钮（对应原项目 tvOk）
  /// tvOk.setTextColor(requireContext().accentColor)
  /// tvOk.text = R.string.ok = "确定"
  Widget _buildFooter() {
    final accentColor = Color(ThemeConfig.getAccentColor());
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                'ok'.getString(context),
                style: TextStyle(color: accentColor),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
