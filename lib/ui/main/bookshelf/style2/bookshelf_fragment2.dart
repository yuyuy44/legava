/// 样式2书架 Fragment - 对应原 Android 项目的 style2/BookshelfFragment2.kt
///
/// **原项目架构**: class BookshelfFragment2 : BaseBookshelfFragment(R.layout.fragment_bookshelf2)
/// **Flutter 实现**: class BookshelfFragment2 with BaseBookshelfFragmentMixin
///
/// Style2 特点：
/// - 使用单个 RecyclerView 显示所有书籍和分组
/// - 根据 bookshelfLayout 选择网格或列表布局
/// - 根级别显示 BookGroup + Book 混合列表
/// - 点击分组进入子分组
/// - 长按分组弹出 GroupEditDialog
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:io';
import 'dart:async';
import 'package:file_selector/file_selector.dart';
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/data/entities/book_group.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/constants/book_type.dart';
import 'package:legado_flutter/constants/event_bus.dart';
import 'package:legado_flutter/ui/main/bookshelf/base_bookshelf_fragment.dart';
import 'package:legado_flutter/ui/main/main_view_model.dart';
import 'package:legado_flutter/ui/main/bookshelf/bookshelf_view_model.dart';
import 'package:legado_flutter/ui/book/import/remote/remote_book_activity.dart';
import 'package:legado_flutter/ui/book/import/local/import_local_activity.dart';
import 'package:legado_flutter/ui/book/manage/bookshelf_activity.dart';
import 'package:legado_flutter/ui/book/cache/cache_activity.dart';
import 'package:legado_flutter/ui/about/app_log_dialog.dart';
import 'package:legado_flutter/ui/book/group/group_manage_dialog.dart';
import 'package:legado_flutter/ui/book/group/group_edit_dialog.dart';
import 'package:legado_flutter/ui/book/read/open_read_book.dart';
import 'package:legado_flutter/ui/book/search/book_search_activity.dart';
import 'package:legado_flutter/utils/time_utils.dart' as legado_time;

/// 样式2书架 Fragment（对应原项目 BookshelfFragment2.kt）
class BookshelfFragment2 extends ConsumerStatefulWidget {
  final List<BookItem>? initialBooks;
  final BaseBookshelfFragmentCallback callback;

  const BookshelfFragment2({
    super.key,
    this.initialBooks,
    required this.callback,
  });

  @override
  ConsumerState<BookshelfFragment2> createState() => _BookshelfFragment2State();
}

