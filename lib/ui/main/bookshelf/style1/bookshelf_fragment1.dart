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

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localization/flutter_localization.dart';

import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_group.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/constants/book_type.dart';
import 'package:legava/ui/main/bookshelf/base_bookshelf_fragment.dart';
import 'package:legava/ui/main/main_view_model.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/ui/main/bookshelf/bookshelf_view_model.dart';
import 'package:legava/ui/main/bookshelf/bookshelf_header.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/color_utils.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/ui/book/import/remote/remote_book_activity.dart';
import 'package:legava/ui/book/search/book_search_activity.dart';
import 'package:legava/ui/book/import/local/import_local_activity.dart';
import 'package:legava/ui/book/import/wifi_upload_dialog.dart'; // showWifiUploadDialog
import 'package:legava/ui/book/manage/bookshelf_manage_activity.dart';
import 'package:legava/ui/book/cache/cache_activity.dart';
import 'package:legava/ui/about/app_log_dialog.dart';
import 'package:legava/ui/book/group/group_manage_dialog.dart';
import 'package:legava/ui/book/group/group_edit_dialog.dart';
import 'package:legava/ui/widget/mouse_drag_scroll.dart';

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
    with
        BaseBookshelfFragmentMixin<BookshelfFragment1>,
        TickerProviderStateMixin {
  // 弹窗菜单图标颜色（统一灰色，提取为 static const 避免重复分配）
  /// 弹出菜单图标颜色
  ///
  /// 不能写死 #595757：深色主题的弹出菜单背景也是深的，图标会看不见。
  /// 按菜单实际背景算对比色（同 toc_activity 的既有做法），
  /// 只影响本菜单，不动全局主题。
  Color get _menuIconColor => ColorUtils.popupMenuForeground(Theme.of(context));

  /// TabController（对应原项目 TabLayout + ViewPager）
  TabController? _tabController;

  /// 分组列表（对应原项目 bookGroups）
  List<BookGroup> _bookGroups = [];

  /// 每个 groupId 对应的 BooksFragment GlobalKey
  final Map<int, GlobalKey<books_frag.BooksFragmentState>> _fragmentKeys = {};

  /// 事件取消订阅函数
  Function()? _eventUnsubscribe;
  final List<Function()> _eventUnsubscribes = [];

  /// 保存的 Tab 位置（对应原项目 AppConfig.saveTabPosition）
  int _savedTabPosition = 0;

  // ==================== 过滤缓存（Flutter 优化）====================
  // 避免每次 build() 对每个分组重复执行 O(M) 过滤+映射（N 分组 = O(N×M)）
  // 原项目 RecyclerView 通过 DiffUtil 增量更新，Flutter 需自行缓存
  List<Book>? _cacheBooksRef;
  Set<String>? _cacheMissingFileUrlsRef;
  List<BookGroup>? _cacheGroupsRef;
  final Map<int, List<BookItem>> _filterCache = {};

  /// 保存 BookshelfNotifier 引用，避免在 dispose 中使用 ref（Riverpod 规范）
  BookshelfViewModel? _bookshelfNotifier;

  @override
  void initState() {
    super.initState();
    // 保存 BookshelfNotifier 引用，避免在 dispose 中使用 ref（Riverpod 规范）
    _bookshelfNotifier = ref.read(bookshelfViewModelProvider.notifier);
    groupId = 0;
    books = widget.initialBooks ?? [];

    // 读取保存的 Tab 位置
    _savedTabPosition = AppConfig.instance.prefs.getInt('saveTabPosition') ?? 0;

    // 初始化分组数据
    initBookGroupData();

    // 监听书架刷新事件
    _setupEventListeners();

    // 首次加载书架数据
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(ref.read(bookshelfViewModelProvider.notifier).loadBooks());
      // 启动数据库实时监听（对应原项目 BookDao.flowByGroup 的 Flowable 订阅）
      ref.read(bookshelfViewModelProvider.notifier).startListening();
    });
  }

  /// 设置事件监听器
  void _setupEventListeners() {
    _eventUnsubscribe = observeEvent(EventBus.upBookShelf, (data) {
      unawaited(ref.read(bookshelfViewModelProvider.notifier).loadBooks());
    });
    _eventUnsubscribes.add(
      observeEvent(EventBus.recreate, (_) {
        if (!mounted) return;
        setState(() {});
      }),
    );
  }

  @override
  void dispose() {
    _eventUnsubscribe?.call();
    for (final unsubscribe in _eventUnsubscribes) {
      unsubscribe();
    }
    _eventUnsubscribes.clear();
    _tabController?.removeListener(_onTabChanged);
    _tabController?.dispose();
    // 停止数据库实时监听
    _bookshelfNotifier?.stopListening();
    disposeBookGroupData();
    super.dispose();
  }

  /// Tab 选中变化回调（对应原项目 onTabSelected）
  void _onTabChanged() {
    if (_tabController != null && !_tabController!.indexIsChanging) {
      // 保存选中位置（对应原项目 AppConfig.saveTabPosition = tab.position）
      final position = _tabController!.index;
      unawaited(AppConfig.instance.prefs.setInt('saveTabPosition', position));
      // 更新 ViewModel 的 groupId，使分组自定义排序生效
      // （对应原项目 BooksFragment 中通过 group.getRealBookSort() 获取排序方式）
      if (position < _bookGroups.length) {
        final groupId = _bookGroups[position].groupId;
        ref.read(bookshelfViewModelProvider.notifier).setGroupId(groupId);
      }
    }
  }

  /// 获取或创建 BooksFragment 的 GlobalKey
  GlobalKey<books_frag.BooksFragmentState> _getFragmentKey(int groupId) {
    return _fragmentKeys.putIfAbsent(
      groupId,
      () => GlobalKey<books_frag.BooksFragmentState>(),
    );
  }

  /// 初始化或更新 TabController
  void _updateTabController(int tabCount) {
    final oldController = _tabController;
    if (oldController != null) {
      oldController.removeListener(_onTabChanged);
    }

    // 确保保存的位置不超出范围
    final initialIndex = _savedTabPosition.clamp(
      0,
      tabCount > 0 ? tabCount - 1 : 0,
    );

    _tabController = TabController(
      length: tabCount,
      vsync: this,
      initialIndex: initialIndex,
    );
    _tabController!.addListener(_onTabChanged);

    oldController?.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 通过 ref.watch 监听书架数据变化
    final bookshelfState = ref.watch(bookshelfViewModelProvider);

    // 对齐原项目 TitleBar 布局：
    // TitleBar 继承 AppBarLayout（垂直 LinearLayout）：
    //   Row 1: Toolbar（标题"书架" + 搜索按钮 + 更多选项菜单）
    //   Row 2: TabLayout（分组标签，通过 app:contentLayout 注入）
    // Flutter 适配：title="书架"，bottom=TabBar（分组标签）
    final primaryTextColor = ColorUtils.getPrimaryTextColor(
      ColorUtils.isColorLight(Theme.of(context).primaryColor),
    );

    return Scaffold(
      appBar: AppBar(
        // 对应原项目 app:title="@string/bookshelf"
        // 当无分组时显示"书架"文字标题；有分组时由 TabBar 占据 title 区域
        // 用户要求: 分组标签放在 AppBar 中，靠左，与搜索/更多选项横向对齐
        // Flutter 适配: 将 TabBar 作为 AppBar 的 title，搜索/更多选项作为 actions
        actions: [
          // 搜索按钮（对应原项目 BaseBookshelfFragment: menu_search -> startActivity<SearchActivity>()）
          // 原项目 BookshelfFragment1 虽实现 SearchView.OnQueryTextListener 但从未注册,为死代码
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: 'search'.getString(context),
            onPressed: () {
              Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const SearchScreen()));
            },
          ),
          // 更多菜单（对应原项目 Toolbar overflow 按钮，tooltip 为"更多选项"）
          PopupMenuButton<String>(
            tooltip: 'more_options'.getString(context),
            iconColor: primaryTextColor,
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
                    books.map((e) => e.bookUrl).toList(),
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
                case 'wifi_upload':
                  // WiFi 传书：展示电脑端上传地址（Web 服务未开启时引导开启）
                  unawaited(showWifiUploadDialog(context));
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
                    books.map((e) => e.bookUrl).toList(),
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
        // 对应原项目 TitleBar 通过 app:contentLayout="@layout/view_tab_layout_min" 注入 TabLayout
        // view_tab_layout_min.xml: tabMode=scrollable, tabMaxWidth=100dp, tabMinWidth=10dp,
        //   tabBackground=transparent, tabRippleColor=transparent
        // 用户要求: 分组标签放在 AppBar title 区域，靠左，与搜索/更多选项横向对齐
        // Flutter 适配: 当有分组时，title 区域显示 TabBar（scrollable, 左对齐, 替换"书架"文字）
        //   布局: [TabBar(左对齐, scrollable)] [搜索按钮] [更多选项按钮] 同一横行
        title: _bookGroups.isNotEmpty
            ? SizedBox(
                // 原项目 view_tab_layout_min.xml 的 TabLayout 是 match_parent，
                // 指示条贴在 Toolbar 底边。Flutter 的 TabBar 默认高 48，
                // 放进 56 高的 AppBar title 会被垂直居中，指示条底下多出 4px
                // 一条同色空白，和列表顶部留白连起来就显得间隔突兀。
                // 撑满 toolbar 高度后指示条贴合底边，与上游一致。
                height: kToolbarHeight,
                child: MouseDragScroll(
                  child: TabBar(
                    controller: _tabController,
                    isScrollable: true, // 对应原项目 TabLayout.MODE_SCROLLABLE
                    tabAlignment: TabAlignment.start,
                    indicatorSize: TabBarIndicatorSize
                        .label, // 对应原项目 isTabIndicatorFullWidth = false
                    dividerHeight: 0, // 无分割线（对应原项目 tabBackground = transparent）
                    indicatorColor: Color(ThemeConfig.getAccentColor()),
                    labelColor: primaryTextColor,
                    unselectedLabelColor: primaryTextColor.withValues(
                      alpha: 0.7,
                    ),
                    tabs: _buildTabs(),
                  ),
                ),
              )
            : Text('bookshelf'.getString(context)),
      ),
      // 对应原项目 ViewPager：使用 TabBarView
      // 书架头部（统计/继续阅读，开关默认关闭，对应上游 2026/07/25）
      body: Column(
        children: [
          const BookshelfHeader(),
          Expanded(
            child: _bookGroups.isNotEmpty
                ? TabBarView(
                    controller: _tabController,
                    children: _buildTabViews(bookshelfState),
                  )
                : _buildEmptyBooksFragment(bookshelfState),
          ),
        ],
      ),
    );
  }

  /// 构建分组 Tab 列表（对应原项目 TabFragmentPageAdapter.getPageTitle）
  List<Widget> _buildTabs() {
    return _bookGroups.map((group) {
      return GestureDetector(
        onLongPress: () {
          // 长按弹出 GroupEditDialog（对应原项目 tab.view.setOnLongClickListener）
          _showGroupEditDialog(group);
        },
        child: Tab(text: group.groupName),
      );
    }).toList();
  }

  /// 构建 TabBarView 子页面（对应原项目 TabFragmentPageAdapter.getItem）
  List<Widget> _buildTabViews(BookshelfState bookshelfState) {
    return _bookGroups.map((group) {
      // 根据分组过滤书籍
      final filteredBooks = _filterBooksByGroup(
        bookshelfState.books,
        group.groupId,
        missingFileUrls: bookshelfState.missingFileUrls,
      );

      // 更新 mixin 中的 books 和 groupId
      if (_tabController != null &&
          _bookGroups.indexOf(group) == _tabController!.index) {
        groupId = group.groupId;
        books = filteredBooks;
      }

      final key = _getFragmentKey(group.groupId);
      return books_frag.BooksFragment(
        key: key,
        books: filteredBooks,
        groupId: group.groupId,
        enableRefresh: group.enableRefresh,
        style: _getBookshelfStyle(),
        callback: widget.callback,
      );
    }).toList();
  }

  /// 构建空分组时的书籍 Fragment
  Widget _buildEmptyBooksFragment(BookshelfState bookshelfState) {
    final allBooks = bookshelfState.books;

    final allBookItems = allBooks.map((book) {
      return BookItem(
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
        order: book.order,
        fileMissing: bookshelfState.missingFileUrls.contains(book.bookUrl),
      );
    }).toList();
    books = allBookItems;

    return books_frag.BooksFragment(
      books: allBookItems,
      style: _getBookshelfStyle(),
      callback: widget.callback,
    );
  }

  /// 根据分组过滤书籍（对应原项目 BookDao.flowByGroup）
  List<BookItem> _filterBooksByGroup(
    List<Book> allBooks,
    int groupId, {
    Set<String>? missingFileUrls,
  }) {
    // 缓存检查：输入未变化时直接返回缓存结果，避免每次 build 重复过滤+映射
    if (!identical(_cacheBooksRef, allBooks) ||
        !identical(_cacheMissingFileUrlsRef, missingFileUrls) ||
        !identical(_cacheGroupsRef, _bookGroups)) {
      _cacheBooksRef = allBooks;
      _cacheMissingFileUrlsRef = missingFileUrls;
      _cacheGroupsRef = _bookGroups;
      _filterCache.clear();
    } else {
      final cached = _filterCache[groupId];
      if (cached != null) return cached;
    }

    List<Book> filtered;
    if (groupId == BookGroup.idAll) {
      // 全部分组，显示所有书籍
      filtered = allBooks;
    } else if (groupId == BookGroup.idLocal) {
      // 本地分组
      filtered = allBooks.where((book) => book.isLocal).toList();
    } else if (groupId == BookGroup.idAudio) {
      // 音频分组
      filtered = allBooks.where((book) => book.isType(BookType.audio)).toList();
    } else if (groupId == BookGroup.idError) {
      // 更新失败分组
      filtered = allBooks
          .where((book) => book.isType(BookType.updateError))
          .toList();
    } else if (groupId == BookGroup.idNetNone) {
      // 网络未分组
      final sumGroupId = _getSumGroupId();
      filtered = allBooks
          .where(
            (book) =>
                !book.isType(BookType.audio) &&
                !book.isLocal &&
                (sumGroupId & book.group) == 0,
          )
          .toList();
    } else if (groupId == BookGroup.idLocalNone) {
      // 本地未分组
      final sumGroupId = _getSumGroupId();
      filtered = allBooks
          .where(
            (book) =>
                !book.isType(BookType.audio) &&
                book.isLocal &&
                (sumGroupId & book.group) == 0,
          )
          .toList();
    } else {
      // 用户分组（groupId >= 0，使用位运算）
      filtered = allBooks.where((book) => (book.group & groupId) > 0).toList();
    }

    final result = filtered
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
            order: book.order,
            fileMissing: missingFileUrls?.contains(book.bookUrl) ?? false,
          ),
        )
        .toList();
    _filterCache[groupId] = result;
    return result;
  }

  /// 获取所有用户分组的 groupId 之和（对应原项目 BookGroupDao.idsSum）
  /// 用于判断书籍是否属于任何用户分组
  int _getSumGroupId() {
    int sum = 0;
    for (final group in _bookGroups) {
      if (group.groupId > 0) {
        sum |= group.groupId;
      }
    }
    return sum;
  }

  /// 获取书架样式（对应原项目 BooksFragment.kt Line 65-72）
  /// bookshelfLayout: 0=列表, 1=网格3列, 2=网格4列, 3=网格5列, 4=网格6列
  books_frag.BookshelfStyle _getBookshelfStyle() {
    final layout = AppConfig.instance.bookshelfLayout;
    if (layout == 0) {
      return books_frag.BookshelfStyle.list;
    }
    return books_frag.BookshelfStyle.grid;
  }

  /// 显示分组编辑对话框（对应原项目 GroupEditDialog）
  void _showGroupEditDialog(BookGroup group) {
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

  /// Tab 再次选中回调（对应原项目 onTabReselected）
  /// 显示分组名称和书籍数量，并滚动到顶部
  @override
  void gotoTop() {
    // 对应原项目 Line 134-136: fragmentMap[groupId]?.gotoTop()
    final key = _fragmentKeys[groupId];
    key?.currentState?.gotoTop();
    // 对应原项目 onTabReselected: toast 显示分组名称和书籍数量
    if (_tabController != null && _tabController!.index < _bookGroups.length) {
      final group = _bookGroups[_tabController!.index];
      final bookshelfState = ref.read(bookshelfViewModelProvider);
      final count = _filterBooksByGroup(
        bookshelfState.books,
        group.groupId,
        missingFileUrls: bookshelfState.missingFileUrls,
      ).length;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${group.groupName}($count)'),
          duration: const Duration(seconds: 1),
        ),
      );
    }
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

    final groups = data.cast<BookGroup>();

    if (groups.isEmpty) {
      // 对应原项目 appDb.bookGroupDao.enableGroup(BookGroup.IdAll)
      // fire-and-forget 但捕获异常避免静默丢失（对齐原项目 launch{} 协程异常处理）
      unawaited(() async {
        try {
          await appDb.bookGroupDao.enableGroup(BookGroup.idAll);
        } catch (e) {
          debugPrint('enableGroup failed: $e');
        }
      }());
      return;
    }

    if (!listEquals(groups, _bookGroups)) {
      setState(() {
        _bookGroups = List.from(groups);
        // 更新 TabController
        _updateTabController(_bookGroups.length);
      });
    }
  }

  @override
  void upSort() {
    // 对应原项目 Line 108-110: 重新加载书籍并排序
    unawaited(ref.read(bookshelfViewModelProvider.notifier).loadBooks());
  }
}

/// 简单的列表比较工具
bool listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
