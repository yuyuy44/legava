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
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:legava/utils/color_utils.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localization/flutter_localization.dart';

import 'dart:io';
import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_group.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/constants/book_type.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/ui/main/bookshelf/base_bookshelf_fragment.dart';
import 'package:legava/ui/main/main_view_model.dart';
import 'package:legava/ui/main/bookshelf/bookshelf_view_model.dart';
import 'package:legava/ui/main/bookshelf/bookshelf_header.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/ui/book/import/remote/remote_book_activity.dart';
import 'package:legava/ui/book/import/local/import_local_activity.dart';
import 'package:legava/ui/book/manage/bookshelf_manage_activity.dart';
import 'package:legava/ui/book/cache/cache_activity.dart';
import 'package:legava/ui/about/app_log_dialog.dart';
import 'package:legava/ui/book/group/group_manage_dialog.dart';
import 'package:legava/ui/book/group/group_edit_dialog.dart';
import 'package:legava/ui/book/read/open_read_book.dart';
import 'package:legava/ui/book/search/book_search_activity.dart';
import 'package:legava/ui/book/import/wifi_upload_dialog.dart'; // showWifiUploadDialog
import 'package:legava/ui/widget/image/cover_image_view.dart';
import 'package:legava/utils/time_utils.dart' as legado_time;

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
  ConsumerState<BookshelfFragment2> createState() => BookshelfFragment2State();
}

