import 'dart:io';

import 'package:file_selector/file_selector.dart' as fs;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/helpers/book/book_extensions.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/ui/book/group/group_manage_dialog.dart';
import 'package:legado_flutter/ui/book/info/book_info_activity.dart';
import 'package:legado_flutter/ui/book/read/open_read_book.dart';
import 'package:legado_flutter/ui/main/bookshelf/bookshelf_view_model.dart';
import 'bookshelf_manage_view_model.dart';

/// 书架管理界面 - 对应原 Android 项目的 BookshelfManageActivity.kt
///
/// 与原项目对齐：
/// - TitleBar 内嵌 SearchView（AppBar.bottom 实现搜索框）
/// - 分组按钮（showAsAction="always"，点击打开 GroupManageDialog）
/// - 溢出菜单：导出所有使用的书源、点击标题打开书籍信息（可勾选）
/// - 删除确认对话框（alert(R.string.draw, R.string.sure_del) 模式）
class BookshelfActivity extends ConsumerStatefulWidget {
  const BookshelfActivity({super.key});

  @override
  ConsumerState<BookshelfActivity> createState() => _BookshelfActivityState();
}

class _BookshelfActivityState extends ConsumerState<BookshelfActivity> {
  /// 视图切换：true=网格视图，false=列表视图（Flutter 特有优化，原项目无）
  bool _isGridView = true;

  /// 搜索控制器（对应原项目 SearchView，内嵌 TitleBar）
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    // 加载书籍列表
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(bookshelfProvider.notifier).loadBooks();
    });
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final bookState = ref.watch(bookshelfProvider);
    final searchKey = _searchController.text.trim();
    final allBooks = bookState.books;
    // 对应原项目 upBookData()：根据搜索关键词过滤
    final filteredBooks = searchKey.isEmpty
        ? allBooks
        : allBooks.where((b) => b.contains(searchKey)).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('书架'),
        // 对应原项目 initSearchView()：SearchView 内嵌 TitleBar
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                hintText: '筛选',
                prefixIcon: Icon(Icons.search),
                isDense: true,
                border: UnderlineInputBorder(),
                enabledBorder: UnderlineInputBorder(),
                focusedBorder: UnderlineInputBorder(),
              ),
              textInputAction: TextInputAction.search,
            ),
          ),
        ),
        actions: [
          // 视图切换按钮（Flutter 特有优化，原项目无对应）
          IconButton(
            icon: Icon(_isGridView ? Icons.view_list : Icons.grid_view),
            onPressed: () {
              setState(() {
                _isGridView = !_isGridView;
              });
            },
            tooltip: _isGridView ? '列表视图' : '网格视图',
          ),
          // 对应原项目 menu_book_group：showAsAction="always"，点击打开分组管理
          IconButton(
            icon: const Icon(Icons.groups),
            tooltip: '分组',
            onPressed: () {
              GroupManageDialog.show(context);
            },
          ),
          // 溢出菜单（对应原项目 menu_export_all_use_book_source +
          // menu_open_book_info_by_click_title）
          PopupMenuButton<String>(
            onSelected: (value) {
              switch (value) {
                case 'export_source':
                  _exportAllUsedBookSource();
                  break;
                case 'open_book_info':
                  // 对应原项目 menu_open_book_info_by_click_title（checkable）
                  AppConfig.instance.openBookInfoByClickTitle =
                      !AppConfig.instance.openBookInfoByClickTitle;
                  setState(() {});
                  break;
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem<String>(
                value: 'export_source',
                child: Text('导出所有使用的书源'),
              ),
              PopupMenuItem<String>(
                value: 'open_book_info',
                child: Row(
                  children: [
                    Checkbox(
                      value: AppConfig.instance.openBookInfoByClickTitle,
                      onChanged: null, // 通过点击整行触发
                    ),
                    const Text('点击标题打开书籍信息'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: bookState.isLoading
          ? const Center(child: CircularProgressIndicator())
          : _buildBookList(filteredBooks),
    );
  }

  Widget _buildBookList(List<Book> books) {
    if (books.isEmpty) {
      // 对齐原项目：空列表不显示空状态 UI
      return const SizedBox.shrink();
    }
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
          // TODO: 需确认原项目颜色源（原项目 item_arrange_book.xml 无未读章节数字段，Flutter 特有实现）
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

  /// 打开书籍（对应原项目 openBook）
  ///
  /// 根据 AppConfig.openBookInfoByClickTitle 决定行为：
  /// - true：打开 BookInfoActivity（书籍详情）
  /// - false：直接打开阅读器
  void _openBook(Book book) {
    if (AppConfig.instance.openBookInfoByClickTitle) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) =>
              BookInfoActivity(name: book.name, author: book.author),
        ),
      );
    } else {
      openReadBook(context, book: book);
    }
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
                    builder: (context) => BookInfoActivity(
                      bookUrl: book.bookUrl,
                    ),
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

  /// 删除书籍（对应原项目 BookshelfManageActivity.deleteBook Line 383-405）
  ///
  /// 使用 alert(R.string.draw, R.string.sure_del) 模式：标题"提醒"，内容"是否确认删除？"
  Future<void> _deleteBook(Book book) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('提醒'),
        content: const Text('是否确认删除？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('否'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('是'),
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

  /// 导出所有使用的书源（对应原项目 menu_export_all_use_book_source）
  ///
  /// 调用 BookshelfManageViewModel.saveAllUseBookSourceToFile 生成临时文件，
  /// 然后通过 file_selector 让用户选择保存位置
  Future<void> _exportAllUsedBookSource() async {
    // 对应原项目 viewModel.saveAllUseBookSourceToFile
    final path = await ref
        .read(bookshelfManageProvider.notifier)
        .saveAllUseBookSourceToFile();
    if (!mounted) return;
    if (path == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('导出书源失败')));
      return;
    }
    // 对应原项目 exportDir.launch（HandleFileContract.EXPORT）
    final location = await fs.getSaveLocation(
      suggestedName: 'bookSource.json',
      acceptedTypeGroups: const [
        fs.XTypeGroup(label: 'json', extensions: ['json']),
      ],
    );
    if (location == null) return;
    final destFile = File(location.path);
    await File(path).copy(destFile.path);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('导出成功: ${destFile.path}')));
  }
}
