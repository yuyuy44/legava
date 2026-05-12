import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/entities/bookmark.dart';
import 'package:legado_flutter/ui/file/file_picker_dialog.dart';
import 'package:legado_flutter/ui/file/handle_file_contract.dart';
import 'all_bookmark_view_model.dart';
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
  void initState() {
    super.initState();

    // 加载所有书签
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(allBookmarkProvider.notifier).loadAllBookmarks();
    });
  }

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
          : ListView.builder(
              itemCount: state.bookmarks.length,
              itemBuilder: (context, index) {
                final bookmark = state.bookmarks[index];
                return _buildBookmarkAdapter(bookmark, index);
              },
            ),
    );
  }

  /// 构建书签项
  Widget _buildBookmarkAdapter(Bookmark bookmark, int index) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: ListTile(
        title: Text(
          bookmark.chapterName,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${bookmark.bookName} - ${bookmark.bookAuthor}'),
            const SizedBox(height: 4),
            Text(
              bookmark.content,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        trailing: IconButton(
          icon: const Icon(Icons.delete),
          onPressed: () {
            _showDeleteConfirmDialog(bookmark, index);
          },
        ),
        onTap: () async {
          // 显示书签编辑对话框（对应原项目 Line 78-80）
          await showDialog(
            context: context,
            builder: (context) => BookmarkDialog(
              bookmark: bookmark,
              position: index,
              onDelete: () async {
                await ref
                    .read(allBookmarkProvider.notifier)
                    .deleteBookmark(bookmark);
                if (!context.mounted) return;
                final navigator = Navigator.of(context);
                navigator.pop();
              },
              onUpdate: (updatedBookmark) async {
                await ref
                    .read(allBookmarkProvider.notifier)
                    .updateBookmark(updatedBookmark);
                if (!context.mounted) return;
                final navigator = Navigator.of(context);
                navigator.pop();
              },
            ),
          );
        },
      ),
    );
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
