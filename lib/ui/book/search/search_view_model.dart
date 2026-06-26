import 'dart:async';
import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/search_book.dart';
import 'package:legado_flutter/data/entities/search_keyword.dart';
import 'package:legado_flutter/models/web_book/search_model.dart'; // SearchModelNotifier, searchModelProvider
import 'package:legado_flutter/helpers/config/app_config.dart'; // AppConfig
import 'package:legado_flutter/constants/app_log.dart'; // AppLog
import 'search_scope.dart'; // SearchScope

/// 书籍搜索状态
class SearchState {
  final List<SearchBook> searchResults;
  final List<SearchKeyword> searchHistory;
  final bool isSearching;
  final bool hasMore;
  final String? error;
  final String searchKey;
  final Set<String> bookshelf; // 已在书架的书籍标识

  const SearchState({
    this.searchResults = const [],
    this.searchHistory = const [],
    this.isSearching = false,
    this.hasMore = true,
    this.error,
    this.searchKey = '',
    this.bookshelf = const {},
  });

  SearchState copyWith({
    List<SearchBook>? searchResults,
    List<SearchKeyword>? searchHistory,
    bool? isSearching,
    bool? hasMore,
    String? error,
    String? searchKey,
    Set<String>? bookshelf,
  }) {
    return SearchState(
      searchResults: searchResults ?? this.searchResults,
      searchHistory: searchHistory ?? this.searchHistory,
      isSearching: isSearching ?? this.isSearching,
      hasMore: hasMore ?? this.hasMore,
      error: error,
      searchKey: searchKey ?? this.searchKey,
      bookshelf: bookshelf ?? this.bookshelf,
    );
  }

  /// 检查书籍是否已在书架（对应原项目 isInBookShelf Line 87-93）
  bool isInBookShelf(SearchBook book) {
    final name = book.name;
    final author = book.author;
    final bookUrl = book.bookUrl;
    final key = author.isNotEmpty ? '$name-$author' : name;
    return bookshelf.contains(key) || bookshelf.contains(bookUrl);
  }
}

/// 书籍搜索 Notifier（对应原项目 SearchViewModel）
class SearchViewModel extends StateNotifier<SearchState> {
  final _searchKeywordDao = appDb.searchKeywordDao;
  final _bookDao = appDb.bookDao;
  final SearchModelNotifier _searchModel;
  SearchScope? _searchScope;

  /// 搜索会话标识（对应原项目 searchID Line 34）
  /// 用于标识搜索会话，取消旧搜索
  int _searchId = 0;

  /// 防抖 Timer（对应原项目 `ConflateLiveData<List<SearchBook>>`(1000) Line 28）
  /// 搜索结果延迟 1000ms 后再通知 UI
  Timer? _debounceTimer;

  /// 待通知的搜索结果（防抖期间缓存的最新结果）
  List<SearchBook> _pendingResults = [];

  SearchScope get searchScope => _searchScope!;

  SearchViewModel(this._searchModel) : super(const SearchState()) {
    _searchScope = SearchScope(AppConfig().searchScope);
    _loadBookshelf();
    _loadSearchHistory();
  }

  @override
  void dispose() {
    // 对应原项目 onCleared Line 157-160: searchModel.close()
    _debounceTimer?.cancel();
    _searchModel.close();
    super.dispose();
  }

  /// 更新搜索范围（对应原项目 SearchActivity.receiptIntent Line 329-331）
  void updateSearchScope(String? scope) {
    if (scope != null && scope.isNotEmpty) {
      _searchScope?.update(scope, postValue: false);
    }
  }

  /// 加载书架数据（对应原项目 Line 64-85）
  Future<void> _loadBookshelf() async {
    try {
      final books = await _bookDao.all;
      final bookshelf = <String>{};

      for (final book in books) {
        // 过滤掉不在书架上的书籍（对应原项目 Line 70）
        if (!book.isNotShelf) {
          final name = book.name;
          final author = book.author;
          final bookUrl = book.bookUrl;

          if (author.isNotEmpty) {
            bookshelf.add('$name-$author');
          }
          bookshelf.add(name);
          bookshelf.add(bookUrl);
        }
      }

      state = state.copyWith(bookshelf: bookshelf);
    } catch (e) {
      AppLog().put('Search: 加载书架数据失败', error: e);
    }
  }

  /// 加载搜索历史（对应原项目 saveSearchKey/clearHistory）
  Future<void> _loadSearchHistory() async {
    try {
      final keywords = await _searchKeywordDao.flowByUsage().first;
      state = state.copyWith(searchHistory: keywords);
    } catch (e) {
      AppLog().put('Search: 加载搜索历史失败', error: e);
    }
  }

