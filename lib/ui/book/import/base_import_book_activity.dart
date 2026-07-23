import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/ui/file/file_picker_dialog.dart';
import 'package:legava_flutter/ui/file/handle_file_contract.dart';
import 'package:legava_flutter/utils/app_i18n.dart';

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
          hintText: 'search'.getString(context),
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
  ///
  /// 对应原项目 BaseImportBookActivity.setBookStorage() L52-81:
  /// - 测试 defaultBookTreeUri 是否已设置
  /// - 若未设置,加载 storageHelp.md 显示在 alert(hint, storageHelp) 中
  /// - okButton 启动目录选择,cancelButton 取消
  Future<bool> checkAndSetBookStorage() async {
    // 如果已经设置了默认存储位置，直接返回（对应原项目 Line 58-62）
    final defaultUri = AppConfig().defaultBookTreeUri;
    if (defaultUri != null && defaultUri.isNotEmpty) {
      return true;
    }

    // 加载 storageHelp.md 内容（对应原项目 Line 64: val storageHelp = String(assets.open("storageHelp.md").readBytes())）
    final storageHelp = await _loadStorageHelp();

    if (!mounted) return false;

    // 显示对话框提示用户选择存储位置（对应原项目 Line 66: alert(hint, storageHelp)）
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('select_book_dir'.getString(dialogContext)),
        content: SizedBox(
          width: double.maxFinite,
          height: 240,
          child: SingleChildScrollView(
            child: MarkdownBody(
              data: storageHelp,
              selectable: true,
              styleSheet: MarkdownStyleSheet(
                p: const TextStyle(fontSize: 14),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text('cancel'.getString(dialogContext)),
          ),
          ElevatedButton(
            onPressed: () async {
              // 显示文件选择器（对应原项目 Line 68-71: localBookTreeSelect.launch）
              final selectedPath = await _selectDirectory();
              if (selectedPath != null && dialogContext.mounted) {
                AppConfig().defaultBookTreeUri = selectedPath;
                Navigator.pop(dialogContext, true);
              }
            },
            child: Text('select_folder'.getString(dialogContext)),
          ),
        ],
      ),
    );

    return result ?? false;
  }

  /// 加载 storageHelp.md 内容（对应原项目 assets.open("storageHelp.md").readBytes()）
  ///
  /// 加载失败时返回兜底提示文本
  Future<String> _loadStorageHelp() async {
    try {
      return await rootBundle.loadString('assets/docs/storageHelp.md');
    } catch (_) {
      return AppI18n.t('storage_help_fallback');
    }
  }

  /// 选择目录
  Future<String?> _selectDirectory() async {
    // 使用 FilePickerDialog 选择目录
    final result = await showDialog<String>(
      context: context,
      builder: (context) => FilePickerDialog(
        mode: HandleFileContract.dir,
        title: 'select_book_storage_dir'.getString(context),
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
