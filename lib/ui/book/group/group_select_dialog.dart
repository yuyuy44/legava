import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/data/entities/book_group.dart';
import 'package:legava/utils/app_i18n.dart';

import 'group_view_model.dart';
import 'group_edit_dialog.dart';

/// 分组选择对话框 - 对应原 Android 项目的 GroupSelectDialog
class GroupSelectDialog extends ConsumerStatefulWidget {
  final int groupId; // 当前选中的分组 ID（位掩码）
  final int requestCode;

  const GroupSelectDialog({super.key, this.groupId = 0, this.requestCode = -1});

  @override
  ConsumerState<GroupSelectDialog> createState() => _GroupSelectDialogState();
}

class _GroupSelectDialogState extends ConsumerState<GroupSelectDialog> {
  late int _selectedGroupId;
  List<BookGroup> _groups = [];

  @override
  void initState() {
    super.initState();
    _selectedGroupId = widget.groupId;
  }

  @override
  Widget build(BuildContext context) {
    final groupState = ref.watch(groupViewModelProvider);
    final notifier = ref.read(groupViewModelProvider.notifier);

    _groups = groupState.groupList;

    return AlertDialog(
      title: Text('select_group'.getString(context)),
      content: SizedBox(
        width: double.maxFinite,
        child: groupState.isLoading
            ? const Center(child: CircularProgressIndicator())
            : groupState.error != null
            ? Text(AppI18n.tFormat('error_arg', [groupState.error]))
            : ReorderableListView.builder(
                shrinkWrap: true,
                itemCount: _groups.length,
                onReorderItem: (oldIndex, newIndex) {
                  setState(() {
                    final item = _groups.removeAt(oldIndex);
                    _groups.insert(newIndex, item);
                  });
                  // 更新顺序
                  unawaited(notifier.updateGroupOrder(_groups));
                },
                itemBuilder: (context, index) {
                  final group = _groups[index];
                  final isSelected = (_selectedGroupId & group.groupId) > 0;

                  return ListTile(
                    key: ValueKey(group.groupId),
                    leading: Checkbox(
                      value: isSelected,
                      onChanged: (checked) {
                        setState(() {
                          if (checked!) {
                            _selectedGroupId += group.groupId;
                          } else {
                            _selectedGroupId -= group.groupId;
                          }
                        });
                      },
                    ),
                    title: Text(group.groupName),
                    trailing: IconButton(
                      icon: const Icon(Icons.edit),
                      onPressed: () {
                        _showEditDialog(context, group, notifier);
                      },
                    ),
                  );
                },
              ),
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.add),
          onPressed: () {
            _showAddDialog(context, notifier);
          },
          tooltip: 'add_group'.getString(context),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('cancel'.getString(context)),
        ),
        ElevatedButton(
          onPressed: () {
            // 返回选中的分组 ID
            Navigator.pop(context, _selectedGroupId);
          },
          child: Text('confirm'.getString(context)),
        ),
      ],
    );
  }

  /// 显示添加分组对话框
  void _showAddDialog(BuildContext context, GroupViewModel notifier) {
    unawaited(
      showDialog(
        context: context,
        builder: (context) => GroupEditDialog(
          onSave: (groupName, bookSort, enableRefresh, cover) async {
            await notifier.addGroup(
              groupName: groupName,
              bookSort: bookSort,
              enableRefresh: enableRefresh,
              cover: cover,
            );
            if (!context.mounted) return;
            final navigator = Navigator.of(context);
            navigator.pop();
          },
        ),
      ),
    );
  }

  /// 显示编辑分组对话框
  void _showEditDialog(
    BuildContext context,
    BookGroup group,
    GroupViewModel notifier,
  ) {
    unawaited(
      showDialog(
        context: context,
        builder: (context) => GroupEditDialog(
          group: group,
          onSave: (groupName, bookSort, enableRefresh, cover) async {
            final updatedGroup = group.copyWith(
              groupName: groupName,
              bookSort: bookSort,
              enableRefresh: enableRefresh,
              cover: cover,
            );
            final navigator = Navigator.of(context);
            await notifier.updateGroups([updatedGroup]);
            if (!context.mounted) return;
            navigator.pop();
          },
          onDelete: () async {
            final navigator = Navigator.of(context);
            await notifier.deleteGroup(group);
            if (!context.mounted) return;
            navigator.pop();
          },
        ),
      ),
    );
  }
}
