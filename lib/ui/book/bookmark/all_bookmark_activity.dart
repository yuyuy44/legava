import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/entities/bookmark.dart';
import 'package:legado_flutter/ui/file/file_picker_dialog.dart';
import 'package:legado_flutter/ui/file/handle_file_contract.dart';
import 'all_bookmark_view_model.dart';
import 'bookmark_adapter.dart';
import 'bookmark_decoration.dart';
import 'bookmark_dialog.dart';

/// 所有书签界面 - 对应原 Android 项目的 AllBookmarkActivity
class AllBookmarkActivity extends ConsumerStatefulWidget {
  const AllBookmarkActivity({super.key});

  @override
  ConsumerState<AllBookmarkActivity> createState() =>
      _AllBookmarkActivityState();
}

class _AllBookmarkActivityState extends ConsumerState<AllBookmarkActivity> {
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(allBookmarkProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('所有书签'),
        actions: [
          IconButton(
            icon: const Icon(Icons.file_download),
            tooltip: '导出为 JSON',
            onPressed: () {
              _pickDirectoryAndExport('json');
            },
          ),
          IconButton(
            icon: const Icon(Icons.description),
            tooltip: '导出为 Markdown',
            onPressed: () {
              _pickDirectoryAndExport('md');
            },
          ),
        ],
      ),
      body: state.isLoading
          ? const Center(child: CircularProgressIndicator())
          : state.error != null
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('错误: ${state.error}'),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () {
                      ref.read(allBookmarkProvider.notifier).loadAllBookmarks();
                    },
                    child: const Text('重试'),
                  ),
                ],
              ),
            )
          : state.bookmarks.isEmpty
          ? const Center(child: Text('暂无书签'))
          : _buildStickyHeaderList(state.bookmarks),
    );
  }

  /// 构建带粘性分组头部的书签列表（对应原项目 BookmarkDecoration + AllBookmarkActivity）
  Widget _buildStickyHeaderList(List<Bookmark> bookmarks) {
    final adapter = BookmarkAdapter(
      bookmarks: bookmarks,
      callback: _AllBookmarkCallback(this),
    );
    final decoration = BookmarkDecoration(adapter: adapter);
    final positions = List.generate(bookmarks.length, (i) => i);
    return decoration.buildStickyHeaderList(context, positions);
  }

  /// 选择目录并导出
  Future<void> _pickDirectoryAndExport(String format) async {
    // 显示文件选择器（对应原项目 Line 67-73）
    final result = await showDialog<String>(
      context: context,
      builder: (context) => FilePickerDialog(
        mode: HandleFileContract.dir,
        title: '选择导出目录',
        callback: _FilePickerCallback((path) {
          Navigator.pop(context, path);
        }),
      ),
    );

    if (result != null && mounted) {
      try {
        final notifier = ref.read(allBookmarkProvider.notifier);

        if (format == 'json') {
          await notifier.exportBookmarkJson(result);
          if (mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text('导出成功')));
          }
        } else {
          await notifier.exportBookmarkMd(result);
          if (mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text('导出成功')));
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('导出失败: $e')));
        }
      }
    }
  }

  /// 显示删除确认对话框
  Future<void> _showDeleteConfirmDialog(Bookmark bookmark, int index) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认删除'),
        content: const Text('确定要删除此书签吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await ref.read(allBookmarkProvider.notifier).deleteBookmark(bookmark);
    }
  }

  /// 显示书签编辑对话框（对应原项目 Line 78-80）
  Future<void> _showBookmarkDialog(Bookmark bookmark, int position) async {
    await showDialog(
      context: context,
      builder: (context) => BookmarkDialog(
        bookmark: bookmark,
        position: position,
        onDelete: () async {
          await ref.read(allBookmarkProvider.notifier).deleteBookmark(bookmark);
          if (!context.mounted) return;
          Navigator.of(context).pop();
        },
        onUpdate: (updatedBookmark) async {
          await ref
              .read(allBookmarkProvider.notifier)
              .updateBookmark(updatedBookmark);
          if (!context.mounted) return;
          Navigator.of(context).pop();
        },
      ),
    );
  }
}

/// 文件选择器回调实现
class _FilePickerCallback implements FilePickerCallback {
  final void Function(String?) _callback;

  _FilePickerCallback(this._callback);

  @override
  void onResult(String? path) {
    _callback(path);
  }
}

/// 书签适配器回调实现 - 处理书签点击事件
class _AllBookmarkCallback implements BookmarkAdapterCallback {
  final _AllBookmarkActivityState _state;

  _AllBookmarkCallback(this._state);

  @override
  void onItemClick(Bookmark bookmark, int position) {
    _state._showBookmarkDialog(bookmark, position);
  }
}
