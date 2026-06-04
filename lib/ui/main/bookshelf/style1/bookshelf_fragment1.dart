/// 样式1书架 Fragment - 对应原 Android 项目的 style1/BookshelfFragment1.kt
///
/// **原项目架构**: class BookshelfFragment1 : BaseBookshelfFragment(R.layout.fragment_bookshelf1)
/// **Flutter 实现**: class BookshelfFragment1 with BaseBookshelfFragmentMixin
///
/// Style1 特点：
/// - 使用 TabLayout + ViewPager 实现分组标签页
/// - 每个 tab 是一个 BooksFragment
/// - 支持长按编辑分组
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'; // ConsumerState, ref
import 'dart:io'; // File
import 'package:file_selector/file_selector.dart'; // XFile, getSaveLocation
import 'package:legado_flutter/data/entities/book.dart'; // Book
import 'package:legado_flutter/data/app_database.dart'; // appDb
import 'package:legado_flutter/helpers/config/app_config.dart'; // AppConfig
import 'package:legado_flutter/ui/main/bookshelf/base_bookshelf_fragment.dart'; // BaseBookshelfFragmentMixin
import 'package:legado_flutter/ui/main/main_view_model.dart'; // MainViewModel
import 'package:legado_flutter/constants/event_bus.dart'; // EventBus, observeEvent
import 'package:legado_flutter/ui/main/bookshelf/bookshelf_view_model.dart'; // bookshelfProvider
import 'package:legado_flutter/ui/book/import/remote/remote_book_activity.dart'; // RemoteBookActivity
import 'package:legado_flutter/ui/book/search/book_search_activity.dart'; // SearchScreen
import 'package:legado_flutter/ui/book/import/local/import_local_activity.dart'; // ImportBookScreen
import 'package:legado_flutter/ui/book/manage/bookshelf_activity.dart'; // BookshelfActivity
import 'package:legado_flutter/ui/book/cache/cache_activity.dart'; // CacheActivity
import 'package:legado_flutter/ui/about/app_log_dialog.dart'; // AppLogDialog
import 'package:legado_flutter/ui/book/group/group_manage_dialog.dart'; // GroupManageDialog
import 'books/books_fragment.dart' as books_frag;

/// 样式1书架 Fragment（对应原项目 BookshelfFragment1.kt）
class BookshelfFragment1 extends ConsumerStatefulWidget {
  /// 初始书籍列表（仅用于初始加载，后续通过 Provider 自动刷新）
  final List<BookItem>? initialBooks;
  final books_frag.BookshelfStyle style;
  final BaseBookshelfFragmentCallback callback;

  const BookshelfFragment1({
    super.key,
    this.initialBooks,
    required this.style,
    required this.callback,
  });

  @override
  ConsumerState<BookshelfFragment1> createState() => _BookshelfFragment1State();
}

