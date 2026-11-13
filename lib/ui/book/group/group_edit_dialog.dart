import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/data/entities/book_group.dart';
import 'package:legava/ui/file/file_picker_dialog.dart';
import 'package:legava/ui/file/handle_file_contract.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/md5_utils.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import 'dart:async';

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

  /// 选择封面图片（对应原项目 Line 39-57）
  ///
  /// 对应原项目: 使用 MD5Utils.md5Encode 对输入流进行 MD5 哈希命名，
  /// 保存到 externalFiles/covers 目录
  Future<void> _selectCover() async {
    // 显示文件选择器
    final result = await showDialog<String>(
      context: context,
      builder: (context) => FilePickerDialog(
        mode: HandleFileContract.image,
        title: 'select_cover_image'.getString(context),
        callback: _ImagePickerCallback((path) {
          Navigator.pop(context, path);
        }),
      ),
    );

    if (result == null || !mounted) return;

    try {
      // 对应原项目 Line 43-52:
      // 读取文件字节并计算 MD5 哈希作为文件名
      final sourceFile = File(result);
      final fileBytes = await sourceFile.readAsBytes();
      final md5Hash = MD5Utils.md5EncodeFile(fileBytes);

      // 获取文件扩展名（对应原项目 suffix = fileDoc.name.substringAfterLast(".")）
      final suffix = path.extension(result);

      // 文件名: md5Hash.suffix（对应原项目 MD5Utils.md5Encode(tmp) + ".$suffix"）
      final fileName = '$md5Hash$suffix';

      // 获取外部文件目录（对应原项目 requireContext().externalFiles）
      final externalDir = await getExternalStorageDirectory();
      if (externalDir == null) return;
      final coversDir = Directory('${externalDir.path}/covers');
      if (!await coversDir.exists()) {
        await coversDir.create(recursive: true);
      }

      // 创建目标文件（对应原项目 FileUtils.createFileIfNotExist(file, "covers", fileName)）
      final coverPath = '${coversDir.path}/$fileName';

      // 复制文件（对应原项目 inputStream.copyTo(outputStream)）
      await sourceFile.copy(coverPath);

      if (!mounted) return;
      setState(() {
        _cover = coverPath;
      });
    } catch (e) {
      // 对应原项目 appCtx.toastOnUi(e.localizedMessage)
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppI18n.tFormat('select_cover_failed_arg', [e])),
        ),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.group?.groupName ?? '',
    );
    _bookSort = widget.group?.bookSort ?? -1;
    // 对应原项目：校验 bookSort 是否在有效范围内，不在则重置为 -1
    if (_bookSort + 1 < 0 || _bookSort + 1 > 4) {
      _bookSort = -1;
    }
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
      title: Text(
        widget.group == null
            ? 'add_group'.getString(context)
            : 'group_edit'.getString(context),
      ),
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
                          cacheWidth: 240,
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
                    : Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.add_photo_alternate,
                              size: 48,
                              color: Colors.grey,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'click_select_cover'.getString(context),
                              style: const TextStyle(color: Colors.grey),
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
              decoration: InputDecoration(
                labelText: 'group_name'.getString(context),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),

            // 排序方式
            DropdownButtonFormField<int>(
              initialValue: _bookSort,
              decoration: InputDecoration(
                labelText: 'sort_method'.getString(context),
                border: const OutlineInputBorder(),
              ),
              items: [
                DropdownMenuItem(
                  value: -1,
                  child: Text('manual'.getString(context)),
                ),
                DropdownMenuItem(
                  value: 0,
                  child: Text('update_time'.getString(context)),
                ),
                DropdownMenuItem(
                  value: 1,
                  child: Text('book_name'.getString(context)),
                ),
                DropdownMenuItem(
                  value: 2,
                  child: Text('author'.getString(context)),
                ),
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
              title: Text('allow_drop_down_refresh'.getString(context)),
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
              // 对应原项目 GroupEditDialog.deleteGroup Line 132-138
              // alert(R.string.delete, R.string.sure_del) { yesButton { ok() }; noButton() }
              unawaited(
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: Text('delete'.getString(context)),
                    content: Text('sure_del'.getString(context)),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text('no'.getString(context)),
                      ),
                      TextButton(
                        onPressed: () {
                          Navigator.pop(context); // 关闭确认对话框
                          widget.onDelete!(); // 调用删除回调
                          Navigator.pop(context); // 关闭编辑对话框
                        },
                        child: Text('yes'.getString(context)),
                      ),
                    ],
                  ),
                ),
              );
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text('delete'.getString(context)),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('cancel'.getString(context)),
        ),
        ElevatedButton(
          onPressed: () {
            final groupName = _nameController.text.trim();
            if (groupName.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('group_name_empty'.getString(context))),
              );
              return;
            }

            widget.onSave(groupName, _bookSort, _enableRefresh, _cover);
            Navigator.pop(context, true);
          },
          child: Text('save'.getString(context)),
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
