import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/entities/book.dart';
import 'cache_view_model.dart';
import '../group/group_select_dialog.dart';
import '../../file/file_picker_dialog.dart';
import '../../file/handle_file_contract.dart';

/// 缓存管理界面 - 对应原 Android 项目的 CacheActivity
class CacheActivity extends ConsumerStatefulWidget {
  final int? groupId; // 可选的分组 ID

  const CacheActivity({super.key, this.groupId});

  @override
  ConsumerState<CacheActivity> createState() => _CacheActivityState();
}

class _CacheActivityState extends ConsumerState<CacheActivity> {
  @override
  void initState() {
    super.initState();

    // 如果传入了分组 ID，设置分组筛选
    if (widget.groupId != null && widget.groupId! > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref
            .read(cacheViewModelProvider.notifier)
            .setGroupFilter(widget.groupId!);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(cacheViewModelProvider);
    final notifier = ref.read(cacheViewModelProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('缓存管理'),
        actions: [
          // 删除所有缓存按钮
          IconButton(
            icon: const Icon(Icons.delete_sweep),
            tooltip: '删除所有缓存',
            onPressed: state.bookList.isEmpty
                ? null
                : () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('确认删除'),
                        content: const Text('确定要删除所有书籍的缓存吗？此操作不可恢复。'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('取消'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(context, true),
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.red,
                            ),
                            child: const Text('删除'),
                          ),
                        ],
                      ),
                    );

                    if (confirmed == true) {
                      if (!context.mounted) return;
                      final messenger = ScaffoldMessenger.of(context);
                      try {
                        await notifier.deleteAllCache();
                        if (!mounted) return;
                        messenger.showSnackBar(
                          const SnackBar(content: Text('已删除所有缓存')),
                        );
                      } catch (e) {
                        if (!mounted) return;
                        messenger.showSnackBar(
                          SnackBar(content: Text('删除失败: $e')),
                        );
                      }
                    }
                  },
          ),
          // 分组筛选按钮
          IconButton(
            icon: const Icon(Icons.filter_list),
            tooltip: '分组筛选',
            onPressed: () async {
              final result = await showDialog<int>(
                context: context,
                builder: (context) => const GroupSelectDialog(),
              );

              if (result != null && mounted) {
                notifier.setGroupFilter(result);
              }
            },
          ),
        ],
      ),
      body: state.isLoading && state.bookList.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : state.error != null
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('错误: ${state.error}'),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => notifier.loadBooks(),
                    child: const Text('重试'),
                  ),
                ],
              ),
            )
          : state.bookList.isEmpty
          ? const Center(child: Text('没有可管理的缓存书籍'))
          : RefreshIndicator(
              onRefresh: () => notifier.loadBooks(),
              child: ListView.builder(
                itemCount: state.bookList.length,
                itemBuilder: (context, index) {
                  final book = state.bookList[index];
                  final cachedCount = notifier.getCachedChapterCount(book);
                  final totalCount = notifier.getTotalChapterCount(book);
                  final progress = notifier.getCacheProgress(book);

                  return Card(
                    margin: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundImage:
                            book.coverUrl != null && book.coverUrl!.isNotEmpty
                            ? NetworkImage(book.coverUrl!)
                            : null,
                        child: book.coverUrl == null || book.coverUrl!.isEmpty
                            ? Text(book.name.substring(0, 1))
                            : null,
                      ),
                      title: Text(book.name),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('作者: ${book.author}'),
                          Text('缓存: $cachedCount / $totalCount 章'),
                          if (totalCount > 0)
                            LinearProgressIndicator(
                              value: progress,
                              minHeight: 4,
                            ),
                        ],
                      ),
                      trailing: PopupMenuButton<String>(
                        onSelected: (value) async {
                          switch (value) {
                            case 'export_txt':
                              // 导出为 TXT
                              _showExportDialog(context, book, 'txt');
                              break;
                            case 'export_epub':
                              // 导出为 EPUB
                              _showExportDialog(context, book, 'epub');
                              break;
                            case 'delete_cache':
                              final confirmed = await showDialog<bool>(
                                context: context,
                                builder: (context) => AlertDialog(
                                  title: const Text('确认删除'),
                                  content: Text('确定要删除《${book.name}》的缓存吗？'),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(context, false),
                                      child: const Text('取消'),
                                    ),
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(context, true),
                                      style: TextButton.styleFrom(
                                        foregroundColor: Colors.red,
                                      ),
                                      child: const Text('删除'),
                                    ),
                                  ],
                                ),
                              );

                              if (confirmed == true) {
                                if (!context.mounted) return;
                                final messenger = ScaffoldMessenger.of(context);
                                try {
                                  await notifier.deleteBookCache(book);
                                  if (!mounted) return;
                                  messenger.showSnackBar(
                                    const SnackBar(content: Text('缓存已删除')),
                                  );
                                } catch (e) {
                                  if (!mounted) return;
                                  messenger.showSnackBar(
                                    SnackBar(content: Text('删除失败: $e')),
                                  );
                                }
                              }
                              break;
                          }
                        },
                        itemBuilder: (context) => [
                          PopupMenuItem<String>(
                            value: 'export_txt',
                            child: const Text('导出为 TXT'),
                          ),
                          PopupMenuItem<String>(
                            value: 'export_epub',
                            child: const Text('导出为 EPUB'),
                          ),
                          PopupMenuItem<String>(
                            value: 'delete_cache',
                            child: const Text(
                              '删除缓存',
                              style: TextStyle(color: Colors.red),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }

  /// 显示导出对话框
  void _showExportDialog(BuildContext context, Book book, String exportType) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('选择导出目录'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.folder),
              title: const Text('选择文件夹'),
              onTap: () async {
                Navigator.pop(dialogContext);
                // 显示文件选择器
                final result = await showDialog<String>(
                  context: context,
                  builder: (context) => FilePickerDialog(
                    mode: HandleFileContract.dir,
                    title: '选择导出目录',
                    callback: _ExportFilePickerCallback((path) {
                      Navigator.pop(context, path);
                    }),
                  ),
                );

                if (result != null && mounted) {
                  // 调用 ViewModel 导出书籍
                  final notifier = ref.read(cacheViewModelProvider.notifier);
                  final outputPath = await notifier.exportBook(
                    book,
                    result,
                    exportType,
                  );

                  if (context.mounted) {
                    final messenger = ScaffoldMessenger.of(context);
                    if (outputPath != null) {
                      messenger.showSnackBar(
                        SnackBar(content: Text('导出成功: $outputPath')),
                      );
                    } else {
                      messenger.showSnackBar(
                        const SnackBar(content: Text('导出失败')),
                      );
                    }
                  }
                }
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消'),
          ),
        ],
      ),
    );
  }
}

/// 文件选择器回调实现
class _ExportFilePickerCallback implements FilePickerCallback {
  final void Function(String?) _callback;

  _ExportFilePickerCallback(this._callback);

  @override
  void onResult(String? path) {
    _callback(path);
  }
}