class _BookshelfFragment1State extends ConsumerState<BookshelfFragment1>
    with BaseBookshelfFragmentMixin<BookshelfFragment1> {
  /// BooksFragment 的 GlobalKey，用于调用 gotoTop 方法
  final GlobalKey<books_frag.BooksFragmentState> _booksFragmentKey =
      GlobalKey<books_frag.BooksFragmentState>();

  /// 事件取消订阅函数
  Function()? _eventUnsubscribe;

  @override
  void initState() {
    super.initState();
    // 初始化 groupId
    groupId = 0;
    // 初始使用 widget.initialBooks（如果有），后续由 Provider 驱动
    books = widget.initialBooks ?? [];

    // 初始化分组数据
    initBookGroupData();

    // 监听书架刷新事件
    _setupEventListeners();

    // 首次加载书架数据
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(bookshelfProvider.notifier).loadBooks();
    });
  }

  /// 设置事件监听器
  void _setupEventListeners() {
    _eventUnsubscribe = observeEvent(EventBus.upBookShelf, (data) {
      // 书架刷新事件，重新加载书籍列表
      ref.read(bookshelfProvider.notifier).loadBooks();
    });
  }

  @override
  void dispose() {
    // 取消事件订阅
    _eventUnsubscribe?.call();
    // 清理分组数据订阅（对应原项目 removeObservers）
    disposeBookGroupData();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 通过 ref.watch 监听书架数据变化，自动刷新 UI（修复删除/导入不刷新问题）
    final bookshelfState = ref.watch(bookshelfProvider);
    final books = bookshelfState.books.map((book) {
      return BookItem(
        bookUrl: book.bookUrl,
        name: book.name,
        author: book.author,
        coverUrl: book.coverUrl,
        durChapterIndex: book.durChapterIndex,
        totalChapterNum: book.totalChapterNum,
        isLocal: book.isLocal,
        durChapterTitle: book.durChapterTitle,
        latestChapterTitle: book.latestChapterTitle,
        durChapterTime: book.durChapterTime,
        latestChapterTime: book.latestChapterTime,
      );
    }).toList();
    // 更新 mixin 中的 books 字段，供菜单操作使用
    this.books = books;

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
                  // 原项目: activityViewModel.upToc(books)
                  final mainVm = ref.read(mainViewModelProvider.notifier);
                  // 提前捕获 ScaffoldMessenger，避免跨 await 使用 BuildContext
                  final messenger = ScaffoldMessenger.of(context);

                  // 从数据库获取完整的 Book 实体，使用 provider 中的书籍列表
                  final bookList = <Book>[];
                  for (final item in this.books) {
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
                  // 原项目: viewModel.exportBookshelf(books) { file -> exportResult.launch {...} }
                  final bookshelfVm = ref.read(bookshelfProvider.notifier);

                  // 从数据库获取完整的 Book 实体，使用 provider 中的书籍列表
                  final bookList = <Book>[];
                  for (final item in this.books) {
                    final book = await appDb.bookDao.getBook(item.bookUrl);
                    if (book != null) {
                      bookList.add(book);
                    }
                  }

                  // 调用 exportBookshelf 导出书籍为 JSON 文件
                  await bookshelfVm.exportBookshelf(bookList, (filePath) async {
                    // 启动文件选择器，让用户选择保存位置（对应原项目 Line 112-116）
                    // 使用 file_selector 包实现文件保存对话框

                    // 提前捕获 ScaffoldMessenger，避免跨 await 使用 BuildContext
                    final messenger = ScaffoldMessenger.of(context);

                    try {
                      // 获取保存位置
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

                      if (location == null) {
                        // 用户取消了选择
                        return;
                      }

                      // 复制文件到用户选择的位置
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
        books: books,
        style: AppConfig.instance.bookshelfLayout == 1
            ? books_frag.BookshelfStyle.list
            : books_frag.BookshelfStyle.grid,
        callback: widget.callback,
      ),
    );
  }

  @override
  void gotoTop() {
    // 对应原项目 Line 134-136: fragmentMap[groupId]?.gotoTop()
    // 通过 GlobalKey 调用 BooksFragmentState 的 gotoTop 方法
    _booksFragmentKey.currentState?.gotoTop();
  }

  @override
  void upGroup(List<dynamic> data) {
    // 对应原项目 Line 89-106: upGroup
    // 原项目逻辑：
    // 1. 如果数据为空，启用全部分组
    // 2. 如果数据变化，更新 bookGroups 列表
    // 3. 调用 adapter.notifyDataSetChanged()
    // 4. 选择最后一个 tab
    // 5. 为每个 tab 设置长按监听器

    // Flutter 实现：由于当前是单页面实现，没有 TabLayout
    // 这里只需要触发 UI 重建即可
    setState(() {
      // 触发重建，应用新的分组数据
    });
  }

  @override
  void upSort() {
    // 对应原项目 Line 108-110: adapter.notifyDataSetChanged()
    // 触发 UI 重建以应用新的排序
    setState(() {
      // 触发重建，应用新的排序
    });
  }
}
