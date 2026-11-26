library;

import 'package:legava/generated/i18n_keys.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'; // ConsumerState, ConsumerStatefulWidget, ref
import 'package:legava/utils/i18n_format_extension.dart';
import 'package:legava/data/app_database.dart'; // appDb
import 'package:legava/data/entities/book.dart'; // Book
import 'package:legava/data/entities/search_book.dart';
import 'package:legava/data/entities/search_keyword.dart'; // SearchKeyword
import 'package:legava/helpers/config/app_config.dart'; // AppConfig
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/view_models/search_model.dart'; // SearchModelNotifier, searchModelProvider
import 'package:legava/ui/about/app_log_dialog.dart'; // AppLogDialog
import 'package:legava/ui/book/info/book_info_activity.dart';
import 'package:legava/ui/widget/history_toggle.dart';
import 'package:legava/utils/search_keyword.dart'; // BookInfoActivity
import 'package:legava/ui/book/source/manage/book_source_activity.dart';

import 'search_result_filter.dart'; // filterSearchResults // BookSourceManageScreen

import 'package:legava/ui/widget/anima/explosion_field/explosion_field.dart'; // ExplosionField
import 'package:legava/ui/widget/popup_action.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/color_utils.dart';

import 'search_scope.dart'; // SearchScope
import 'search_scope_dialog.dart'; // SearchScopeDialog
import 'package:legava/utils/app_toast.dart';

part 'book_search_activity_parts.dart';

/// 书籍搜索界面 - 对应原 Android 项目的 SearchActivity
class SearchScreen extends ConsumerStatefulWidget {
  final String? searchScope; // 搜索范围（对应原项目 Line 329-331）
  final String?
  query; // 搜索关键字（对应原项目 SearchActivity.start(context, key) 的 intent extra "key"）