/// BookshelfFragment2 的 State（公开，以便通过 GlobalKey 调用 back()）
/// 对应原项目 BookshelfFragment2.kt 的 back() 方法
class BookshelfFragment2State extends ConsumerState<BookshelfFragment2>
    with BaseBookshelfFragmentMixin<BookshelfFragment2> {
  // 弹窗菜单图标颜色（统一灰色，提取为 static const 避免重复分配）
  /// 弹出菜单图标颜色
  ///
  /// 不能写死 #595757：深色主题的弹出菜单背景也是深的，图标会看不见。
  /// 按菜单实际背景算对比色（同 toc_activity 的既有做法），
  /// 只影响本菜单，不动全局主题。
  Color get _menuIconColor =>
      ColorUtils.popupMenuForeground(Theme.of(context));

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

  /// 列表滚动控制器（对应原项目 binding.rvBookshelf）
  ///
  /// 顶部插入项时保持视觉位置（对应原项目 BookshelfFragment2.kt Line 95-111
  /// registerAdapterDataObserver 的 onItemRangeInserted/onItemRangeMoved）：
  /// 原项目通过 RecyclerView.AdapterDataObserver 监听 positionStart==0 的插入事件,
  /// 调用 scrollToPosition(firstVisible - itemCount) 维持视觉位置。
  /// Flutter 无 AdapterDataObserver 等价物, 通过 [_previousBooksLength] /
  /// [_previousBookUrls] / [_previousGroupId] 手动检测顶部插入,
  /// 在 [_handleTopInsertion] 中通过 [_scrollController.jumpTo] 调整 offset。
  final ScrollController _scrollController = ScrollController();

  /// 上一次构建时的书籍数量（用于检测顶部插入并保持视觉位置）
  int _previousBooksLength = 0;

  /// 上一次构建时的书籍 bookUrl 列表（用于检测顶部插入：新列表前 N 项是否为新书）
  List<String> _previousBookUrls = [];

  /// 上一次构建时的 groupId（用于检测分组切换并重置状态，避免误触发滚动调整）
  int _previousGroupId = BookGroup.idRoot;

  /// 保存 BookshelfNotifier 引用，避免在 dispose 中使用 ref（Riverpod 规范）
  BookshelfViewModel? _bookshelfNotifier;

  // ==================== 过滤缓存（Flutter 优化）====================
  // 避免每次 build() 重复执行 O(M) 过滤+映射
  // 原项目 RecyclerView 通过 DiffUtil 增量更新，Flutter 需自行缓存
  List<Book>? _cacheBooksRef;
  Set<String>? _cacheMissingFileUrlsRef;
  int _cacheGroupId = BookGroup.idRoot;
  List<BookItem>? _cacheCurrentBooks;

  @override
  void initState() {
    super.initState();
    // 保存 BookshelfNotifier 引用，避免在 dispose 中使用 ref（Riverpod 规范）
    _bookshelfNotifier = ref.read(bookshelfViewModelProvider.notifier);
    groupId = BookGroup.idRoot;
    books = widget.initialBooks ?? [];

    // 初始化分组数据（对应原项目 Line 124-131）
    initBookGroupData();

    // 首次加载书架数据
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(ref.read(bookshelfViewModelProvider.notifier).loadBooks());
      // 启动数据库实时监听（对应原项目 BookDao.flowByGroup 的 Flowable 订阅）
      ref.read(bookshelfViewModelProvider.notifier).startListening();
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
    _eventUnsubscribes.add(
      observeEvent(EventBus.upBookShelf, (data) {
        // 对应原项目 observeEvent<String>(EventBus.UP_BOOKSHELF) { booksAdapter.notification(it) }
        // data 为 bookUrl，局部刷新对应书籍
        unawaited(_refreshBookByBookUrl(data));
      }),
    );
    _eventUnsubscribes.add(
      observeEvent(EventBus.bookshelfRefresh, (data) {
        // 对应原项目 observeEvent(EventBus.BOOKSHELF_REFRESH) { booksAdapter.notifyDataSetChanged() }
        unawaited(ref.read(bookshelfViewModelProvider.notifier).loadBooks());
      }),
    );
    _eventUnsubscribes.add(
      observeEvent(EventBus.recreate, (_) {
        if (!mounted) return;
        // 布局变更后重建界面（对应原项目 recreate()）
        setState(() {});
      }),
    );
  }

  /// 局部刷新单本书（对应原项目 BaseBooksAdapter.notification(bookUrl)）
  ///
  /// 根据 bookUrl 从数据库重新加载该书数据，仅更新 _currentBooks 中对应项
  /// 若 bookUrl 为空则回退到全量刷新
  Future<void> _refreshBookByBookUrl(dynamic bookUrl) async {
    if (bookUrl == null || (bookUrl is String && bookUrl.isEmpty)) {
      // bookUrl 为空，回退到全量刷新
      unawaited(ref.read(bookshelfViewModelProvider.notifier).loadBooks());
      return;
    }
    final url = bookUrl as String;
    // 从数据库重新获取该书数据
    final book = await appDb.bookDao.getBook(url);
    if (!mounted) return;
    if (book == null) {
      // 书籍已被删除，回退到全量刷新
      unawaited(ref.read(bookshelfViewModelProvider.notifier).loadBooks());
      return;
    }
    // 在 _currentBooks 中查找匹配 bookUrl 的项并更新
    final index = _currentBooks.indexWhere((item) => item.bookUrl == url);
    if (index >= 0) {
      final updatedItem = BookItem(
        bookUrl: book.bookUrl,
        name: book.name,
        author: book.author,
        coverUrl: book.getDisplayCover(),
        durChapterIndex: book.durChapterIndex,
        totalChapterNum: book.totalChapterNum,
        isLocal: book.isLocal,
        durChapterTitle: book.durChapterTitle,
        latestChapterTitle: book.latestChapterTitle,
        durChapterTime: book.durChapterTime,
        latestChapterTime: book.latestChapterTime,
        lastCheckCount: book.lastCheckCount,
        group: book.group,
        fileMissing: ref
            .read(bookshelfViewModelProvider)
            .missingFileUrls
            .contains(book.bookUrl),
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
    _lastUpdateTimeTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) {
        // 仅自增 tick 触发时间文本的 ValueListenableBuilder 局部重建，
        // 避免整页 setState 导致整个书架重建。
        _updateTimeTick.value = _updateTimeTick.value + 1;
      }
    });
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
      unawaited(_loadBooksForGroup());
      return true;
    }
    return false;
  }

  /// 加载指定分组的书籍
  Future<void> _loadBooksForGroup() async {
    final bookshelfState = ref.read(bookshelfViewModelProvider);
    final allBooks = bookshelfState.books;

    if (_currentGroupId == BookGroup.idRoot) {
      _currentBooks = _mapBooks(
        allBooks,
        missingFileUrls: bookshelfState.missingFileUrls,
      );
      _enableRefresh = true;
    } else {
      _currentBooks = _mapBooks(
        allBooks.where((book) {
          if (_currentGroupId == BookGroup.idLocal) {
            return book.isLocal;
          } else if (_currentGroupId == BookGroup.idAudio) {
            return book.isType(BookType.audio);
          } else if (_currentGroupId == BookGroup.idError) {
            return book.isType(BookType.updateError);
          } else if (_currentGroupId == BookGroup.idNetNone) {
            final sumGroupId = _getSumGroupId();
            return !book.isType(BookType.audio) &&
                !book.isLocal &&
                (sumGroupId & book.group) == 0;
          } else if (_currentGroupId == BookGroup.idLocalNone) {
            final sumGroupId = _getSumGroupId();
            return !book.isType(BookType.audio) &&
                book.isLocal &&
                (sumGroupId & book.group) == 0;
          }
          return (book.group & _currentGroupId) > 0;
        }),
        missingFileUrls: bookshelfState.missingFileUrls,
      );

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
  List<BookItem> _mapBooks(
    Iterable<Book> books, {
    Set<String>? missingFileUrls,
  }) {
    return books
        .map(
          (book) => BookItem(
            bookUrl: book.bookUrl,
            name: book.name,
            author: book.author,
            coverUrl: book.getDisplayCover(),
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
          ),
        )
        .toList();
  }

  /// 点击分组项（对应原项目 onItemClick -> BookGroup -> groupId = item.groupId）
  void _onGroupClick(BookGroup group) {
    setState(() {
      _currentGroupId = group.groupId;
    });
    // 通知 ViewModel 更新 groupId，使排序方式跟随分组独立配置
    ref.read(bookshelfViewModelProvider.notifier).setGroupId(group.groupId);
    unawaited(_loadBooksForGroup());
  }

  /// 长按分组项（对应原项目 onItemLongClick -> BookGroup -> GroupEditDialog）
  void _onGroupLongClick(BookGroup group) {
    unawaited(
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
            // 对应原项目 GroupViewModel.delGroup:
            // 先删除分组，再清理书籍中该分组引用
            await appDb.bookGroupDao.deleteBookGroup(bookGroup: group);
            await appDb.bookDao.removeGroup(group.groupId);
            if (dialogContext.mounted) {
              Navigator.of(dialogContext).pop();
            }
          },
        ),
      ),
    );
  }

  /// 点击书籍项（对应原项目 onItemClick -> Book -> startActivityForBook）
  /// 原项目逻辑（FragmentExtensions.kt 第 92-102 行）：
  /// - 音频书籍 → AudioPlayActivity
  /// - 漫画书籍（isImage && showMangaUi）→ ReadMangaActivity
  /// - 其他 → ReadBookActivity
  Future<void> _onBookClick(BookItem book) async {
    final fullBook = await appDb.bookDao.getBook(book.bookUrl);
    if (fullBook == null) {
      unawaited(ref.read(bookshelfViewModelProvider.notifier).loadBooks());
      return;
    }
    if (!mounted) return;
    await openReadBook(context, book: fullBook);
  }

  /// 长按书籍项（对应原项目 onItemLongClick -> Book -> BookInfoActivity）
  void _onBookLongClick(BookItem book) {
    unawaited(widget.callback.longClickBook(book));
  }

  /// 下拉刷新回调（对应原项目 SwipeRefreshLayout.onRefresh -> activityViewModel.upToc）
  Future<void> _handleRefresh() async {
    final mainVm = ref.read(mainViewModelProvider.notifier);
    final bookList = await appDb.bookDao.getBooksByBookUrls(
      _currentBooks.map((e) => e.bookUrl).toList(),
    );
    await mainVm.upToc(bookList);
  }

  /// 格式化时间戳为相对时间描述
  String _formatTime(int timestamp) {
    if (timestamp <= 0) return '';
    return legado_time.TimeUtils.formatRelativeTime(timestamp);
  }

  /// 检测并调整顶部插入时的滚动位置（对应原项目 BookshelfFragment2.kt Line 95-111
  /// registerAdapterDataObserver 的 onItemRangeInserted / onItemRangeMoved）。
  ///
  /// 原项目通过 RecyclerView.AdapterDataObserver 监听 positionStart==0 的插入事件,
  /// 调用 scrollToPosition(firstVisible - itemCount) 维持视觉位置; 仅 LinearLayoutManager
  /// (列表布局) 触发此调整, GridLayoutManager (网格布局) 不触发。
  ///
  /// Flutter 无 AdapterDataObserver 等价物, 此处通过比较 [_previousBooksLength] /
  /// [_previousBookUrls] / [_previousGroupId] 与当前 [_currentBooks] / [_currentGroupId]
  /// 手动检测顶部插入, 并在下一帧通过 [_scrollController.jumpTo] 调整 offset。
  ///
  /// 检测条件:
  /// 1. 跳过初始化 ([_previousBooksLength] == 0)
  /// 2. 跳过分组切换 ([_previousGroupId] != [_currentGroupId]), 仅重置状态
  /// 3. 仅列表布局 (bookshelfLayout == 0) 触发, 与原项目 LinearLayoutManager 一致
  /// 4. 新列表前 insertedCount 项 bookUrl 不在旧列表中, 判定为顶部插入
  void _handleTopInsertion(List<BookItem> newBooks) {
    // 跳过初始化: _previousBooksLength == 0 时不调整, 仅记录状态
    if (_previousBooksLength == 0) {
      _previousBooksLength = newBooks.length;
      _previousBookUrls = newBooks
          .map((b) => b.bookUrl)
          .toList(growable: false);
      _previousGroupId = _currentGroupId;
      return;
    }

    // 分组切换: 重置状态, 避免跨分组误判为顶部插入
    if (_previousGroupId != _currentGroupId) {
      _previousBooksLength = newBooks.length;
      _previousBookUrls = newBooks
          .map((b) => b.bookUrl)
          .toList(growable: false);
      _previousGroupId = _currentGroupId;
      return;
    }

    // 仅列表布局且新增书籍时检测顶部插入
    // (对应原项目仅 LinearLayoutManager 启用此逻辑, GridLayoutManager 不触发)
    final isListLayout = AppConfig.instance.bookshelfLayout == 0;
    if (isListLayout && newBooks.length > _previousBooksLength) {
      final insertedCount = newBooks.length - _previousBooksLength;
      // 检测顶部插入: 新列表前 insertedCount 项 bookUrl 不在旧列表中
      final oldUrlsSet = Set<String>.from(_previousBookUrls);
      final newTopItems = newBooks.sublist(0, insertedCount);
      final isTopInsert = newTopItems.every(
        (b) => !oldUrlsSet.contains(b.bookUrl),
      );

      if (isTopInsert) {
        // 使用 addPostFrameCallback 确保 scrollController 已 attached 且布局已完成
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          if (!_scrollController.hasClients) return;
          final itemHeight = _estimateListItemHeight();
          // 对应原项目 scrollToPosition(firstVisible - itemCount):
          // 将 scroll offset 增加 insertedCount * itemHeight, 维持视觉位置
          _scrollController.jumpTo(
            _scrollController.offset + insertedCount * itemHeight,
          );
        });
      }
    }

    _previousBooksLength = newBooks.length;
    _previousBookUrls = newBooks.map((b) => b.bookUrl).toList(growable: false);
  }

  /// 估算列表项高度（参考 drag_select_touch_helper.dart 中的 _SliverListFinder 模式）
  ///
  /// 通过遍历 render object 树查找 RenderSliverList, 取第一个可见子项的实际高度;
  /// 失败时回退到默认列表项高度估算值 88.0 (列表项: 封面 70 + padding 12 + 间距 6)。
  double _estimateListItemHeight() {
    if (!_scrollController.hasClients) return 88.0;
    try {
      final scrollableRenderObject = context.findRenderObject();
      if (scrollableRenderObject != null) {
        final visitor = _SliverListFinder();
        scrollableRenderObject.visitChildren(visitor.visit);
        final sliverList = visitor.result;
        if (sliverList != null) {
          final firstChild = sliverList.firstChild;
          if (firstChild != null && firstChild.hasSize) {
            return firstChild.size.height;
          }
        }
      }
    } catch (_) {
      // 回退到默认高度
    }
    return 88.0;
  }

  /// 获取当前标题（对应原项目 initBooksData 中的标题设置）
  String _getTitle() {
    if (_currentGroupId == BookGroup.idRoot) {
      return AppI18n.t('bookshelf');
    }
    final group = _bookGroups.firstWhere(
      (g) => g.groupId == _currentGroupId,
      orElse: () => BookGroup(groupId: _currentGroupId),
    );
    return AppI18n.tFormat('bookshelf_with_group_arg', [group.groupName]);
  }

  @override
  Widget build(BuildContext context) {
    // 监听书架数据变化
    final bookshelfState = ref.watch(bookshelfViewModelProvider);

    // 更新当前书籍列表
    _updateBooksFromState(bookshelfState);

    // 检测顶部插入并调整滚动位置（对应原项目 registerAdapterDataObserver）
    _handleTopInsertion(_currentBooks);

    final items = _getItems();
    final layout = AppConfig.instance.bookshelfLayout;
    final isList = layout == 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(_getTitle()),
        leading: _currentGroupId != BookGroup.idRoot
            ? IconButton(icon: const Icon(Icons.arrow_back), onPressed: back)
            : null,
        actions: [
          // 搜索按钮（对应原项目 BaseBookshelfFragment: menu_search -> startActivity<SearchActivity>()）
          // 原项目 BookshelfFragment2 虽实现 SearchView.OnQueryTextListener 但从未注册,为死代码
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: 'search'.getString(context),
            onPressed: () {
              Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const SearchScreen()));
            },
          ),
          PopupMenuButton<String>(
            tooltip: 'more_options'.getString(context),
            iconColor: Theme.of(context).appBarTheme.foregroundColor,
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
                  final bookList = await appDb.bookDao.getBooksByBookUrls(
                    _currentBooks.map((e) => e.bookUrl).toList(),
                  );
                  await mainVm.upToc(bookList);
                  if (!mounted) return;
                  messenger.showSnackBar(
                    SnackBar(content: Text(AppI18n.t('toc_update_start'))),
                  );
                  break;
                case 'layout':
                  configBookshelf();
                  break;
                case 'group_manage':
                  unawaited(GroupManageDialog.show(context));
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
                      builder: (_) => const BookshelfManageActivity(),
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
                  final bookshelfVm = ref.read(
                    bookshelfViewModelProvider.notifier,
                  );
                  final bookList = await appDb.bookDao.getBooksByBookUrls(
                    _currentBooks.map((e) => e.bookUrl).toList(),
                  );
                  await bookshelfVm.exportBookshelf(bookList, (filePath) async {
                    final messenger = ScaffoldMessenger.of(context);
                    try {
                      const suggestedName = 'bookshelf.json';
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
                        SnackBar(
                          content: Text(
                            AppI18n.tFormat('export_success_path_arg', [
                              destFile.path,
                            ]),
                          ),
                        ),
                      );
                    } catch (e) {
                      if (!mounted) return;
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            AppI18n.tFormat('export_failed_arg', [e]),
                          ),
                        ),
                      );
                    }
                  });
                  break;
                case 'import':
                  importBookshelfAlert(groupId);
                  break;
                case 'wifi_upload':
                  // WiFi 传书：展示电脑端上传地址（Web 服务未开启时引导开启）
                  unawaited(showWifiUploadDialog(context));
                  break;
                case 'log':
                  unawaited(
                    showDialog(
                      context: context,
                      builder: (_) => const AppLogDialog(),
                    ),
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
                  children: [
                    Icon(Icons.refresh, color: _menuIconColor),
                    const SizedBox(width: 8),
                    Text('update_toc'.getString(context)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'add_local',
                child: Row(
                  children: [
                    Icon(Icons.add, color: _menuIconColor),
                    const SizedBox(width: 8),
                    Text('book_local'.getString(context)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'remote',
                child: Row(
                  children: [
                    Icon(Icons.add, color: _menuIconColor),
                    const SizedBox(width: 8),
                    Text('remote_book'.getString(context)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'add_url',
                child: Row(
                  children: [
                    Icon(Icons.add_link, color: _menuIconColor),
                    const SizedBox(width: 8),
                    Text('add_url'.getString(context)),
                  ],
                ),
              ),
              // WiFi 传书：用电脑浏览器上传书籍（对应 Web 服务 uploadBook 页）
              PopupMenuItem(
                value: 'wifi_upload',
                child: Row(
                  children: [
                    Icon(Icons.wifi, color: _menuIconColor),
                    const SizedBox(width: 8),
                    Text('wifi_upload'.getString(context)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'manage',
                child: Row(
                  children: [
                    Icon(Icons.sort, color: _menuIconColor),
                    const SizedBox(width: 8),
                    Text('bookshelf_management'.getString(context)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'download',
                child: Row(
                  children: [
                    Icon(Icons.download, color: _menuIconColor),
                    const SizedBox(width: 8),
                    Text('cache_export'.getString(context)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'group_manage',
                child: Row(
                  children: [
                    Icon(Icons.groups, color: _menuIconColor),
                    const SizedBox(width: 8),
                    Text('group_manage'.getString(context)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'layout',
                child: Row(
                  children: [
                    Icon(Icons.view_quilt, color: _menuIconColor),
                    const SizedBox(width: 8),
                    Text('bookshelf_layout'.getString(context)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'export',
                child: Row(
                  children: [
                    Icon(Icons.upload, color: _menuIconColor),
                    const SizedBox(width: 8),
                    Text('export_bookshelf'.getString(context)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'import',
                child: Row(
                  children: [
                    Icon(Icons.file_download, color: _menuIconColor),
                    const SizedBox(width: 8),
                    Text('import_bookshelf'.getString(context)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'log',
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: _menuIconColor),
                    const SizedBox(width: 8),
                    Text('log'.getString(context)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: items.isEmpty
          ? Builder(
              // 用主题 outline 色替代固定的 Colors.grey，保证深色模式下对比度
              builder: (context) {
                final outline = Theme.of(context).colorScheme.outline;
                // 统一空态（EmptyView 内部已居中并留白）
                return EmptyView(
                  icon: Icons.book,
                  iconColor: outline,
                  text: 'bookshelf_empty'.getString(context),
                  style: TextStyle(fontSize: 18, color: outline),
                );
              },
            )
          : RefreshIndicator(
              // 对应原项目 binding.refreshLayout.setColorSchemeColors(accentColor)
              color: Color(ThemeConfig.getAccentColor()),
              onRefresh: _enableRefresh ? _handleRefresh : () async {},
              notificationPredicate: _enableRefresh
                  ? defaultScrollNotificationPredicate
                  : (_) => false,
              child: Column(
                children: [
                  // 书架头部（统计/继续阅读，开关默认关闭，对应上游 2026/07/25）
                  const BookshelfHeader(),
                  Expanded(
                    child: _wrapGroupSwipe(
                      isList
                          ? _buildListView(items, bookshelfState.bookSort)
                          : _buildGridView(
                              items,
                              layout,
                              bookshelfState.bookSort,
                            ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  /// 子分组内左右滑动切换相邻分组（对应 D12「文件夹模式左右滑动切换分组」）
  ///
  /// 根级显示全部（分组 + 书），没有"相邻分组"的概念，故原样返回。
  /// 左滑看下一个分组、右滑看上一个，复用 [_onGroupClick] 走同一套加载逻辑。
  Widget _wrapGroupSwipe(Widget child) {
    if (_currentGroupId == BookGroup.idRoot) return child;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: (details) {
        // 速度太小视为误触（也可能是斜向滚动），不切换
        final velocity = details.primaryVelocity ?? 0.0;
        if (velocity.abs() < _swipeVelocityThreshold) return;
        final groups = _bookGroups;
        if (groups.isEmpty) return;
        final index = groups.indexWhere((g) => g.groupId == _currentGroupId);
        if (index < 0) return;
        // 左滑（速度为负，手指向左）→ 下一个分组
        final next = velocity < 0 ? index + 1 : index - 1;
        if (next < 0 || next >= groups.length) return;
        _onGroupClick(groups[next]);
      },
      child: child,
    );
  }

  /// 视为滑动切换的最小水平速度（dp/s）
  static const double _swipeVelocityThreshold = 200.0;

  /// 更新当前书籍列表从 Provider 状态
  void _updateBooksFromState(BookshelfState bookshelfState) {
    final allBooks = bookshelfState.books;

    // 缓存检查：输入未变化时直接复用上次结果，避免每次 build 重复过滤+映射
    // （原项目 RecyclerView 通过 DiffUtil 增量更新，Flutter 需自行缓存）
    if (identical(_cacheBooksRef, allBooks) &&
        identical(_cacheMissingFileUrlsRef, bookshelfState.missingFileUrls) &&
        _cacheGroupId == _currentGroupId &&
        _cacheCurrentBooks != null) {
      _currentBooks = _cacheCurrentBooks!;
      books = _currentBooks;
      return;
    }

    if (_currentGroupId == BookGroup.idRoot) {
      _currentBooks = _mapBooks(
        allBooks,
        missingFileUrls: bookshelfState.missingFileUrls,
      );
    } else {
      _currentBooks = _mapBooks(
        allBooks.where((book) {
          if (_currentGroupId == BookGroup.idLocal) {
            return book.isLocal;
          }
          return (book.group & _currentGroupId) > 0;
        }),
        missingFileUrls: bookshelfState.missingFileUrls,
      );
    }
    books = _currentBooks;

    // 更新缓存
    _cacheBooksRef = allBooks;
    _cacheMissingFileUrlsRef = bookshelfState.missingFileUrls;
    _cacheGroupId = _currentGroupId;
    _cacheCurrentBooks = _currentBooks;
  }

  /// 构建列表视图
  Widget _buildListView(List<dynamic> items, int bookSort) {
    // 手动排序模式下使用 ReorderableListView（对应原项目 ItemTouchHelper）
    final canReorder = bookSort == 3;
    // 对应上游 BookshelfFragment2.kt 的 ItemDecoration（position 0 / last
    // 在 margin 基础上再加 24）。item 自身已有 Padding(vertical: margin)，
    // 这里只补额外的 24，避免首项变成 2*margin + 24。
    // 原项目 fragment_bookshelf2.xml: RecyclerView paddingLeft/Right = 8dp，
    // 列表模式的 ItemDecoration 左右 outRect 为 0 -> 列表项左右 8dp。
    const listPadding = EdgeInsets.fromLTRB(8, 24, 8, 24);

    if (canReorder) {
      return ReorderableListView.builder(
        buildDefaultDragHandles: false,
        scrollController: _scrollController,
        padding: listPadding,
        itemCount: items.length,
        onReorderItem: (oldIndex, newIndex) {
          _onReorder(items, oldIndex, newIndex);
        },
        itemBuilder: (context, index) {
          final item = items[index];
          if (item is BookGroup) {
            // 分组项不可拖拽
            return _buildGroupListItem(
              item,
              key: ValueKey('group_${item.groupId}'),
            );
          } else if (item is BookItem) {
            // 书籍项可拖拽（对应原项目 ItemTouchCallback.isCanDrag）
            return ReorderableDragStartListener(
              key: ValueKey('book_${item.bookUrl}'),
              index: index,
              child: RepaintBoundary(child: _buildBookListItem(item)),
            );
          }
          return SizedBox.shrink(key: ValueKey('empty_$index'));
        },
      );
    }

    return ListView.builder(
      controller: _scrollController,
      padding: listPadding,
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        if (item is BookGroup) {
          return _buildGroupListItem(item);
        } else if (item is BookItem) {
          return RepaintBoundary(child: _buildBookListItem(item));
        }
        return const SizedBox.shrink();
      },
    );
  }

  /// 计算网格项的 childAspectRatio（对齐原项目 CoverImageView 的 5:7 宽高比）
  ///
  /// 原项目 GridLayoutManager 使用 wrap_content, CoverImageView.onMeasure 强制 height = width * 7 / 5
  /// Flutter GridView 需固定 childAspectRatio, 故根据 cellWidth 动态计算:
  /// - cellWidth = (screenWidth - (crossAxisCount - 1) * spacing) / crossAxisCount
  /// - imageHeight = cellWidth * 7 / 5 (5:7 宽高比)
  /// - textHeight = 12sp * 2行 * 1.2行高 + 4*2垂直padding ≈ 36.8
  ///   增加 buffer 至 42.0 以容纳 Flutter 文字渲染的 ascent/descent 度量差异
  /// - childAspectRatio = cellWidth / (imageHeight + textHeight)
  double _calcGridChildAspectRatio(int crossAxisCount) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    // 与 GridView 的 padding / spacing 保持一致：
    // 原生 RecyclerView 左右 8dp + ItemDecoration 每项左右各 margin，
    // 换算成 GridView 左右 padding = margin + 8。
    final margin = AppConfig.instance.bookshelfMargin.toDouble();
    final horizontalPadding = margin + 8;
    final crossAxisSpacing = margin * 2;
    final cellWidth =
        (screenWidth -
            horizontalPadding * 2 -
            (crossAxisCount - 1) * crossAxisSpacing) /
        crossAxisCount;
    // 模式 1 / 2 封面下方没有文字，cell 高度只需封面本身
    final textHeight = AppConfig.instance.showBooknameLayout == 0 ? 42.0 : 0.0;
    final imageHeight = cellWidth * 7 / 5;
    return cellWidth / (imageHeight + textHeight);
  }

  /// 构建网格视图
  Widget _buildGridView(List<dynamic> items, int layout, int bookSort) {
    final crossAxisCount = layout + 2;
    // 手动排序模式下启用拖拽（对应原项目 ItemTouchHelper）
    final canReorder = bookSort == 3;

    if (canReorder) {
      return _buildReorderableGridView(items, crossAxisCount);
    }

    final margin = AppConfig.instance.bookshelfMargin.toDouble();
    return GridView.builder(
      controller: _scrollController,
      // 首行顶部 / 末行底部额外 +24（对应上游 rowIndex == 0 / totalRows - 1）
      padding: EdgeInsets.fromLTRB(
        margin + 8,
        margin + 24,
        margin + 8,
        margin + 24,
      ),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        // 动态计算 childAspectRatio, 对齐原项目 CoverImageView 的 5:7 宽高比
        // 原项目 GridLayoutManager 使用 wrap_content, 由 CoverImageView.onMeasure 强制 height = width * 7 / 5
        // Flutter GridView 需固定 childAspectRatio, 故根据 cellWidth 动态计算
        childAspectRatio: _calcGridChildAspectRatio(crossAxisCount),
        crossAxisSpacing: margin * 2,
        mainAxisSpacing: margin * 2,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        if (item is BookGroup) {
          return _buildGroupGridItem(item);
        } else if (item is BookItem) {
          return RepaintBoundary(child: _buildBookGridItem(item));
        }
        return const SizedBox.shrink();
      },
    );
  }

  /// 构建可拖拽排序的网格视图（对应原项目 ItemTouchHelper + GridLayoutManager）
  Widget _buildReorderableGridView(List<dynamic> items, int crossAxisCount) {
    final margin = AppConfig.instance.bookshelfMargin.toDouble();
    return GridView.builder(
      controller: _scrollController,
      padding: EdgeInsets.fromLTRB(
        margin + 8,
        margin + 24,
        margin + 8,
        margin + 24,
      ),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        childAspectRatio: _calcGridChildAspectRatio(crossAxisCount),
        crossAxisSpacing: margin * 2,
        mainAxisSpacing: margin * 2,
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
                return RepaintBoundary(child: _buildBookGridItem(item));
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
    unawaited(_updateBookOrder(bookItems));
  }

  /// 更新书籍排序顺序到数据库（对应原项目 onClearView 中更新 order 字段）
  Future<void> _updateBookOrder(List<BookItem> bookItems) async {
    final bookshelfVm = ref.read(bookshelfViewModelProvider.notifier);
    final reorderedBooks = <Book>[];

    final bookMap = <String, Book>{};
    for (final b in await appDb.bookDao.getBooksByBookUrls(
      bookItems.map((e) => e.bookUrl).toList(),
    )) {
      bookMap[b.bookUrl] = b;
    }
    for (var i = 0; i < bookItems.length; i++) {
      final book = bookMap[bookItems[i].bookUrl];
      if (book != null) {
        book.order = i;
        reorderedBooks.add(book);
      }
    }

    await bookshelfVm.updateBookOrder(reorderedBooks);
  }

  /// 构建分组列表项（对应原项目 BookGroup ViewHolder）
  Widget _buildGroupListItem(BookGroup group, {Key? key}) {
    return Padding(
      key: key,
      // 列表布局的条目上下边距（对应上游 ItemDecoration 的 outRect）
      padding: EdgeInsets.symmetric(
        vertical: AppConfig.instance.bookshelfMargin.toDouble(),
      ),
      child: GestureDetector(
        onTap: () => _onGroupClick(group),
        onLongPress: () => _onGroupLongClick(group),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              SizedBox(
                width: 50,
                height: 70,
                // 与网格项同一套封面逻辑：自定义封面 → 组内前四本 2×2 → 占位
                child: _buildGroupCover(group, placeholderIconSize: 36),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  group.getDisplayName(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  // 对应原项目 item_bookshelf_list_group.xml: textColor=@color/primaryText, textSize=16sp
                  style: TextStyle(
                    fontSize: 16,
                    color: Theme.of(context).textTheme.bodyLarge?.color,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 分组封面取组内前几本书（对应 D12「文件夹分组默认显示前四本书封面」）
  static const int _groupCoverCount = 4;

  /// 各分组内最近阅读的书的封面（groupId -> 封面地址）
  ///
  /// 只在分组未设自定义封面时使用，避免为取 4 本把整个分组的书都查出来。
  final Map<int, List<String>> _groupCoverUrls = {};

  /// 加载各分组的封面书
  Future<void> _loadGroupCovers(List<BookGroup> groups) async {
    final result = <int, List<String>>{};
    for (final group in groups) {
      final books = await appDb.bookDao.getBooksByGroupLimit(
        group.groupId,
        _groupCoverCount,
      );
      result[group.groupId] = books
          .map((b) => b.getDisplayCover())
          .whereType<String>() // getDisplayCover() 可空，先滤掉 null
          .where((url) => url.isNotEmpty)
          .toList();
    }
    if (!mounted) return;
    setState(
      () => _groupCoverUrls
        ..clear()
        ..addAll(result),
    );
  }

  /// 分组封面：自定义封面优先；否则用组内前几本书的封面拼 2×2；
  /// 组内无书则退回文件夹占位
  Widget _buildGroupCover(BookGroup group, {double placeholderIconSize = 48}) {
    final placeholder = ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Center(
        child: Icon(
          Icons.folder,
          size: placeholderIconSize,
          color: Theme.of(context).colorScheme.outline,
        ),
      ),
    );

    final custom = group.cover;
    if (custom != null && custom.isNotEmpty) {
      return Image(
        image: ResizeImage(FileImage(File(custom)), width: 360),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => placeholder,
      );
    }

    final urls = _groupCoverUrls[group.groupId] ?? const <String>[];
    if (urls.isEmpty) return placeholder;

    // 不足四本时按实际数量排，仍占满格子
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        for (final url in urls.take(_groupCoverCount))
          CoverImageView(imageUrl: url, name: '', author: ''),
      ],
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
          Expanded(child: _buildGroupCover(group, placeholderIconSize: 48)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Text(
              group.getDisplayName(),
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              // 对应原项目 item_bookshelf_grid_group.xml: textColor=@color/primaryText, textSize=12sp
              style: TextStyle(
                fontSize: 12,
                height: 1.2,
                color: Theme.of(context).textTheme.bodyLarge?.color,
              ),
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

    return Padding(
      // 列表布局的条目上下边距（对应上游 ItemDecoration 的 outRect）
      padding: EdgeInsets.symmetric(
        vertical: AppConfig.instance.bookshelfMargin.toDouble(),
      ),
      child: GestureDetector(
        onTap: () => _onBookClick(book),
        onLongPress: () => _onBookLongClick(book),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: [
              SizedBox(
                width: 50,
                height: 70,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CoverImageView(
                        imageUrl: book.coverUrl,
                        name: book.name,
                        author: book.author,
                      ),
                    ),
                    if (book.hasUpdate)
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: Color(ThemeConfig.getAccentColor()),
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
                          child: Text(
                            'file_missing'.getString(context),
                            style: const TextStyle(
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
                          padding: const EdgeInsets.symmetric(
                            horizontal: 3,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.error,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          constraints: const BoxConstraints(minWidth: 14),
                          child: Text(
                            '${book.unreadChapterNum}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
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
                        color: book.hasUpdate
                            ? Color(ThemeConfig.getAccentColor())
                            : null,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      book.author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    if (readProgress.isNotEmpty)
                      Text(
                        readProgress,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.blue,
                        ),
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
                              ? Color(ThemeConfig.getAccentColor())
                              : Theme.of(context).colorScheme.onSurfaceVariant,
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
                            style: TextStyle(
                              fontSize: 11,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          );
                        },
                      ),
                    ],
                    if (showWaitUpCount && book.lastCheckCount > 0) ...[
                      const SizedBox(height: 2),
                      Text(
                        AppI18n.tFormat('chapters_pending_update_arg', [
                          book.lastCheckCount,
                        ]),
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
                  child: CoverImageView(
                    imageUrl: book.coverUrl,
                    name: book.name,
                    author: book.author,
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.error,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      constraints: const BoxConstraints(minWidth: 16),
                      child: Text(
                        '${book.unreadChapterNum}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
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
                      child: Text(
                        'file_missing'.getString(context),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                // 模式 2：书名叠加在封面底部（对应 item_bookshelf_grid2）
                if (AppConfig.instance.showBooknameLayout == 2)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            Color(0xA0000000),
                            Color(0x60000000),
                            Color(0x00000000),
                          ],
                          stops: [0.0, 0.7, 1.0],
                        ),
                        borderRadius: BorderRadius.all(Radius.circular(4)),
                      ),
                      child: Text(
                        book.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.left,
                        style: const TextStyle(
                          fontSize: 11,
                          height: 1.2,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // 可关闭（对应上游 showBooknameLayout，仅网格布局生效）
          if (AppConfig.instance.showBooknameLayout == 0)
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
                  fontWeight: book.hasUpdate
                      ? FontWeight.bold
                      : FontWeight.normal,
                  color: book.hasUpdate
                      ? Color(ThemeConfig.getAccentColor())
                      : null,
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
      // 分组变化后刷新各分组的封面书（组内书籍增删也要跟着变）
      unawaited(_loadGroupCovers(groups));
    }
  }

  @override
  void upSort() {
    // 对应原项目 Line 123-125: initBooksData()
    unawaited(_loadBooksForGroup());
  }
}

/// 遍历 render object 树查找第一个 RenderSliverList
/// （参考 drag_select_touch_helper.dart 中的 _SliverListFinder 实现）
///
/// 用于 [_estimateListItemHeight] 获取列表项实际高度,
/// 在调整 scroll offset 维持顶部插入项时视觉位置不变时使用。
class _SliverListFinder {
  RenderSliverList? result;

  void visit(RenderObject child) {
    if (result != null) return;
    if (child is RenderSliverList) {
      result = child;
      return;
    }
    child.visitChildren(visit);
  }
}
