import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/ui/file/file_picker_dialog.dart';
import 'package:legado_flutter/ui/file/handle_file_contract.dart';

/// 导入书籍基类 - 对应原 Android 项目的 BaseImportBookActivity
abstract class BaseImportBookActivity extends ConsumerStatefulWidget {
  const BaseImportBookActivity({super.key});
}

abstract class BaseImportBookActivityState<T extends BaseImportBookActivity>
    extends ConsumerState<T> {
  final TextEditingController _searchController = TextEditingController();
  String _filterKey = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// 获取搜索控制器
  TextEditingController get searchController => _searchController;

  /// 获取过滤关键词
  String get filterKey => _filterKey;

  /// 更新过滤关键词
  void updateFilterKey(String key) {
    setState(() {
      _filterKey = key;
    });
  }

  /// 构建搜索栏
  Widget buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          hintText: '搜索...',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _filterKey.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _searchController.clear();
                    updateFilterKey('');
                  },
                )
              : null,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 12,
          ),
        ),
        onChanged: updateFilterKey,
      ),
    );
  }

  /// 检查并设置书籍存储位置
  /// 返回 true 表示已设置，false 表示用户取消
  Future<bool> checkAndSetBookStorage() async {
    // 如果已经设置了默认存储位置，直接返回（对应原项目 Line 70-73）
    final defaultUri = AppConfig().defaultBookTreeUri;
    if (defaultUri != null && defaultUri.isNotEmpty) {
      return true;
    }

    // 显示对话框提示用户选择存储位置（对应原项目 Line 75-119）
    if (!mounted) return false;

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('选择书籍文件夹'),
        content: const SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('请选择一个文件夹用于保存导入的书籍。'),
              SizedBox(height: 16),
              Text(
                '注意：\n'
                '1. 请确保应用有访问该文件夹的权限\n'
                '2. 建议选择专门的书籍存储目录\n'
                '3. 一旦设置，所有导入的书籍将保存在此目录',
                style: TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () async {
              // 显示文件选择器（对应原项目 Line 106-112）
              final selectedPath = await _selectDirectory();
              if (selectedPath != null && context.mounted) {
                AppConfig().defaultBookTreeUri = selectedPath;
                Navigator.pop(context, true);
              }
            },
            child: const Text('选择文件夹'),
          ),
        ],
      ),
    );

    return result ?? false;
  }

  /// 选择目录
  Future<String?> _selectDirectory() async {
    // 使用 FilePickerDialog 选择目录
    final result = await showDialog<String>(
      context: context,
      builder: (context) => FilePickerDialog(
        mode: HandleFileContract.dir,
        title: '选择书籍存储目录',
        callback: _DirPickerCallback((path) {
          Navigator.pop(context, path);
        }),
      ),
    );

    return result;
  }
}

/// 文件选择器回调实现
class _DirPickerCallback implements FilePickerCallback {
  final void Function(String?) _callback;

  _DirPickerCallback(this._callback);

  @override
  void onResult(String? path) {
    _callback(path);
  }
}
