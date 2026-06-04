/// 样式2书架 Fragment - 对应原 Android 项目的 style2/BookshelfFragment2.kt
///
/// **原项目架构**: class BookshelfFragment2 : BaseBookshelfFragment(R.layout.fragment_bookshelf2)
/// **Flutter 实现**: class BookshelfFragment2 with BaseBookshelfFragmentMixin
///
/// Style2 特点：
/// - 使用单个 RecyclerView 显示所有书籍
/// - 根据 bookshelfLayout 选择网格或列表布局
/// - 通过 groupId 过滤书籍
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'; // ConsumerState, ref
import 'dart:io'; // File
import 'package:file_selector/file_selector.dart'; // XFile, getSaveLocation
import 'package:legado_flutter/data/entities/book.dart'; // Book
import 'package:legado_flutter/data/app_database.dart'; // appDb
import 'package:legado_flutter/helpers/config/app_config.dart'; // AppConfig
import 'package:legado_flutter/ui/main/bookshelf/base_bookshelf_fragment.dart'; // BaseBookshelfFragmentMixin, BookItem
import 'package:legado_flutter/ui/main/main_view_model.dart'; // MainViewModel
import 'package:legado_flutter/ui/main/bookshelf/bookshelf_view_model.dart'; // bookshelfProvider
import 'package:legado_flutter/ui/book/import/remote/remote_book_activity.dart'; // RemoteBookActivity
import 'package:legado_flutter/ui/book/search/book_search_activity.dart'; // SearchScreen
import 'package:legado_flutter/ui/book/import/local/import_local_activity.dart'; // ImportBookScreen
import 'package:legado_flutter/ui/book/manage/bookshelf_activity.dart'; // BookshelfActivity
import 'package:legado_flutter/ui/book/cache/cache_activity.dart'; // CacheActivity
import 'package:legado_flutter/ui/about/app_log_dialog.dart'; // AppLogDialog
import 'package:legado_flutter/ui/book/group/group_manage_dialog.dart'; // GroupManageDialog
import '../style1/books/books_fragment.dart' as books_frag;

/// 样式2书架 Fragment（对应原项目 BookshelfFragment2.kt）
class BookshelfFragment2 extends ConsumerStatefulWidget {
  final List<BookItem> books;
  final books_frag.BookshelfStyle style;
  final BaseBookshelfFragmentCallback callback;

  const BookshelfFragment2({
    super.key,
    required this.books,
    required this.style,
    required this.callback,
  });

  @override
  ConsumerState<BookshelfFragment2> createState() => _BookshelfFragment2State();
}