  const SearchScreen({super.key, this.searchScope, this.query});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen>
    with WidgetsBindingObserver {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();

  StreamSubscription? _historySubscription;
  StreamSubscription? _bookshelfSubscription;
  StreamSubscription?
  _bookshelfKeysSubscription; // 书架全量标识监听（对应原项目 SearchViewModel.init flowAll）
  StreamSubscription? _groupsSubscription;

  List<SearchBook> _searchResults = [];

  /// 未过滤的全部搜索结果（含被屏蔽词剔除的）
  ///
  /// 过滤只改 [_searchResults]；改过滤词后要对**全量**重放，否则被剔除的
  /// 条目永远回不来（对应原项目 filterSearchResults(viewModel.searchBookLiveData...)）。
  List<SearchBook> _allSearchResults = [];
  List<Book> _bookshelfResults = []; // 书架搜索结果（对应原项目 bookAdapter）
  List<String> _searchHistory = [];
  List<String> _groups = []; // 启用的分组列表（对应原项目 SearchActivity.groups）
  bool _isSearching = false;
  bool _showHistory = true;
  late SearchScope _searchScope; // 搜索范围（对应原项目 SearchScope）
  Set<String> _bookshelfKeys = {}; // 已在书架的书籍标识（对应原项目 SearchViewModel.bookshelf）

  /// 阅读记录索引（对应原项目 ReadRecordIndex）。
  ///
  /// key 为 displayBookName，value 为 displayAuthor 集合；空作者集合表示
  /// 该书名通配所有作者，与上游 `ReadRecordIndex.contains` 一致。
  final Map<String, Set<String>> _readRecordIndex = <String, Set<String>>{};

  bool _isManualStopSearch =
      false; // 是否手动停止搜索（对应原项目 SearchActivity.isManualStopSearch）
  bool _hasMore = true; // 是否有更多结果（对应原项目 SearchViewModel.hasMore）

  @override
  void initState() {
    super.initState();
    // 注册生命周期观察者（对应原项目 lifecycle.repeatOnLifecycle(RESUMED)）
    WidgetsBinding.instance.addObserver(this);
    // 初始化搜索范围（对应原项目 SearchActivity.receiptIntent Line 329-331）
    _searchScope = SearchScope(AppConfig().searchScope);
    if (widget.searchScope != null && widget.searchScope!.isNotEmpty) {
      _searchScope.update(
        widget.searchScope!,
        postValue: false,
        save: false, // 外部临时范围不缓存（对应上游 receiptIntent）
      );
    }
    _subscribeBookshelfKeys();
    unawaited(_loadReadRecordIndex());
    upHistory(null);

    // 订阅启用的分组列表（对应原项目 SearchActivity.initData Line 308-312）
    _groupsSubscription = appDb.bookSourceDao.flowEnabledGroups().listen((
      groups,
    ) {
      if (mounted) {
        setState(() {
          _groups = groups;
        });
      }
    });

    // 监听滚动到底部事件（对应原项目 SearchActivity Line 247-268）
    _scrollController.addListener(_onScroll);

    // 对应原项目 SearchActivity.receiptIntent Line 333-339:
    // val key = intent?.getStringExtra("key")
    // if (key.isNullOrBlank()) { searchView.requestFocus() }
    // else { searchView.setQuery(key, true) }
    if (widget.query != null && widget.query!.trim().isNotEmpty) {
      _searchController.text = widget.query!.trim();
      // setQuery(key, true) → 填充搜索框并立即搜索
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_performSearch(widget.query!.trim()));
        }
      });
    }
  }

  /// 滚动事件处理（对应原项目 SearchActivity Line 247-268）
  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent) {
      _scrollToBottom();
    }
  }

  /// 应用生命周期变化（对应原项目 SearchActivity.initData Line 313-322:
  /// lifecycle.repeatOnLifecycle(Lifecycle.State.RESUMED) { viewModel.resume() })
  ///
  /// 原项目在 Activity RESUMED 时调用 resume()，在 paused 时调用 pause()
  /// Flutter 通过 WidgetsBindingObserver 监听应用级生命周期：
  /// - 应用进入后台（paused/inactive/hidden）→ 暂停搜索，节省资源
  /// - 应用回到前台（resumed）→ 恢复搜索
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final searchModel = ref.read(searchModelProvider.notifier);
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      // 应用进入后台或失去焦点，暂停搜索
      searchModel.pause();
    } else if (state == AppLifecycleState.resumed) {
      // 应用回到前台，恢复搜索；同时刷新阅读记录索引，避免刚读过的书
      // 回到搜索页后仍不显示橙点。
      searchModel.resume();
      if (mounted) unawaited(_loadReadRecordIndex());
    }
  }

  /// 滚动到底部时自动继续搜索（对应原项目 SearchActivity.scrollToBottom Line 345-355）
  void _scrollToBottom() {
    if (_isManualStopSearch) {
      return;
    }
    if (!_isSearching && _searchController.text.trim().isNotEmpty && _hasMore) {
      unawaited(_performSearch(''));
    }
  }

  /// 订阅书架书籍标识（对应原项目 SearchViewModel.init flowAll().mapLatest）
  ///
  /// 监听书架变化，当书架变化时局部刷新已显示搜索结果的 "isInBookshelf" 标记。
  /// 原项目通过 flowAll().mapLatest 监听书架变化，Flutter 使用 Stream.listen 实现。
  void _subscribeBookshelfKeys() {
    unawaited(_bookshelfKeysSubscription?.cancel());
    _bookshelfKeysSubscription = appDb.bookDao
        .flowAll()
        .map((books) {
          final keys = <String>{};
          for (final book in books) {
            if (!book.isNotShelf) {
              final name = book.name;
              final author = book.author;
              if (author.isNotEmpty) {
                keys.add('$name-$author');
              }
              keys.add(name);
              keys.add(book.bookUrl); // 对应原项目 keys.add(it.bookUrl)
            }
          }
          return keys;
        })
        .listen(
          (keys) {
            // 对应原项目 collect { bookshelf.clear(); bookshelf.addAll(it); upAdapterLiveData.postValue("isInBookshelf") }
            if (mounted) {
              setState(() {
                _bookshelfKeys = keys;
              });
            }
          },
          onError: (e) {
            // 对应原项目 .catch { AppLog.put("搜索界面获取书籍列表失败\n${it.localizedMessage}", it) }
            debugPrint('搜索界面获取书籍列表失败: $e');
          },
        );
  }

  /// 加载阅读记录书名索引（对应原项目 SearchViewModel.init 里
  /// readRecordDao.flowAll().mapLatest { ReadRecordIndex.of(it) }）
  ///
  /// legava 的 ReadRecordDao 只有一次性查询，这里在打开搜索页与每次开始
  /// 新搜索前各刷一次，保证刚读过的书也能标出来。
  Future<void> _loadReadRecordIndex() async {
    try {
      final records = await appDb.readRecordDao.all;
      if (!mounted) return;
      final index = <String, Set<String>>{};
      for (final record in records) {
        final name = record.displayBookName.trim();
        if (name.isEmpty) continue;
        final author = record.displayAuthor.trim();
        index.putIfAbsent(name, () => <String>{}).add(author);
      }
      setState(() {
        _readRecordIndex
          ..clear()
          ..addAll(index);
      });
    } catch (e) {
      debugPrint('搜索界面加载阅读记录失败: $e');
    }
  }

  /// 是否读过（对应原项目 SearchViewModel.hasReadRecord）
  ///
  /// 「标识读过的书籍」开关关闭时一律返回 false（对应上游
  /// `if (!AppConfig.showSearchReadRecord) return false`）。
  bool _hasReadRecord(SearchBook book) {
    if (!AppConfig.instance.showSearchReadRecord) return false;
    final authors = _readRecordIndex[book.name.trim()];
    if (authors == null) return false;
    final author = book.author.trim();
    if (author.isEmpty) return true;
    return authors.any((it) => it.isEmpty || it == author);
  }

  /// 统一更新搜索历史和书架搜索结果（对应原项目 upHistory Line 374-390）
  void upHistory(String? key) {
    // 取消之前的订阅
    unawaited(_historySubscription?.cancel());
    unawaited(_bookshelfSubscription?.cancel());
    _historySubscription = null;
    _bookshelfSubscription = null;

    if (key == null || key.isEmpty) {
      // 无搜索关键字：订阅全部搜索历史，隐藏书架结果
      _historySubscription = appDb.searchKeywordDao.flowByTime().listen((
        keywords,
      ) {
        if (mounted) {
          setState(() {
            _searchHistory = keywords
                .map((k) => k.word)
                .where(SearchKeywordInput.isValid)
                .toList();
          });
        }
      });
      if (mounted) {
        setState(() {
          _bookshelfResults = [];
        });
      }
    } else {
      // 有关键字：订阅过滤后的搜索历史，订阅书架搜索结果
      _historySubscription = appDb.searchKeywordDao.flowSearch(key).listen((
        keywords,
      ) {
        if (mounted) {
          setState(() {
            _searchHistory = keywords
                .map((k) => k.word)
                .where(SearchKeywordInput.isValid)
                .toList();
          });
        }
      });
      _bookshelfSubscription = appDb.bookDao.flowSearch(key).listen((books) {
        if (mounted) {
          setState(() {
            _bookshelfResults = books;
          });
        }
      });
    }
  }

  Future<void> _performSearch(String keyword) async {
    // 对应原项目 SearchViewModel.search Line 98-112
    // 空字符串表示继续搜索下一页（对应原项目 viewModel.search("")）
    final rawKey = keyword.isEmpty ? _searchController.text.trim() : keyword;
    final searchKey = SearchKeywordInput.clean(rawKey);
    if (searchKey == null) return;

    final isNewSearch = keyword.isNotEmpty;

    // 防重复触发：「继续搜索下一页」由滚动到底部自动调用，快速滚动会在
    // 上一页尚未返回时重复进入，导致同一页被并发请求、结果重复插入列表。
    // 新搜索（换了关键词）不受此限制，因为那是有意的重新开始。
    if (!isNewSearch && _isSearching) return;

    if (isNewSearch) {
      // 保存搜索历史（对应原项目 SearchActivity.kt Line 193:
      //   viewModel.saveSearchKey(searchKey)
      //   viewModel.searchKey = ""
      //   viewModel.search(searchKey)
      // 在搜索开始前保存，避免搜索过程中页面关闭导致历史丢失）
      unawaited(_saveSearchHistory(searchKey));
      // 刷新阅读记录索引：刚在阅读器里读过的书，这次搜索也要能标出来
      // （legava 的 ReadRecordDao 没有流，只能每次开搜前重拉一次）
      unawaited(_loadReadRecordIndex());

      setState(() {
        _isSearching = true;
        _showHistory = false;
        _searchResults = []; // 清空之前的结果
        _isManualStopSearch = false;
        _hasMore = true;
      });
    } else {
      // 继续搜索下一页
      setState(() {
        _isSearching = true;
      });
    }

    // 提前捕获 ScaffoldMessenger（避免 async gap 问题）

    try {
      // 1. 获取搜索范围对应的书源列表（对应原项目 SearchScope.getBookSourceParts）
      final sources = await _searchScope.getBookSourceParts();

      if (sources.isEmpty) {
        if (!mounted) return;
        AppToast.showMessage(AppI18n.t('enabled_source_empty'));
        setState(() {
          _isSearching = false;
        });
        return;
      }

      // 2. 获取 SearchModelNotifier（对应原项目 SearchViewModel.searchModel）
      final searchModel = ref.read(searchModelProvider.notifier);

      // 3. 设置搜索回调（对应原项目 SearchModel.CallBack）
      // 搜索取消回调（对应原项目 SearchModel.CallBack.onSearchCancel Line 55-60:
      //   override fun onSearchCancel(exception: Throwable?) {
      //     isSearchLiveData.postValue(false)
      //     exception?.let { context.toastOnUi(it.localizedMessage) }
      //   })
      searchModel.onSearchCancel = (exception) {
        if (!mounted) return;
        setState(() {
          _isSearching = false;
        });
        if (exception != null) {
          // 显示错误提示（对应原项目 context.toastOnUi）
          AppToast.showMessage(exception.toString());
        }
      };

      searchModel.onSearchSuccess = (results) {
        if (!mounted) return;
        final previousLength = _searchResults.length;
        setState(() {
          // 先记全量，再按过滤词过滤后展示（对应原项目
          // searchBookLiveData.observe { adapter.setItems(filterSearchResults(it, filter)) }）
          _allSearchResults = results;
          _searchResults = filterSearchResults(
            results,
            AppConfig.instance.searchResultFilter,
          );
        });
        // 对应原项目 registerAdapterDataObserver：新数据插入到位置0时自动滚动到顶部
        if (results.length > previousLength && previousLength == 0) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_scrollController.hasClients) {
              _scrollController.jumpTo(0);
            }
          });
        }
      };

      searchModel.onSearchFinish = (isEmpty, hasMore) {
        if (!mounted) return;
        setState(() {
          _isSearching = false;
          _hasMore = hasMore;
        });

        // 搜索结束空结果提示（对应原项目 searchFinishLiveData.observe Line 437-457）
        if (isEmpty && isNewSearch && !_searchScope.isAll()) {
          final precisionSearch = AppConfig().precisionSearch;
          // 对应原项目 SearchActivity.kt:440,448 viewModel.searchScope.display
          final displayScope = _searchScope.display;
          if (precisionSearch) {
            _showEmptyResultDialog(
              I18nFmt.searchEmptyClosePrecision(displayScope),
              onConfirm: () {
                AppConfig().precisionSearch = false;
                setState(() {
                  _isSearching = true;
                });
                unawaited(_performSearch(searchKey));
              },
            );
          } else {
            _showEmptyResultDialog(
              I18nFmt.searchEmptySwitchAllGroup(displayScope),
              onConfirm: () {
                _searchScope.update('');
                setState(() {
                  _isSearching = true;
                });
                unawaited(_performSearch(searchKey));
              },
            );
          }
        }
      };

      // 4. 开始搜索（对应原项目 SearchModel.search Line 53-75）
      await searchModel.search(
        searchKey,
        sources,
        precision: AppConfig().precisionSearch, // 精确搜索模式
      );

      if (!mounted) return;

      // 5. 搜索完成（如果 onSearchFinish 没有被触发时的兜底）
      if (_isSearching) {
        setState(() {
          _isSearching = false;
        });
      }
      // 注意：搜索历史已在搜索开始前保存（对应原项目 SearchActivity.kt Line 193）
    } catch (e) {
      debugPrint('搜索失败: $e');
      if (!mounted) return;
      setState(() {
        _isSearching = false;
      });
      AppToast.showMessage(I18nFmt.searchFailedArg('$e'));
    }
  }

  /// 搜索结束空结果提示对话框（对应原项目 searchFinishLiveData.observe Line 437-457）
  void _showEmptyResultDialog(
    String message, {
    required VoidCallback onConfirm,
  }) => _showEmptyResultDialogImpl(
    context: context,
    message: message,
    onConfirm: onConfirm,
  );
  Future<void> _saveSearchHistory(String keyword) async {
    try {
      // 检查是否已存在
      final existingKeyword = await appDb.searchKeywordDao.get(keyword);

      if (existingKeyword != null) {
        // 如果已存在，增加使用次数并更新最后使用时间
        // 对应原项目 SearchViewModel.saveSearchKey: it.usage += 1; it.lastUseTime = ...; appDb.searchKeywordDao.update(it)
        existingKeyword.incrementUsage();
        await appDb.searchKeywordDao.updateKeyword(keyword: existingKeyword);
      } else {
        // 如果不存在，创建新的搜索关键词
        final newKeyword = SearchKeyword(
          word: keyword,
          lastUseTime: DateTime.now().millisecondsSinceEpoch,
        );
        await appDb.searchKeywordDao.insertKeyword(keyword: newKeyword);
      }

      // 更新本地列表（最多保留 20 条）
      if (mounted) {
        setState(() {
          _searchHistory.remove(keyword); // 先移除旧的
          _searchHistory.insert(0, keyword); // 插入到最前面
          if (_searchHistory.length > 20) {
            _searchHistory = _searchHistory.take(20).toList();
          }
        });
      }
    } catch (e) {
      debugPrint('保存搜索历史失败: $e');
    }
  }

  void _clearHistory() => _clearHistoryImpl(context: context, state: this);

  /// 供分片文件触发重建（避免在 part 中直接调用受保护的 setState）
  void _requestRebuild() {
    if (mounted) setState(() {});
  }

  /// 删除单条搜索历史（对应原项目 HistoryKeyAdapter.onLongClick -> deleteHistory）
  Future<void> _deleteHistory(String keyword) async {
    try {
      await appDb.searchKeywordDao.deleteByWord(keyword);
      if (mounted) {
        setState(() {
          _searchHistory.remove(keyword);
        });
      }
    } catch (e) {
      debugPrint('删除搜索历史失败: $e');
    }
  }

  /// 搜索历史智能点击逻辑（对应原项目 SearchActivity.searchHistory Line 488-504）
  ///
  /// 逻辑：
  /// - 当前搜索框文字与关键字相同 → 直接搜索（setQuery(key, true)）
  /// - 书架无同名则搜索（setQuery(key, true)）
  /// - 书架有同名则仅填充不搜索（setQuery(key, false)）
  Future<void> _searchHistoryClick(String key) async {
    final currentQuery = _searchController.text.trim();
    _searchController.text = key;

    if (currentQuery == key) {
      // 当前搜索框文字与关键字相同，直接搜索
      unawaited(_performSearch(key));
    } else {
      // 检查书架中是否有同名书籍
      final books = await appDb.bookDao.findByName([key]);
      if (books.isEmpty) {
        // 书架无同名，直接搜索
        unawaited(_performSearch(key));
      } else {
        // 书架有同名，仅填充不搜索
        setState(() {
          _showHistory = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // 对齐原项目 searchView.applyTint(primaryTextColor) + menu.applyTint(primaryTextColor)
    // 工具栏图标统一使用 primaryTextColor
    final primaryTextColor = ColorUtils.getPrimaryTextColor(
      ColorUtils.isColorLight(Theme.of(context).primaryColor),
    );
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _searchController,
          focusNode: _searchFocusNode,
          decoration: InputDecoration(
            // 对应原项目 R.string.search_book_key = "搜索书名、作者"
            hintText: 'search_book_key'.getString(context),
            border: InputBorder.none,
            hintStyle: TextStyle(
              color: Theme.of(context).appBarTheme.foregroundColor
                  ?.withValues(alpha: 0.7),
            ),
          ),
          // 与 hint 同色系：TextField 不继承 AppBar 的 foregroundColor，
          // 不显式指定时正文用的是 onSurface，在主题色背景上对比度不对。
          // 保留 fallback：自定义主题可能没设 foregroundColor。
          style: TextStyle(
            color:
                Theme.of(context).appBarTheme.foregroundColor ??
                Theme.of(context).colorScheme.onSurface,
          ),
          onChanged: (value) {
            // 输入变化时实时过滤搜索历史和书架（对应原项目 upHistory Line 374-390）
            final keyword = value.trim();
            upHistory(keyword.isEmpty ? null : keyword);
            setState(() {
              _showHistory = true;
            });
          },
          onSubmitted: _performSearch,
        ),
        actions: [
          if (_searchController.text.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.clear),
              onPressed: () {
                _searchController.clear();
                final searchModel = ref.read(searchModelProvider.notifier);
                searchModel.cancel();
                setState(() {
                  _showHistory = true;
                  _searchResults.clear();
                  _allSearchResults.clear();
                  _bookshelfResults.clear(); // 清空书架搜索结果
                  _isSearching = false;
                  _isManualStopSearch = false;
                  _hasMore = true;
                });
              },
            ),
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
              unawaited(_performSearch(_searchController.text));
            },
          ),
          // 菜单（对应原项目 book_search.xml 菜单项 + onMenuOpened 动态分组）
          // 对齐原项目 menu.applyTint(primaryTextColor): 图标颜色使用 primaryTextColor
          PopupMenuButton<String>(
            iconColor: primaryTextColor,
            onSelected: (value) => _handleMenuAction(value),
            itemBuilder: (context) => [
              // 精准搜索开关（对应原项目 menu_precision_search, R.string.precision_search="精准搜索"）
              AccentCheckedPopupMenuItem<String>(
                value: 'precision_search',
                checked: AppConfig().precisionSearch,
                label: 'precision_search'.getString(context),
              ),
              // 标识读过的书籍开关（对应原项目 menu_show_read_record）
              AccentCheckedPopupMenuItem<String>(
                value: 'show_read_record',
                checked: AppConfig.instance.showSearchReadRecord,
                label: 'show_search_read_record'.getString(context),
              ),
              // 搜索结果过滤词（对应原项目 menu_search_result_filter）
              PopupMenuItem(
                value: 'search_result_filter',
                child: Text('search_result_filter'.getString(context)),
              ),
              // 书源管理（对应原项目 menu_source_manage, R.string.book_source_manage="书源管理"）
              PopupMenuItem(
                value: 'source_manage',
                child: Text('book_source_manage'.getString(context)),
              ),
              // 多分组/书源（对应原项目 menu_search_scope, R.string.groups_or_source="多分组/书源"）
              PopupMenuItem(
                value: 'search_scope',
                child: Text('groups_or_source'.getString(context)),
              ),
              // 动态分组选项（对应原项目 onMenuOpened Line 116-154）
              ..._buildGroupMenuItems(),
              // 日志（对应原项目 menu_log，orderInCategory=9999）
              PopupMenuItem(
                value: 'log',
                child: Text('log'.getString(context)),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // 进度条 + 已搜索/总书源数（对应原项目 refreshProgressBar + tvSearchProgress
          // "$searched/$total"；模型层的 searchedSourceCount/totalSourceCount 此前
          // 一直没有 UI 出口）
          if (_isSearching) const _SearchProgressRow(),

          // 内容区域
          Expanded(
            child: _showHistory ? _buildHistoryView() : _buildSearchResults(),
          ),
        ],
      ),
      floatingActionButton: _isSearching
          ? FloatingActionButton.small(
              onPressed: () {
                // 停止搜索（对应原项目 SearchViewModel.stop）
                _isManualStopSearch = true;
                final searchModel = ref.read(searchModelProvider.notifier);
                searchModel.pause();
                setState(() {
                  _isSearching = false;
                });
              },
              // 对应原项目 activity_book_search.xml: fabSize=mini, backgroundTintList=accentColor
              backgroundColor: Color(ThemeConfig.getAccentColor()),
              child: const Icon(Icons.stop),
            )
          : (_searchResults.isNotEmpty &&
                !_showHistory &&
                _searchController.text.trim().isNotEmpty)
          ? FloatingActionButton.small(
              onPressed: () {
                // 继续搜索（对应原项目 SearchViewModel.resume / viewModel.search("")）
                _isManualStopSearch = false;
                final searchModel = ref.read(searchModelProvider.notifier);
                if (searchModel.isManualStop) {
                  // 暂停后恢复：从暂停位置继续搜索
                  searchModel.resume();
                  setState(() {
                    _isSearching = true;
                  });
                } else if (_hasMore) {
                  // 搜索完成后继续下一页（对应原项目 viewModel.search("")）
                  unawaited(_performSearch(''));
                }
              },
              // 对应原项目 activity_book_search.xml: fabSize=mini, backgroundTintList=accentColor
              backgroundColor: Color(ThemeConfig.getAccentColor()),
              child: const Icon(Icons.play_arrow),
            )
          : null,
    );
  }

  /// 处理菜单操作（对应原项目 SearchActivity.onOptionsItemSelected）
  void _handleMenuAction(String action) {
    switch (action) {
      case 'precision_search':
        AppConfig().precisionSearch = !AppConfig().precisionSearch;
        // 对应原项目 setQuery(it, true)：切换精确搜索后自动重新搜索
        final query = _searchController.text.trim();
        if (query.isNotEmpty) {
          unawaited(_performSearch(query));
        }
        setState(() {});
        break;
      case 'show_read_record':
        // 标识读过的书籍开关（对应原项目 menu_show_read_record ->
        // AppConfig.showSearchReadRecord 取反）
        AppConfig.instance.showSearchReadRecord =
            !AppConfig.instance.showSearchReadRecord;
        setState(() {});
        break;
      case 'search_result_filter':
        // 编辑屏蔽词并立即对当前列表重放（对应原项目 menu_search_result_filter）
        unawaited(_showSearchResultFilterDialogImpl(state: this));
        break;
      case 'source_manage':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const BookSourceManageScreen()),
        );
        break;
      case 'search_scope':
        _showSearchScopeDialog();
        break;
      case 'all_source':
        // 全部书源（对应原项目 R.id.menu_1）
        _searchScope.update('');
        setState(() {});
        break;
      case 'log':
        // 日志（对应原项目 menu_log -> AppLogDialog）
        unawaited(
          showDialog(
            context: context,
            builder: (context) => const AppLogDialog(),
          ),
        );
        break;
      default:
        // 动态分组菜单项处理（对应原项目 onCompatOptionsItemSelected else 分支）
        if (action.startsWith('group_remove:')) {
          // 已选中的分组，点击移除（对应原项目 menu_group_1）
          final groupName = action.substring('group_remove:'.length);
          _searchScope.remove(groupName);
          setState(() {});
        } else if (action.startsWith('group_add:')) {
          // 未选中的分组，点击选择（对应原项目 menu_group_2）
          final groupName = action.substring('group_add:'.length);
          _searchScope.update(groupName);
          setState(() {});
        }
    }
  }

  /// 构建动态分组菜单项（对应原项目 SearchActivity.onMenuOpened Line 116-154）
  ///
  /// Android 原项目使用两个菜单组：
  /// - menu_group_1：已选中的分组（可多选，点击取消选中即移除）
  /// - menu_group_2：未选中的分组 + "全部书源"（单选，点击选中即替换当前范围）
  List<PopupMenuEntry<String>> _buildGroupMenuItems() {
    final items = <PopupMenuEntry<String>>[];

    // 上游 SearchActivity.onMenuOpened:130-166：保存的范围指向已删除的
    // 分组/书源时自动回退到「全部书源」，避免继续用失效范围搜索。
    final currentNames = _searchScope.displayNames;
    if (currentNames.isNotEmpty &&
        !currentNames.any((name) => _groups.contains(name)) &&
        !_searchScope.isSource()) {
      _searchScope.update('');
    }

    final searchScopeNames = _searchScope.displayNames;

    // menu_group_1：已选中的分组（对应原项目 onMenuOpened Line 122-127）
    // 如果 searchScope 是书源类型，添加书源名称到已选中列表
    if (_searchScope.isSource()) {
      items.add(
        AccentCheckedPopupMenuItem<String>(
          value: 'group_remove:${searchScopeNames.first}',
          checked: true,
          label: searchScopeNames.first,
        ),
      );
    }

    // menu_group_2："全部书源" + 未选中的分组（对应原项目 onMenuOpened Line 128-145）
    // "全部书源"（对应原项目 R.id.menu_1）
    items.add(
      AccentCheckedPopupMenuItem<String>(
        value: 'all_source',
        checked: searchScopeNames.isEmpty,
        label: 'all_source'.getString(context),
      ),
    );

    // 遍历所有分组，添加到对应菜单组
    for (final group in _groups) {
      if (searchScopeNames.contains(group)) {
        // 已选中的分组 → menu_group_1（点击可移除）
        items.add(
          AccentCheckedPopupMenuItem<String>(
            value: 'group_remove:$group',
            checked: true,
            label: group,
          ),
        );
      } else {
        // 未选中的分组 → menu_group_2（点击可选中，替换当前范围）
        items.add(
          AccentCheckedPopupMenuItem<String>(
            value: 'group_add:$group',
            checked: false,
            label: group,
          ),
        );
      }
    }

    return items;
  }

  /// 显示搜索范围对话框（对应原项目 alertSearchScope）
  void _showSearchScopeDialog() {
    unawaited(
      showDialog(
        context: context,
        builder: (context) => SearchScopeDialog(
          currentScope: _searchScope,
          onConfirm: (scope) {
            // 用户主动选择的范围要持久化（对应上游 onSearchScopeOk
            // -> searchScope.update(scope.toString())）
            _searchScope.update(scope.toString());
            setState(() {});
          },
        ),
      ),
    );
  }

  Widget _buildHistoryView() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // 书架搜索结果（对应原项目 rvBookshelfSearch Line 379-388）
        if (_bookshelfResults.isNotEmpty) ...[
          Text(
            'bookshelf'.getString(context),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _bookshelfResults.map((book) {
              return ActionChip(
                label: Text('${book.name} - ${book.author}'),
                onPressed: () {
                  // 点击书架中的书籍，跳转到书籍详情（对应原项目 showBookInfo Line 481-483）
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => BookInfoActivity(
                        bookUrl: book.bookUrl,
                        name: book.name,
                        author: book.author,
                      ),
                    ),
                  );
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
        ],

        // 搜索历史标题；显示开关固定放在历史区域最右侧
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'searchHistory'.getString(context),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            Row(
              children: [
                TextButton(
                  onPressed: _clearHistory,
                  child: Text('clear'.getString(context)),
                ),
                HistoryToggle(
                  value: AppConfig.instance.showSearchHistory,
                  onChanged: (value) {
                    AppConfig.instance.showSearchHistory = value;
                    setState(() {});
                  },
                ),
              ],
            ),
          ],
        ),

        if (!AppConfig.instance.showSearchHistory)
          const SizedBox.shrink()
        else ...[
          const SizedBox(height: 8),

          // 历史记录列表（对应原项目 HistoryKeyAdapter，支持长按单条删除）
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _searchHistory.map((keyword) {
              // 用 GestureDetector 而非 InkWell：只有它提供 onLongPressStart，
              // 能拿到长按位置用于播放动画；点击反馈由 ActionChip 自身提供。
              return GestureDetector(
                onLongPressStart: (details) {
                  // 长按先播放爆炸动画，再删除该条
                  //（对应原项目 HistoryKeyAdapter L42-47：
                  //  explosionField.explode(this, true) -> callBack.deleteHistory(it)）
                  ExplosionField().explode(context, details.globalPosition);
                  unawaited(_deleteHistory(keyword));
                },
                child: ActionChip(
                  label: Text(keyword),
                  onPressed: () {
                    unawaited(_searchHistoryClick(keyword));
                  },
                ),
              );
            }).toList(),
          ),

          if (_searchHistory.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: Text(
                  'no_search_history'.getString(context),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface
                        .withValues(alpha: 0.5),
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildSearchResults() {
    if (_searchResults.isEmpty && !_isSearching) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off,
              size: 80,
              // 对齐原项目 accent 色系（规范铁律: accent 类组件用 ThemeConfig.getAccentColor()）
              color: Color(ThemeConfig.getAccentColor()).withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              'no_book_found'.getString(context),
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: Theme.of(context).colorScheme.onSurface
                    .withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      itemCount: _searchResults.length,
      itemBuilder: (context, index) {
        final book = _searchResults[index];
        // RepaintBoundary 隔离 item 渲染，对齐原项目 RecyclerView ViewHolder
        return RepaintBoundary(child: _buildSearchResultItem(book));
      },
    );
  }

  Widget _buildSearchResultItem(SearchBook book) {
    // 使用 origins.length 显示源数量（对应原项目 SearchAdapter 中的源数量显示）
    final sourceCount = book.origins.length;
    // 检查是否已在书架（对应原项目 SearchViewModel.isInBookShelf）
    final isInBookshelf = _isInBookshelf(book);
    // 不在书架但有阅读记录时显示橙点（对应原项目 SearchAdapter.upIndicator：
    // ivReadRecord.isVisible = !isInBookshelf && hasReadRecord）
    final hasReadRecord = !isInBookshelf && _hasReadRecord(book);
    // 获取分类标签列表（对应原项目 BaseBook.getKindList()，字数+类型合并为标签）
    final kindList = book.getKindList();

    return InkWell(
      onTap: () {
        // 点击搜索结果直接进入书籍详情页（对应原项目 SearchAdapter 点击行为）
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => BookInfoActivity(
              bookUrl: book.bookUrl,
              name: book.name,
              author: book.author,
            ),
          ),
        );
      },
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 封面（对应原项目 CoverImageView 80x110dp）
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: SizedBox(
                    width: 80,
                    height: 110,
                    child: book.coverUrl != null && book.coverUrl!.isNotEmpty
                        ? Image.network(
                            book.coverUrl!,
                            cacheWidth: 160,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return ColoredBox(
                                color: Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerHighest,
                                child: Icon(
                                  Icons.book,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                              );
                            },
                          )
                        : ColoredBox(
                            color: Theme.of(context)
                                .colorScheme
                                .surfaceContainerHighest,
                            child: Icon(
                              Icons.book,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                  ),
                ),

                const SizedBox(width: 12),

                // 信息（对应原项目 SearchAdapter bind 中的文字区域）
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 书名 + 书架标记（对应原项目 tv_name + CircleImageView 绿色小圆点）
                      Row(
                        children: [
                          // 书架标记（对应原项目 8x8dp 小圆点，在书名左侧）
                          // 对齐 accent 色系（规范铁律）
                          if (isInBookshelf) ...[
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: Color(ThemeConfig.getAccentColor()),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(width: 4),
                          ],
                          // 读过标记（对应原项目 ivReadRecord 橙点，仅在未入架时显示）
                          if (hasReadRecord) ...[
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                // 对应原项目 @color/md_orange_A400
                                color: Colors.orange.shade600,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(width: 4),
                          ],
                          Expanded(
                            child: Text(
                              book.name,
                              style: const TextStyle(fontSize: 16),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 4),

                      // 作者（对应原项目 tv_author，格式化字符串 R.string.author_show）
                      Text(
                        'author_show'.getStringFormat(context, [book.author]),
                        style: TextStyle(
                          fontSize: 13,
                          color: Theme.of(context).colorScheme.onSurface
                              .withValues(alpha: 0.7),
                        ),
                      ),

                      // 分类标签栏（对应原项目 LabelsBar ll_kind，使用 getKindList() 多标签）
                      // LabelsBar 子项为 AccentBgTextView, 背景用 accentColor（规范铁律）
                      if (kindList.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Wrap(
                          spacing: 4,
                          runSpacing: 2,
                          children: kindList.map((kind) {
                            final accentColor = Color(
                              ThemeConfig.getAccentColor(),
                            );
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: accentColor,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                kind,
                                style: TextStyle(
                                  fontSize: 11,
                                  // 对应 AccentBgTextView 文字色: 根据 accentColor 亮度计算
                                  color: ColorUtils.getSecondaryTextColor(
                                    ColorUtils.isColorLight(accentColor),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],

                      const SizedBox(height: 2),

                      // 最新章节（对应原项目 tv_lasted，格式化字符串 R.string.lasted_show）
                      if (book.latestChapterTitle != null)
                        Text(
                          'lasted_show'.getStringFormat(context, [book.latestChapterTitle!]),
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context).colorScheme.onSurface
                                .withValues(alpha: 0.6),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),

                      const SizedBox(height: 2),

                      // 简介（对应原项目 tv_introduce，SearchAdapter.kt:89 trimIntro(context) 处理）
                      if (book.intro != null && book.intro!.isNotEmpty)
                        Text(
                          // 对应原项目 SearchAdapter.kt:89 tvIntroduce.text = searchBook.trimIntro(context)
                          book.trimIntro(),
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context).colorScheme.onSurface
                                .withValues(alpha: 0.6),
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // 源数量徽章（对应原项目 BadgeView bv_originCount，在整个 item 右上角）
          // item_search.xml:36-43 constraintRight_toRightOf=parent + constraintTop_toTopOf=parent
          if (sourceCount > 1)
            Positioned(
              top: 8,
              right: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  // BadgeView 默认背景为 accentColor（规范铁律）
                  color: Color(ThemeConfig.getAccentColor()),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$sourceCount',
                  style: TextStyle(
                    fontSize: 10,
                    // 对齐原项目 BadgeView: isColorLight(bgColor) ? BLACK : WHITE
                    // 浅色 accentColor 时使用黑色文字，避免白字看不清
                    color:
                        ColorUtils.isColorLight(
                          Color(ThemeConfig.getAccentColor()),
                        )
                        ? Colors.black
                        : Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// 检查搜索结果是否已在书架（对应原项目 SearchViewModel.isInBookShelf）
  bool _isInBookshelf(SearchBook book) {
    final name = book.name;
    final author = book.author;
    final bookUrl = book.bookUrl;
    final key = author.isNotEmpty ? '$name-$author' : name;
    return _bookshelfKeys.contains(key) || _bookshelfKeys.contains(bookUrl);
  }

  @override
  void dispose() {
    // 移除生命周期观察者
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    _searchFocusNode.dispose();
    _scrollController.dispose();
    unawaited(_historySubscription?.cancel());
    unawaited(_bookshelfSubscription?.cancel());
    unawaited(_bookshelfKeysSubscription?.cancel());
    unawaited(_groupsSubscription?.cancel());
    super.dispose();
  }
}