  /// 开始搜索（对应原项目 search Line 98-112）
  Future<void> search(String key) async {
    if (key.isEmpty) return;

    // 对应原项目 Line 101-102: searchModel.cancelSearch() + searchID 递增
    _searchModel.cancel();
    _searchId++;
    final currentSearchId = _searchId;

    // 取消待执行的防抖 Timer（对应原项目 ConflateLiveData 重置）
    _debounceTimer?.cancel();
    _pendingResults = [];

    state = state.copyWith(
      searchKey: key,
      searchResults: [],
      isSearching: true,
      hasMore: true,
      error: null,
    );

    // 设置搜索回调（对应原项目 SearchModel.CallBack Line 35-62）
    // 在回调中检查 searchID，确保只处理当前搜索会话的结果
    _searchModel.onSearchStart = () {
      if (currentSearchId != _searchId) return;
      state = state.copyWith(isSearching: true);
    };
    _searchModel.onSearchSuccess = (books) {
      if (currentSearchId != _searchId) return;
      _scheduleDebounce(books);
    };
    _searchModel.onSearchFinish = (isEmpty, hasMore) {
      if (currentSearchId != _searchId) return;
      _debounceTimer?.cancel();
      // 搜索完成时立即刷新结果（对应原项目 ConflateLiveData 最终通知）
      state = state.copyWith(
        searchResults: _searchModel.state.results,
        isSearching: false,
        hasMore: hasMore,
      );
    };
    _searchModel.onSearchCancel = (exception) {
      if (currentSearchId != _searchId) return;
      _debounceTimer?.cancel();
      state = state.copyWith(isSearching: false);
    };

    try {
      // 获取搜索范围对应的书源列表（对应原项目 Line 110）
      final sources = await searchScope.getBookSourceParts();

      if (sources.isEmpty) {
        if (currentSearchId != _searchId) return;
        state = state.copyWith(isSearching: false, error: '没有可用的书源');
        return;
      }

      // 调用 SearchModelNotifier 进行搜索（对应原项目 Line 110）
      await _searchModel.search(
        key,
        sources,
        page: 1,
        precision: AppConfig().precisionSearch, // 精确搜索模式
      );

      // 检查是否为当前搜索会话（对应原项目 searchID 检查）
      if (currentSearchId != _searchId) return;

      // 保存搜索关键字
      await _saveSearchKey(key);
    } catch (e) {
      if (currentSearchId != _searchId) return;
      state = state.copyWith(isSearching: false, error: '搜索失败: $e');
      AppLog().put('Search: 搜索失败\n${e.toString()}', error: e);
    }
  }

  /// 防抖通知 UI（对应原项目 `ConflateLiveData<List<SearchBook>>`(1000) Line 28）
  /// 搜索结果延迟 1000ms 后再通知 UI。如果在此期间有新结果，取消旧 Timer。
  void _scheduleDebounce(List<SearchBook> books) {
    _pendingResults = books;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 1000), () {
      state = state.copyWith(searchResults: _pendingResults);
    });
  }

  /// 停止搜索（对应原项目 stop Line 117-119）
  void stop() {
    _searchModel.cancel(); // 调用 SearchModelNotifier.cancel()
    state = state.copyWith(isSearching: false);
  }

  /// 暂停搜索（对应原项目 pause Line 121-123）
  void pause() {
    _searchModel.pause(); // 调用 SearchModelNotifier.pause()
  }

  /// 恢复搜索（对应原项目 resume Line 125-127）
  void resume() {
    _searchModel.resume(); // 调用 SearchModelNotifier.resume()
  }

  /// 保存搜索关键字（对应原项目 saveSearchKey Line 132-140）
  Future<void> _saveSearchKey(String key) async {
    try {
      final existingKeyword = await _searchKeywordDao.get(key);

      if (existingKeyword != null) {
        // 更新使用次数和时间
        existingKeyword.usage += 1;
        existingKeyword.lastUseTime = DateTime.now().millisecondsSinceEpoch;
        await _searchKeywordDao.insertKeyword(
          keyword: existingKeyword,
        ); // 使用 insert 代替 update
      } else {
        // 插入新关键字
        await _searchKeywordDao.insertKeyword(
          keyword: SearchKeyword(word: key, usage: 1),
        );
      }

      // 重新加载搜索历史
      await _loadSearchHistory();
    } catch (e) {
      // 保存搜索关键字失败
    }
  }

  /// 清除搜索历史（对应原项目 clearHistory Line 145-149）
  Future<void> clearHistory() async {
    try {
      await _searchKeywordDao.deleteAll();
      state = state.copyWith(searchHistory: []);
    } catch (e) {
      AppLog().put('Search: 清除搜索历史失败', error: e);
    }
  }

  /// 删除单个搜索历史（对应原项目 deleteHistory Line 151-155）
  Future<void> deleteHistory(SearchKeyword keyword) async {
    try {
      await _searchKeywordDao.deleteKeyword(keyword: keyword);
      await _loadSearchHistory();
    } catch (e) {
      // 删除搜索历史失败
    }
  }
}

/// Provider
final searchProvider =
    StateNotifierProvider.family<
      SearchViewModel,
      SearchState,
      SearchModelNotifier
    >((ref, searchModel) => SearchViewModel(searchModel));
