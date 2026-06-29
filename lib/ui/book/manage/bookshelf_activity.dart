import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../main/bookshelf/bookshelf_view_model.dart'; // BookshelfViewModel
import 'package:legado_flutter/data/entities/book.dart';
import '../info/book_info_activity.dart';
import '../read/open_read_book.dart';
import '../search/book_search_activity.dart';
import '../import/local/import_local_activity.dart';
import '../../config/config_activity.dart';
import '../../qrcode/qrcode_activity.dart';
import '../../association/import_book_source_dialog.dart';
import '../../file/file_picker_dialog.dart';
import '../../file/handle_file_contract.dart';
import 'bookshelf_manage_view_model.dart';

/// 书架界面 - 对应原 Android 项目的 BookshelfFragment
class BookshelfActivity extends ConsumerStatefulWidget {
  const BookshelfActivity({super.key});

  @override
  ConsumerState<BookshelfActivity> createState() => _BookshelfActivityState();
}

class _BookshelfActivityState extends ConsumerState<BookshelfActivity> {
  bool _isGridView = true;

  @override
  void initState() {
    super.initState();
    // 加载书籍列表
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(bookshelfProvider.notifier).loadBooks();
    });
  }

  @override
  Widget build(BuildContext context) {
    final bookState = ref.watch(bookshelfProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('书架'),
        actions: [
          IconButton(
            icon: Icon(_isGridView ? Icons.view_list : Icons.grid_view),
            onPressed: () {
              setState(() {
                _isGridView = !_isGridView;
              });
            },
            tooltip: _isGridView ? '列表视图' : '网格视图',
          ),
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
              // 打开搜索界面
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const SearchScreen()),
              );
            },
            tooltip: '搜索',
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              switch (value) {
                case 'import_local':
                  _importLocalBook();
                  break;
                case 'import_source':
                  _importBookSource();
                  break;
                case 'settings':
                  // 打开设置界面
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const ConfigActivity(configTag: ''),
                    ),
                  );
                  break;
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem<String>(
                value: 'import_local',
                child: Row(
                  children: [
                    Icon(Icons.add),
                    SizedBox(width: 8),
                    Text('导入本地书籍'),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'import_source',
                child: Row(
                  children: [
                    Icon(Icons.link),
                    SizedBox(width: 8),
                    Text('导入书源'),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'settings',
                child: Row(
                  children: [
                    Icon(Icons.settings),
                    SizedBox(width: 8),
                    Text('设置'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: bookState.isLoading
          ? const Center(child: CircularProgressIndicator())
          : bookState.books.isEmpty
          ? _buildEmptyView()
          : _buildBookList(bookState.books),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          _showImportDialog();
        },
        tooltip: '添加',
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildEmptyView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.menu_book,
            size: 100,
            color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 16),
          Text(
            '书架为空',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '点击右上角 + 添加书籍',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBookList(List<Book> books) {
    if (_isGridView) {
      return GridView.builder(
        padding: const EdgeInsets.all(8),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          childAspectRatio: 0.6,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
        ),
        itemCount: books.length,
        itemBuilder: (context, index) {
          return _buildBookGridAdapter(books[index]);
        },
      );
    } else {
      return ListView.builder(
        itemCount: books.length,
        itemBuilder: (context, index) {
          return _buildBookListAdapter(books[index]);
        },
      );
    }
  }

  Widget _buildBookGridAdapter(Book book) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          // 打开阅读器
          _openBook(book);
        },
        onLongPress: () {
          _showBookOptions(book);
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  book.getCoverUrl() != null && book.getCoverUrl()!.isNotEmpty
                      ? Image(
                          image: ResizeImage(
                            NetworkImage(book.getCoverUrl()!),
                            width: 360,
                          ),
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              color: Theme.of(
                                context,
                              ).colorScheme.surfaceContainerHighest,
                              child: Icon(
                                Icons.book,
                                size: 40,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                            );
                          },
                        )
                      : Container(
                          color: Theme.of(
                            context,
                          ).colorScheme.surfaceContainerHighest,
                          child: Icon(
                            Icons.book,
                            size: 40,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                  Positioned(
                    right: 4,
                    top: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${book.getUnreadChapterNum()}章',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    book.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    book.author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBookListAdapter(Book book) {
    return ListTile(
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: book.getCoverUrl() != null && book.getCoverUrl()!.isNotEmpty
            ? Image.network(
                book.getCoverUrl()!,
                cacheWidth: 120,
                width: 60,
                height: 80,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    width: 60,
                    height: 80,
                    color: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest,
                    child: Icon(
                      Icons.book,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  );
                },
              )
            : Container(
                width: 60,
                height: 80,
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: Icon(
                  Icons.book,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
      ),
      title: Text(book.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 4),
          Text(book.author, maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          Text(
            book.durChapterTitle ?? '未开始阅读',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
      trailing: Text(
        '${book.getUnreadChapterNum()}章未读',
        style: TextStyle(
          fontSize: 12,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
      onTap: () {
        _openBook(book);
      },
      onLongPress: () {
        _showBookOptions(book);
      },
    );
  }

  void _openBook(Book book) {
    openReadBook(context, book: book);
  }

  void _showBookOptions(Book book) {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.delete),
              title: const Text('删除'),
              onTap: () {
                Navigator.pop(context);
                _deleteBook(book);
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('编辑'),
              onTap: () {
                Navigator.pop(context);
                // 打开书籍详情页
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        BookInfoActivity(bookUrl: book.bookUrl),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.refresh),
              title: const Text('更新'),
              onTap: () async {
                Navigator.pop(context);
                // 更新书籍信息
                await ref
                    .read(bookshelfManageProvider.notifier)
                    .updateBook(book);
                if (!context.mounted) return;
                final messenger = ScaffoldMessenger.of(context);
                messenger.showSnackBar(const SnackBar(content: Text('书籍已更新')));
                // 刷新书架
                ref.read(bookshelfProvider.notifier).loadBooks();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteBook(Book book) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('确认删除'),
        content: Text('确定要删除《${book.name}》吗？（仅移除书架记录，不影响原文件）'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      // 仅删除数据库记录，不删除外部文件
      await ref.read(bookshelfProvider.notifier).deleteBook(book);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('已删除')));
      }
    }
  }

  void _importLocalBook() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ImportBookScreen()),
    );

    if (result == true && mounted) {
      // 刷新书架
      ref.read(bookshelfProvider.notifier).loadBooks();
    }
  }

  void _importBookSource() {
    // 显示导入选项对话框
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('导入书源'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.link),
              title: const Text('从 URL 导入'),
              onTap: () {
                Navigator.pop(context);
                _showUrlInputDialog();
              },
            ),
            ListTile(
              leading: const Icon(Icons.file_open),
              title: const Text('从文件导入'),
              onTap: () async {
                Navigator.pop(context);
                // 显示文件选择器
                final result = await showDialog<String>(
                  context: context,
                  builder: (context) => FilePickerDialog(
                    mode: HandleFileContract.file,
                    title: '选择书源文件',
                    callback: _BookSourceFilePickerCallback((path) {
                      Navigator.pop(context, path);
                    }),
                  ),
                );

                if (result != null && mounted) {
                  // 读取文件内容
                  try {
                    final file = File(result);
                    final content = await file.readAsString();
                    // 打开导入对话框
                    if (mounted) {
                      showDialog(
                        context: this.context,
                        builder: (context) =>
                            ImportBookSourceDialog(source: content),
                      );
                    }
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(
                        this.context,
                      ).showSnackBar(SnackBar(content: Text('读取文件失败: $e')));
                    }
                  }
                }
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
        ],
      ),
    );
  }

  /// 显示 URL 输入对话框
  Future<void> _showUrlInputDialog() async {
    final controller = TextEditingController();
    try {
      await showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('输入书源 URL'),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(
              hintText: 'https://example.com/source.json',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            ElevatedButton(
              onPressed: () {
                final url = controller.text.trim();
                if (url.isNotEmpty) {
                  Navigator.pop(context);
                  // 打开导入对话框
                  showDialog(
                    context: context,
                    builder: (context) => ImportBookSourceDialog(source: url),
                  );
                }
              },
              child: const Text('确定'),
            ),
          ],
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  void _showImportDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('添加书籍'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.folder),
              title: const Text('导入本地书籍'),
              onTap: () {
                Navigator.pop(context);
                _importLocalBook();
              },
            ),
            ListTile(
              leading: const Icon(Icons.search),
              title: const Text('搜索网络书籍'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const SearchScreen()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.qr_code),
              title: const Text('扫描二维码'),
              onTap: () {
                Navigator.pop(context);
                // 打开二维码扫描界面
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const QrCodeActivity(),
                  ),
                );
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
        ],
      ),
    );
  }
}

/// 文件选择器回调实现
class _BookSourceFilePickerCallback implements FilePickerCallback {
  final void Function(String?) _callback;

  _BookSourceFilePickerCallback(this._callback);

  @override
  void onResult(String? path) {
    _callback(path);
  }
}