class _BookshelfFragment2State extends ConsumerState<BookshelfFragment2>
    with BaseBookshelfFragmentMixin<BookshelfFragment2> {
  /// BooksFragment 的 GlobalKey，用于调用 gotoTop 方法
  final GlobalKey<books_frag.BooksFragmentState> _booksFragmentKey =
      GlobalKey<books_frag.BooksFragmentState>();

  @override
  void initState() {
    super.initState();
    // 初始化 groupId 和 books
    groupId = 0; // 对应原项目 Line 70: BookGroup.IdRoot
    books = widget.books;

    // 初始化分组数据（对应原项目 Line 124-131）
    initBookGroupData();
  }

  @override
  void dispose() {
    // 清理分组数据订阅（对应原项目 removeObservers）
    disposeBookGroupData();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('书架'),
        actions: [
          // 搜索按钮
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: widget.callback.search,
          ),
          // 更多菜单（对应原项目 Line 89-122: onCompatCreateOptionsMenu + onCompatOptionsItemSelected）
          PopupMenuButton<String>(
            onSelected: (value) async {
              switch (value) {
                case 'remote':
                  // 远程书籍（对应原项目 Line 96）
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const RemoteBookActivity(),
                    ),
                  );
                  break;
                case 'search':
                  // 搜索（对应原项目 Line 97）
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SearchScreen()),
                  );
                  break;
                case 'update_toc':
                  // 更新目录（对应原项目 Line 98）
                  final mainVm = ref.read(mainViewModelProvider.notifier);
                  final messenger = ScaffoldMessenger.of(context);

                  final bookList = <Book>[];
                  for (final item in widget.books) {
                    final book = await appDb.bookDao.getBook(item.bookUrl);
                    if (book != null) {
                      bookList.add(book);
                    }
                  }
                  await mainVm.upToc(bookList);
                  if (!mounted) return;
                  messenger.showSnackBar(
                    const SnackBar(content: Text('开始更新目录')),
                  );
                  break;
                case 'layout':
                  // 配置书架（对应原项目 Line 99）
                  configBookshelf();
                  break;
                case 'group_manage':
                  // 分组管理（对应原项目 Line 100）
                  showDialog(
                    context: context,
                    builder: (_) => const GroupManageDialog(),
                  );
                  break;
                case 'add_local':
                  // 添加本地书籍（对应原项目 Line 101）
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ImportBookScreen()),
                  );
                  break;
                case 'add_url':
                  // 添加URL书籍（对应原项目 Line 102）
                  showAddBookByUrlAlert();
                  break;
                case 'manage':
                  // 书架管理（对应原项目 Line 103-105）
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const BookshelfActivity(),
                    ),
                  );
                  break;
                case 'download':
                  // 下载管理（对应原项目 Line 107-109）
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => CacheActivity(groupId: groupId),
                    ),
                  );
                  break;
                case 'export':
                  // 导出书架（对应原项目 Line 111-117）
                  final bookshelfVm = ref.read(bookshelfProvider.notifier);

                  final bookList = <Book>[];
                  for (final item in widget.books) {
                    final book = await appDb.bookDao.getBook(item.bookUrl);
                    if (book != null) {
                      bookList.add(book);
                    }
                  }

                  await bookshelfVm.exportBookshelf(bookList, (filePath) async {
                    final messenger = ScaffoldMessenger.of(context);

                    try {
                      final suggestedName = 'bookshelf.json';
                      final location = await getSaveLocation(
                        suggestedName: suggestedName,
                        acceptedTypeGroups: [
                          const XTypeGroup(
                            label: 'JSON files',
                            extensions: <String>['json'],
                          ),
                        ],
                      );

                      if (location == null) return;

                      final sourceFile = File(filePath);
                      final destFile = File(location.path);
                      await sourceFile.copy(destFile.path);

                      if (!mounted) return;
                      messenger.showSnackBar(
                        SnackBar(content: Text('导出成功: ${destFile.path}')),
                      );
                    } catch (e) {
                      if (!mounted) return;
                      messenger.showSnackBar(
                        SnackBar(content: Text('导出失败: $e')),
                      );
                    }
                  });
                  break;
                case 'import':
                  // 导入书架（对应原项目 Line 119）
                  importBookshelfAlert(groupId);
                  break;
                case 'log':
                  // 日志查看（对应原项目 Line 120）
                  showDialog(
                    context: context,
                    builder: (_) => const AppLogDialog(),
                  );
                  break;
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'remote',
                child: Row(
                  children: [
                    Icon(Icons.cloud_download),
                    SizedBox(width: 8),
                    Text('远程书籍'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'search',
                child: Row(
                  children: [
                    Icon(Icons.search),
                    SizedBox(width: 8),
                    Text('搜索'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'update_toc',
                child: Row(
                  children: [
                    Icon(Icons.refresh),
                    SizedBox(width: 8),
                    Text('更新目录'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'layout',
                child: Row(
                  children: [
                    Icon(Icons.view_quilt),
                    SizedBox(width: 8),
                    Text('书架布局'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'group_manage',
                child: Row(
                  children: [
                    Icon(Icons.groups),
                    SizedBox(width: 8),
                    Text('分组管理'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'add_local',
                child: Row(
                  children: [
                    Icon(Icons.add),
                    SizedBox(width: 8),
                    Text('添加本地书籍'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'add_url',
                child: Row(
                  children: [
                    Icon(Icons.link),
                    SizedBox(width: 8),
                    Text('添加URL书籍'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'manage',
                child: Row(
                  children: [
                    Icon(Icons.manage_search),
                    SizedBox(width: 8),
                    Text('书架管理'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'download',
                child: Row(
                  children: [
                    Icon(Icons.download),
                    SizedBox(width: 8),
                    Text('下载管理'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'export',
                child: Row(
                  children: [
                    Icon(Icons.upload),
                    SizedBox(width: 8),
                    Text('导出书架'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'import',
                child: Row(
                  children: [
                    Icon(Icons.download_for_offline),
                    SizedBox(width: 8),
                    Text('导入书架'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'log',
                child: Row(
                  children: [
                    Icon(Icons.info),
                    SizedBox(width: 8),
                    Text('日志查看'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: books_frag.BooksFragment(
        key: _booksFragmentKey,
        books: widget.books,
        style: AppConfig.instance.bookshelfLayout == 1
            ? books_frag.BookshelfStyle.list
            : books_frag.BookshelfStyle.grid,
        callback: widget.callback,
      ),
    );
  }

  @override
  void gotoTop() {
    // 对应原项目 Line 202-208: binding.rvBookshelf.smoothScrollToPosition(0)
    // 通过 GlobalKey 调用 BooksFragmentState 的 gotoTop 方法
    _booksFragmentKey.currentState?.gotoTop();
  }

  @override
  void upGroup(List<dynamic> data) {
    // 对应原项目 Line 114-121: upGroup
    // 原项目逻辑：
    // 1. 如果数据变化，更新 bookGroups 列表
    // 2. 调用 booksAdapter.updateItems()

    // Flutter 实现：触发 UI 重建以应用新的分组数据
    setState(() {
      // 触发重建，应用新的分组数据
    });
  }

  @override
  void upSort() {
    // 对应原项目 Line 123-125: initBooksData()
    // 触发 UI 重建以应用新的排序
    setState(() {
      // 触发重建，应用新的排序
    });
  }
}