class _BookshelfFragment2State extends ConsumerState<BookshelfFragment2>
    with BaseBookshelfFragmentMixin<BookshelfFragment2> {
  /// 分组列表（对应原项目 bookGroups）
  List<BookGroup> _bookGroups = [];

  /// 当前 groupId（对应原项目 groupId = BookGroup.IdRoot）
  int _currentGroupId = BookGroup.idRoot;

  /// 当前书籍列表
  List<BookItem> _currentBooks = [];

  /// 是否启用下拉刷新（对应原项目 enableRefresh）
  bool _enableRefresh = true;

  /// 最后更新时间定时器（对应原项目 upLastUpdateTimeJob）
  Timer? _lastUpdateTimeTimer;

  /// 最后更新时间刷新 tick（每 30 秒自增，仅触发时间文本局部重建，避免整页 setState）
  final ValueNotifier<int> _updateTimeTick = ValueNotifier<int>(0);

  /// EventBus 事件取消订阅回调列表
  final List<Function()> _eventUnsubscribes = [];

  /// 是否显示搜索框
  bool _isSearching = false;

  /// 搜索控制器
  final TextEditingController _searchController = TextEditingController();

  /// 列表滚动控制器（对应原项目 binding.rvBookshelf）
  final ScrollController _scrollController = ScrollController();

  /// 保存 BookshelfNotifier 引用，避免在 dispose 中使用 ref（Riverpod 规范）
  BookshelfViewModel? _bookshelfNotifier;

  @override
  void initState() {
    super.initState();
    // 保存 BookshelfNotifier 引用，避免在 dispose 中使用 ref（Riverpod 规范）
    _bookshelfNotifier = ref.read(bookshelfProvider.notifier);
    groupId = BookGroup.idRoot;
    books = widget.initialBooks ?? [];

    // 初始化分组数据（对应原项目 Line 124-131）
    initBookGroupData();

    // 首次加载书架数据
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(bookshelfProvider.notifier).loadBooks();
      // 启动数据库实时监听（对应原项目 BookDao.flowByGroup 的 Flowable 订阅）
      ref.read(bookshelfProvider.notifier).startListening();
    });

    // 启动最后更新时间定时刷新
    _startLastUpdateTimeJob();

    // 注册 EventBus 事件监听（对应原项目 BaseBookshelfFragment.observeLiveBus）
    _setupEventListeners();
  }

  /// 注册 EventBus 事件监听（对应原项目 observeLiveBus）
  /// - UP_BOOKSHELF → 单本书局部刷新（对应原项目 booksAdapter.notification(it)）
  /// - BOOKSHELF_REFRESH → 整体刷新（对应原项目 booksAdapter.notifyDataSetChanged()）
  /// - RECREATE → 布局变更后重建界面
  void _setupEventListeners() {
    _eventUnsubscribes.add(observeEvent(EventBus.upBookShelf, (data) {
      // 对应原项目 observeEvent<String>(EventBus.UP_BOOKSHELF) { booksAdapter.notification(it) }
      // data 为 bookUrl，局部刷新对应书籍
      _refreshBookByBookUrl(data);
    }));
    _eventUnsubscribes.add(observeEvent(EventBus.bookshelfRefresh, (data) {
      // 对应原项目 observeEvent(EventBus.BOOKSHELF_REFRESH) { booksAdapter.notifyDataSetChanged() }
      ref.read(bookshelfProvider.notifier).loadBooks();
    }));
    _eventUnsubscribes.add(observeEvent(EventBus.recreate, (_) {
      if (!mounted) return;
      // 布局变更后重建界面（对应原项目 recreate()）
      setState(() {});
    }));
  }

  /// 局部刷新单本书（对应原项目 BaseBooksAdapter.notification(bookUrl)）
  ///
  /// 根据 bookUrl 从数据库重新加载该书数据，仅更新 _currentBooks 中对应项
  /// 若 bookUrl 为空则回退到全量刷新
  Future<void> _refreshBookByBookUrl(dynamic bookUrl) async {
    if (bookUrl == null || (bookUrl is String && bookUrl.isEmpty)) {
      // bookUrl 为空，回退到全量刷新
      ref.read(bookshelfProvider.notifier).loadBooks();
      return;
    }
    final url = bookUrl as String;
    // 从数据库重新获取该书数据
    final book = await appDb.bookDao.getBook(url);
    if (!mounted) return;
    if (book == null) {
      // 书籍已被删除，回退到全量刷新
      ref.read(bookshelfProvider.notifier).loadBooks();
      return;
    }
    // 在 _currentBooks 中查找匹配 bookUrl 的项并更新
    final index = _currentBooks.indexWhere((item) => item.bookUrl == url);
    if (index >= 0) {
      final updatedItem = BookItem(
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
        lastCheckCount: book.lastCheckCount,
        group: book.group,
        fileMissing: ref.read(bookshelfProvider).missingFileUrls.contains(book.bookUrl),
      );
      setState(() {
        _currentBooks[index] = updatedItem;
        books = _currentBooks;
      });
    }
  }

  @override
  void dispose() {
    _lastUpdateTimeTimer?.cancel();
    _updateTimeTick.dispose();
    _searchController.dispose();
    _scrollController.dispose();
    // 取消 EventBus 事件监听
    for (final unsubscribe in _eventUnsubscribes) {
      unsubscribe();
    }
    _eventUnsubscribes.clear();
    // 停止数据库实时监听
    _bookshelfNotifier?.stopListening();
    disposeBookGroupData();
    super.dispose();
  }

  /// 获取所有用户分组的 groupId 之和（对应原项目 BookGroupDao.idsSum）
  int _getSumGroupId() {
    int sum = 0;
    for (final group in _bookGroups) {
      if (group.groupId > 0) {
        sum |= group.groupId;
      }
    }
    return sum;
  }

  /// 启动最后更新时间定时刷新（对应原项目 startLastUpdateTimeJob）
  void _startLastUpdateTimeJob() {
    _lastUpdateTimeTimer?.cancel();
    if (!AppConfig.instance.showLastUpdateTime) {
      return;
    }
    _lastUpdateTimeTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) {
        if (mounted) {
          // 仅自增 tick 触发时间文本的 ValueListenableBuilder 局部重建，
          // 避免整页 setState 导致整个书架重建。
          _updateTimeTick.value = _updateTimeTick.value + 1;
        }
      },
    );
  }

  /// 获取混合列表项（对应原项目 getItems）
  /// 根级别返回 bookGroups + books，子分组只返回 books
  /// 对应原项目 onQueryTextChange 返回 false（不做本地过滤），搜索提交跳转 SearchActivity
  List<dynamic> _getItems() {
    if (_currentGroupId == BookGroup.idRoot) {
      return [..._bookGroups, ..._currentBooks];
    }
    return _currentBooks;
  }

  /// 返回上级分组（对应原项目 back()）
  bool back() {
    if (_currentGroupId != BookGroup.idRoot) {
      setState(() {
        _currentGroupId = BookGroup.idRoot;
      });
      _loadBooksForGroup();
      return true;
    }
    return false;
  }

  /// 加载指定分组的书籍
  void _loadBooksForGroup() async {
    final bookshelfState = ref.read(bookshelfProvider);
    final allBooks = bookshelfState.books;

    if (_currentGroupId == BookGroup.idRoot) {
      _currentBooks = _mapBooks(allBooks, missingFileUrls: bookshelfState.missingFileUrls);
      _enableRefresh = true;
    } else {
      _currentBooks = _mapBooks(allBooks.where((book) {
        if (_currentGroupId == BookGroup.idLocal) {
          return book.isLocal;
        } else if (_currentGroupId == BookGroup.idAudio) {
          return book.isType(BookType.audio);
        } else if (_currentGroupId == BookGroup.idError) {
          return book.isType(BookType.updateError);
        } else if (_currentGroupId == BookGroup.idNetNone) {
          final sumGroupId = _getSumGroupId();
          return !book.isType(BookType.audio) && !book.isLocal && (sumGroupId & book.group) == 0;
        } else if (_currentGroupId == BookGroup.idLocalNone) {
          final sumGroupId = _getSumGroupId();
          return !book.isType(BookType.audio) && book.isLocal && (sumGroupId & book.group) == 0;
        }
        return (book.group & _currentGroupId) > 0;
      }), missingFileUrls: bookshelfState.missingFileUrls);

      final group = _bookGroups.firstWhere(
        (g) => g.groupId == _currentGroupId,
        orElse: () => BookGroup(groupId: _currentGroupId),
      );
      _enableRefresh = group.enableRefresh;
    }

    books = _currentBooks;
    setState(() {});
  }

  /// 将 Book 列表映射为 BookItem 列表
  List<BookItem> _mapBooks(Iterable<Book> books, {Set<String>? missingFileUrls}) {
    return books.map((book) => BookItem(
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
      lastCheckCount: book.lastCheckCount,
      group: book.group,
      fileMissing: missingFileUrls?.contains(book.bookUrl) ?? false,
    )).toList();
  }

  /// 点击分组项（对应原项目 onItemClick -> BookGroup -> groupId = item.groupId）
  void _onGroupClick(BookGroup group) {
    setState(() {
      _currentGroupId = group.groupId;
    });
    // 通知 ViewModel 更新 groupId，使排序方式跟随分组独立配置
    ref.read(bookshelfProvider.notifier).setGroupId(group.groupId);
    _loadBooksForGroup();
  }

  /// 长按分组项（对应原项目 onItemLongClick -> BookGroup -> GroupEditDialog）
  void _onGroupLongClick(BookGroup group) {
    showDialog(
      context: context,
      builder: (dialogContext) => GroupEditDialog(
        group: group,
        onSave: (groupName, bookSort, enableRefresh, cover) async {
          final updatedGroup = group.copyWith(
            groupName: groupName,
            bookSort: bookSort,
            enableRefresh: enableRefresh,
            cover: cover,
          );
          await appDb.bookGroupDao.updateBookGroup(bookGroup: updatedGroup);
          if (dialogContext.mounted) {
            Navigator.of(dialogContext).pop();
          }
        },
        onDelete: () async {
          await appDb.bookGroupDao.deleteBookGroup(bookGroup: group);
          if (dialogContext.mounted) {
            Navigator.of(dialogContext).pop();
          }
        },
      ),
    );
  }

  /// 点击书籍项（对应原项目 onItemClick -> Book -> startActivityForBook）
  /// 原项目逻辑（FragmentExtensions.kt 第 92-102 行）：
  /// - 音频书籍 → AudioPlayActivity
  /// - 漫画书籍（isImage && showMangaUi）→ ReadMangaActivity
  /// - 其他 → ReadBookActivity
  void _onBookClick(BookItem book) async {
    final fullBook = await appDb.bookDao.getBook(book.bookUrl);
    if (fullBook == null) {
      ref.read(bookshelfProvider.notifier).loadBooks();
      return;
    }
    if (!mounted) return;
    await openReadBook(context, book: fullBook);
  }

  /// 长按书籍项（对应原项目 onItemLongClick -> Book -> BookInfoActivity）
  void _onBookLongClick(BookItem book) {
    widget.callback.longClickBook(book);
  }

  /// 下拉刷新回调（对应原项目 SwipeRefreshLayout.onRefresh -> activityViewModel.upToc）
  Future<void> _handleRefresh() async {
    final mainVm = ref.read(mainViewModelProvider.notifier);
    final bookList = <Book>[];
    for (final item in _currentBooks) {
      final book = await appDb.bookDao.getBook(item.bookUrl);
      if (book != null) {
        bookList.add(book);
      }
    }
    await mainVm.upToc(bookList);
  }

  /// 格式化时间戳为相对时间描述
  String _formatTime(int timestamp) {
    if (timestamp <= 0) return '';
    return legado_time.TimeUtils.formatRelativeTime(timestamp);
  }

  /// 获取当前标题（对应原项目 initBooksData 中的标题设置）
  String _getTitle() {
    if (_currentGroupId == BookGroup.idRoot) {
      return '书架';
    }
    final group = _bookGroups.firstWhere(
      (g) => g.groupId == _currentGroupId,
      orElse: () => BookGroup(groupId: _currentGroupId, groupName: ''),
    );
    return '书架(${group.groupName})';
  }

  @override
  Widget build(BuildContext context) {
    // 监听书架数据变化
    final bookshelfState = ref.watch(bookshelfProvider);

    // 更新当前书籍列表
    _updateBooksFromState(bookshelfState);

    final items = _getItems();
    final layout = AppConfig.instance.bookshelfLayout;
    final isList = layout == 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(_getTitle()),
        leading: _currentGroupId != BookGroup.idRoot
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: back,
              )
            : null,
        actions: [
          if (_isSearching)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: TextField(
                  controller: _searchController,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: '搜索书架',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        setState(() {
                          _isSearching = false;
                        });
                      },
                    ),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  // 对应原项目 onQueryTextSubmit: SearchActivity.start(requireContext(), query)
                  // onQueryTextChange 返回 false（不做本地过滤）
                  onSubmitted: (query) {
                    final key = query.trim();
                    if (key.isNotEmpty) {
                      _searchController.clear();
                      setState(() {
                        _isSearching = false;
                      });
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => SearchScreen(query: key),
                        ),
                      );
                    }
                  },
                ),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.search),
              onPressed: () {
                setState(() {
                  _isSearching = true;
                });
              },
            ),
          PopupMenuButton<String>(
            onSelected: (value) async {
              switch (value) {
                case 'remote':
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const RemoteBookActivity(),
                    ),
                  );
                  break;
                case 'update_toc':
                  final mainVm = ref.read(mainViewModelProvider.notifier);
                  final messenger = ScaffoldMessenger.of(context);
                  final bookList = <Book>[];
                  for (final item in _currentBooks) {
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
                  configBookshelf();
                  break;
                case 'group_manage':
                  GroupManageDialog.show(context);
                  break;
                case 'add_local':
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ImportBookScreen()),
                  );
                  break;
                case 'add_url':
                  showAddBookByUrlAlert();
                  break;
                case 'manage':
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const BookshelfActivity(),
                    ),
                  );
                  break;
                case 'download':
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => CacheActivity(groupId: groupId),
                    ),
                  );
                  break;
                case 'export':
                  final bookshelfVm = ref.read(bookshelfProvider.notifier);
                  final bookList = <Book>[];
                  for (final item in _currentBooks) {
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
                  importBookshelfAlert(groupId);
                  break;
                case 'log':
                  showDialog(
                    context: context,
                    builder: (_) => const AppLogDialog(),
                  );
                  break;
              }
            },
            itemBuilder: (context) => [
              // 对应原项目 main_bookshelf.xml 菜单顺序
              // 原项目图标颜色统一为 #595757 灰色
              PopupMenuItem(
                value: 'update_toc',
                child: Row(
                  children: [Icon(Icons.refresh, color: const Color(0xFF595757)), const SizedBox(width: 8), const Text('更新目录')],
                ),
              ),
              PopupMenuItem(
                value: 'add_local',
                child: Row(
                  children: [Icon(Icons.add, color: const Color(0xFF595757)), const SizedBox(width: 8), const Text('本地导入')],
                ),
              ),
              PopupMenuItem(
                value: 'remote',
                child: Row(
                  children: [Icon(Icons.cloud_download, color: const Color(0xFF595757)), const SizedBox(width: 8), const Text('远程书籍')],
                ),
              ),
              PopupMenuItem(
                value: 'add_url',
                child: Row(
                  children: [Icon(Icons.link, color: const Color(0xFF595757)), const SizedBox(width: 8), const Text('网址导入')],
                ),
              ),
              PopupMenuItem(
                value: 'manage',
                child: Row(
                  children: [Icon(Icons.manage_search, color: const Color(0xFF595757)), const SizedBox(width: 8), const Text('书架管理')],
                ),
              ),
              PopupMenuItem(
                value: 'download',
                child: Row(
                  children: [Icon(Icons.download, color: const Color(0xFF595757)), const SizedBox(width: 8), const Text('缓存导出')],
                ),
              ),
              PopupMenuItem(
                value: 'group_manage',
                child: Row(
                  children: [Icon(Icons.groups, color: const Color(0xFF595757)), const SizedBox(width: 8), const Text('分组管理')],
                ),
              ),
              PopupMenuItem(
                value: 'layout',
                child: Row(
                  children: [Icon(Icons.view_quilt, color: const Color(0xFF595757)), const SizedBox(width: 8), const Text('书架布局')],
                ),
              ),
              PopupMenuItem(
                value: 'export',
                child: Row(
                  children: [Icon(Icons.upload, color: const Color(0xFF595757)), const SizedBox(width: 8), const Text('导出书架')],
                ),
              ),
              PopupMenuItem(
                value: 'import',
                child: Row(
                  children: [Icon(Icons.download_for_offline, color: const Color(0xFF595757)), const SizedBox(width: 8), const Text('导入书架')],
                ),
              ),
              PopupMenuItem(
                value: 'log',
                child: Row(
                  children: [Icon(Icons.info, color: const Color(0xFF595757)), const SizedBox(width: 8), const Text('日志')],
                ),
              ),
            ],
          ),
        ],
      ),
      body: items.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.book, size: 64, color: Colors.grey),
                  const SizedBox(height: 16),
                  const Text('书架为空', style: TextStyle(fontSize: 18, color: Colors.grey)),
                ],
              ),
            )
          : RefreshIndicator(
              onRefresh: _enableRefresh ? _handleRefresh : () async {},
              notificationPredicate: _enableRefresh
                  ? defaultScrollNotificationPredicate
                  : (_) => false,
              child: isList
                  ? _buildListView(items, bookshelfState.bookSort)
                  : _buildGridView(items, layout, bookshelfState.bookSort),
            ),
    );
  }

  /// 更新当前书籍列表从 Provider 状态
  void _updateBooksFromState(BookshelfState bookshelfState) {
    final allBooks = bookshelfState.books;

    if (_currentGroupId == BookGroup.idRoot) {
      _currentBooks = _mapBooks(allBooks, missingFileUrls: bookshelfState.missingFileUrls);
    } else {
      _currentBooks = _mapBooks(allBooks.where((book) {
        if (_currentGroupId == BookGroup.idLocal) {
          return book.isLocal;
        }
        return book.group & _currentGroupId > 0;
      }), missingFileUrls: bookshelfState.missingFileUrls);
    }
    books = _currentBooks;
  }

  /// 构建列表视图
  Widget _buildListView(List<dynamic> items, int bookSort) {
    // 手动排序模式下使用 ReorderableListView（对应原项目 ItemTouchHelper）
    final canReorder = bookSort == 3;

    if (canReorder) {
      return ReorderableListView.builder(
        buildDefaultDragHandles: false,
        scrollController: _scrollController,
        itemCount: items.length,
        onReorderItem: (oldIndex, newIndex) {
          _onReorder(items, oldIndex, newIndex);
        },
        itemBuilder: (context, index) {
          final item = items[index];
          if (item is BookGroup) {
            // 分组项不可拖拽
            return _buildGroupListItem(item, key: ValueKey('group_${item.groupId}'));
          } else if (item is BookItem) {
            // 书籍项可拖拽（对应原项目 ItemTouchCallback.isCanDrag）
            return ReorderableDragStartListener(
              key: ValueKey('book_${item.bookUrl}'),
              index: index,
              child: _buildBookListItem(item),
            );
          }
          return SizedBox.shrink(key: ValueKey('empty_$index'));
        },
      );
    }

    return ListView.builder(
      controller: _scrollController,
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        if (item is BookGroup) {
          return _buildGroupListItem(item);
        } else if (item is BookItem) {
          return _buildBookListItem(item);
        }
        return const SizedBox.shrink();
      },
    );
  }

  /// 构建网格视图
  Widget _buildGridView(List<dynamic> items, int layout, int bookSort) {
    final crossAxisCount = layout + 2;
    // 手动排序模式下启用拖拽（对应原项目 ItemTouchHelper）
    final canReorder = bookSort == 3;

    if (canReorder) {
      return _buildReorderableGridView(items, crossAxisCount);
    }

    return GridView.builder(
      controller: _scrollController,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        childAspectRatio: 0.65,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        if (item is BookGroup) {
          return _buildGroupGridItem(item);
        } else if (item is BookItem) {
          return _buildBookGridItem(item);
        }
        return const SizedBox.shrink();
      },
    );
  }

  /// 构建可拖拽排序的网格视图（对应原项目 ItemTouchHelper + GridLayoutManager）
  Widget _buildReorderableGridView(List<dynamic> items, int crossAxisCount) {
    return GridView.builder(
      controller: _scrollController,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        childAspectRatio: 0.65,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        if (item is BookGroup) {
          return _buildGroupGridItem(item);
        } else if (item is BookItem) {
          // 手动排序模式下长按拖拽（对应原项目 isLongPressDragEnabled）
          return LongPressDraggable<int>(
            data: index,
            feedback: Material(
              elevation: 6,
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: MediaQuery.of(context).size.width / crossAxisCount - 8,
                child: _buildBookGridItem(item),
              ),
            ),
            childWhenDragging: Opacity(
              opacity: 0.3,
              child: _buildBookGridItem(item),
            ),
            child: DragTarget<int>(
              onWillAcceptWithDetails: (details) {
                return details.data != index;
              },
              onAcceptWithDetails: (details) {
                _onReorder(items, details.data, index);
              },
              builder: (context, candidateData, rejectedData) {
                return _buildBookGridItem(item);
              },
            ),
          );
        }
        return const SizedBox.shrink();
      },
    );
  }

  /// 拖拽排序回调（对应原项目 ItemTouchCallback.onMove + onClearView）
  void _onReorder(List<dynamic> items, int oldIndex, int newIndex) {
    // onReorderItem 已经处理了索引调整，直接使用

    // 只允许书籍项之间拖拽（对应原项目 ItemTouchHelper 仅对 Book 类型启用拖拽）
    final item = items[oldIndex];
    if (item is! BookItem) return;

    setState(() {
      final movedItem = items.removeAt(oldIndex);
      items.insert(newIndex, movedItem);
    });

    // 提取书籍项并更新 order（对应原项目 onClearView 中更新数据库）
    final bookItems = items.whereType<BookItem>().toList();
    _updateBookOrder(bookItems);
  }

  /// 更新书籍排序顺序到数据库（对应原项目 onClearView 中更新 order 字段）
  Future<void> _updateBookOrder(List<BookItem> bookItems) async {
    final bookshelfVm = ref.read(bookshelfProvider.notifier);
    final reorderedBooks = <Book>[];

    for (var i = 0; i < bookItems.length; i++) {
      final book = await appDb.bookDao.getBook(bookItems[i].bookUrl);
      if (book != null) {
        book.order = i;
        reorderedBooks.add(book);
      }
    }

    await bookshelfVm.updateBookOrder(reorderedBooks);
  }

  /// 构建分组列表项（对应原项目 BookGroup ViewHolder）
  Widget _buildGroupListItem(BookGroup group, {Key? key}) {
    return GestureDetector(
      key: key,
      onTap: () => _onGroupClick(group),
      onLongPress: () => _onGroupLongClick(group),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            SizedBox(
              width: 50,
              height: 70,
              child: group.cover != null && group.cover!.isNotEmpty
                  ? Image.file(
                      File(group.cover!),
                      cacheWidth: 100,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        color: Colors.grey[200],
                        child: const Icon(Icons.folder, size: 36, color: Colors.grey),
                      ),
                    )
                  : Container(
                      color: Colors.grey[200],
                      child: const Icon(Icons.folder, size: 36, color: Colors.grey),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                group.getDisplayName(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  /// 构建分组网格项
  Widget _buildGroupGridItem(BookGroup group) {
    return GestureDetector(
      onTap: () => _onGroupClick(group),
      onLongPress: () => _onGroupLongClick(group),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: group.cover != null && group.cover!.isNotEmpty
                ? Image(
                    image: ResizeImage(
                      FileImage(File(group.cover!)),
                      width: 360,
                    ),
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      color: Colors.grey[200],
                      child: const Center(
                        child: Icon(Icons.folder, size: 48, color: Colors.grey),
                      ),
                    ),
                  )
                : Container(
                    color: Colors.grey[200],
                    child: const Center(
                      child: Icon(Icons.folder, size: 48, color: Colors.grey),
                    ),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Text(
              group.getDisplayName(),
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, height: 1.2),
            ),
          ),
        ],
      ),
    );
  }

  /// 构建书籍列表项（对应原项目 Book ViewHolder）
  Widget _buildBookListItem(BookItem book) {
    final showUnread = AppConfig.instance.showUnread;
    final showLastUpdateTime = AppConfig.instance.showLastUpdateTime;
    final showWaitUpCount = AppConfig.instance.showWaitUpCount;
    final readProgress = book.durChapterTitle ?? '';
    final latestChapter = book.latestChapterTitle;

    return GestureDetector(
      onTap: () => _onBookClick(book),
      onLongPress: () => _onBookLongClick(book),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 50,
              height: 70,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: book.coverUrl != null && book.coverUrl!.isNotEmpty
                        ? Image.network(
                            book.coverUrl!,
                            cacheWidth: 100,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return Container(
                                color: Colors.grey[200],
                                child: const Icon(Icons.book, size: 36, color: Colors.grey),
                              );
                            },
                          )
                        : Container(
                            color: Colors.grey[200],
                            child: const Icon(Icons.book, size: 36, color: Colors.grey),
                          ),
                  ),
                  if (book.hasUpdate)
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: Theme.of(context).colorScheme.primary,
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                  // 文件缺失标识（本地书籍文件被删除或移动时显示）
                  if (book.fileMissing)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 1),
                        color: Colors.red.withValues(alpha: 0.85),
                        child: const Text(
                          '文件缺失',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 8,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  if (showUnread && book.unreadChapterNum > 0)
                    Positioned(
                      top: 2,
                      right: 2,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.error,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        constraints: const BoxConstraints(minWidth: 14),
                        child: Text(
                          '${book.unreadChapterNum}',
                          style: const TextStyle(
                            color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    book.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: book.hasUpdate ? Theme.of(context).colorScheme.primary : null,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    book.author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, color: Colors.grey),
                  ),
                  const SizedBox(height: 2),
                  if (readProgress.isNotEmpty)
                    Text(
                      readProgress,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: Colors.blue),
                    ),
                  if (latestChapter != null && latestChapter.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      latestChapter,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: book.hasUpdate
                            ? Theme.of(context).colorScheme.primary
                            : Colors.grey,
                      ),
                    ),
                  ],
                  if (showLastUpdateTime && book.latestChapterTime > 0) ...[
                    const SizedBox(height: 2),
                    ValueListenableBuilder<int>(
                      valueListenable: _updateTimeTick,
                      builder: (context, _, _) {
                        return Text(
                          _formatTime(book.latestChapterTime),
                          maxLines: 1,
                          style: const TextStyle(fontSize: 11, color: Colors.grey),
                        );
                      },
                    ),
                  ],
                  if (showWaitUpCount && book.lastCheckCount > 0) ...[
                    const SizedBox(height: 2),
                    Text(
                      '${book.lastCheckCount}章待更新',
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建书籍网格项（对应原项目 Book ViewHolder Grid）
  Widget _buildBookGridItem(BookItem book) {
    final showUnread = AppConfig.instance.showUnread;

    return GestureDetector(
      onTap: () => _onBookClick(book),
      onLongPress: () => _onBookLongClick(book),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: book.coverUrl != null && book.coverUrl!.isNotEmpty
                      ? Image(
                          image: ResizeImage(
                            NetworkImage(book.coverUrl!),
                            width: 360,
                          ),
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              color: Colors.grey[200],
                              child: const Center(
                                child: Icon(Icons.book, size: 48, color: Colors.grey),
                              ),
                            );
                          },
                        )
                      : Container(
                          color: Colors.grey[200],
                          child: const Center(
                            child: Icon(Icons.book, size: 48, color: Colors.grey),
                          ),
                        ),
                ),
                if (book.hasUpdate)
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Theme.of(context).colorScheme.primary,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                if (showUnread && book.unreadChapterNum > 0)
                  Positioned(
                    top: 4,
                    right: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.error,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      constraints: const BoxConstraints(minWidth: 16),
                      child: Text(
                        '${book.unreadChapterNum}',
                        style: const TextStyle(
                          color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                // 文件缺失标识（本地书籍文件被删除或移动时显示）
                if (book.fileMissing)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.85),
                        borderRadius: const BorderRadius.only(
                          bottomLeft: Radius.circular(4),
                          bottomRight: Radius.circular(4),
                        ),
                      ),
                      child: const Text(
                        '文件缺失',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Text(
              book.name,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                height: 1.2,
                fontWeight: book.hasUpdate ? FontWeight.bold : FontWeight.normal,
                color: book.hasUpdate ? Theme.of(context).colorScheme.primary : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void gotoTop() {
    // 对应原项目 Line 202-208: 区分 EInk 模式
    // EInk 模式使用 scrollToPosition（jumpTo），非 EInk 使用 smoothScrollToPosition（animateTo）
    if (!_scrollController.hasClients) return;
    if (AppConfig.instance.isEInkMode) {
      _scrollController.jumpTo(0);
    } else {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  void upGroup(List<dynamic> data) {
    // 对应原项目 Line 114-121: upGroup
    final groups = data.cast<BookGroup>();
    if (groups != _bookGroups) {
      setState(() {
        _bookGroups = List.from(groups);
      });
    }
  }

  @override
  void upSort() {
    // 对应原项目 Line 123-125: initBooksData()
    _loadBooksForGroup();
  }
}
