import 'dart:io';
import 'package:flutter/material.dart';
import 'package:legado_flutter/data/entities/book_group.dart';
import 'package:legado_flutter/ui/file/file_picker_dialog.dart';
import 'package:legado_flutter/ui/file/handle_file_contract.dart';

/// 分组编辑对话框 - 对应原 Android 项目的 GroupEditDialog
class GroupEditDialog extends StatefulWidget {
  final BookGroup? group;
  final Function(
    String groupName,
    int bookSort,
    bool enableRefresh,
    String? cover,
  )
  onSave;
  final VoidCallback? onDelete;

  const GroupEditDialog({
    super.key,
    this.group,
    required this.onSave,
    this.onDelete,
  });

  @override
  State<GroupEditDialog> createState() => _GroupEditDialogState();
}

class _GroupEditDialogState extends State<GroupEditDialog> {
  late TextEditingController _nameController;
  int _bookSort = -1; // -1: 手动, 0: 更新时间, 1: 书名, 2: 作者
  bool _enableRefresh = true;
  String? _cover;

  /// 选择封面图片（对应原项目 Line 83-87）
  Future<void> _selectCover() async {
    // 显示文件选择器
    final result = await showDialog<String>(
      context: context,
      builder: (context) => FilePickerDialog(
        mode: HandleFileContract.image,
        title: '选择封面图片',
        callback: _ImagePickerCallback((path) {
          Navigator.pop(context, path);
        }),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _cover = result;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.group?.groupName ?? '',
    );
    _bookSort = widget.group?.bookSort ?? -1;
    _enableRefresh = widget.group?.enableRefresh ?? true;
    _cover = widget.group?.cover;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.group == null ? '添加分组' : '编辑分组'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 封面图片（对应原项目 Line 71, 83-87）
            GestureDetector(
              onTap: _selectCover,
              child: Container(
                width: 120,
                height: 160,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: _cover != null && _cover!.isNotEmpty
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.file(
                          File(_cover!),
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return const Center(
                              child: Icon(
                                Icons.image,
                                size: 48,
                                color: Colors.grey,
                              ),
                            );
                          },
                        ),
                      )
                    : const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.add_photo_alternate,
                              size: 48,
                              color: Colors.grey,
                            ),
                            SizedBox(height: 8),
                            Text(
                              '点击选择封面',
                              style: TextStyle(color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 16),

            // 分组名称
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: '分组名称',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),

            // 排序方式
            DropdownButtonFormField<int>(
              initialValue: _bookSort,
              decoration: const InputDecoration(
                labelText: '排序方式',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: -1, child: Text('手动')),
                DropdownMenuItem(value: 0, child: Text('更新时间')),
                DropdownMenuItem(value: 1, child: Text('书名')),
                DropdownMenuItem(value: 2, child: Text('作者')),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() {
                    _bookSort = value;
                  });
                }
              },
            ),
            const SizedBox(height: 16),

            // 启用刷新
            SwitchListTile(
              title: const Text('启用自动刷新'),
              value: _enableRefresh,
              onChanged: (value) {
                setState(() {
                  _enableRefresh = value;
                });
              },
            ),

            // 启用刷新
            SwitchListTile(
              title: const Text('启用自动刷新'),
              value: _enableRefresh,
              onChanged: (value) {
                setState(() {
                  _enableRefresh = value;
                });
              },
            ),
          ],
        ),
      ),
      actions: [
        if (widget.group != null && widget.onDelete != null)
          TextButton(
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('确认删除'),
                  content: const Text('确定要删除这个分组吗？'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('取消'),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.pop(context); // 关闭确认对话框
                        widget.onDelete!(); // 调用删除回调
                      },
                      style: TextButton.styleFrom(foregroundColor: Colors.red),
                      child: const Text('删除'),
                    ),
                  ],
                ),
              );
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('删除'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        ElevatedButton(
          onPressed: () {
            final groupName = _nameController.text.trim();
            if (groupName.isEmpty) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('分组名称不能为空')));
              return;
            }

            widget.onSave(groupName, _bookSort, _enableRefresh, _cover);
          },
          child: const Text('保存'),
        ),
      ],
    );
  }
}

/// 文件选择器回调实现
class _ImagePickerCallback implements FilePickerCallback {
  final void Function(String?) _callback;

  _ImagePickerCallback(this._callback);

  @override
  void onResult(String? path) {
    _callback(path);
  }
}
