/// 书架 ViewModel - 对应原 Android 项目的 BookshelfViewModel.kt
///
/// 负责管理书架上的书籍列表，包括加载、添加、删除、更新等操作
library;

import 'package:legava/generated/i18n_keys.dart';

import 'dart:io'; // File
import 'dart:async'; // StreamSubscription

import 'package:async/async.dart'; // CancelableOperation
import 'package:path_provider/path_provider.dart'; // getApplicationDocumentsDirectory
import 'package:legava/helpers/http/unified_http.dart';
import 'package:legava/data/repository/book_repository.dart';
import 'package:legava/data/repository/book_source_repository.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/bookshelf_book.dart';
import 'package:legava/data/entities/book_source.dart'; // BookSource
import 'package:legava/utils/java_regex.dart'; // JavaRegex（Java 内联标志兼容层）
import 'package:legava/utils/string_extensions.dart'; // cnCompare
import 'package:legava/utils/json_extensions.dart'; // JsonExtensions.decodeInIsolate
// BookSourcePart
import 'package:legava/view_models/web_book.dart'; // WebBook.preciseSearchAwait, WebBook.getBookInfoAwait, WebBook.getChapterListAwait
import 'package:legava/helpers/book/book_help.dart';
import 'package:legava/constants/book_type.dart';
import 'package:legava/services/book_list_import_coordinator.dart';
import 'package:legava/helpers/config/app_config.dart'; // AppConfig.threadCount
import 'package:legava/utils/network_utils.dart'; // NetworkUtils.getBaseUrl
import 'package:legava/constants/event_bus.dart'; // EventBus
import 'package:legava/data/repository/repository_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'bookshelf_view_model.g.dart';

/// 书架状态
class BookshelfState {
  final List<BookshelfBook> books;
  final bool isLoading;
  final String? error;
  final int addBookProgress; // -1 表示未在进行中，>=0 表示进度
  final int groupId; // 当前分组 ID
  final int bookSort; // 排序方式（对应 AppConfig.bookshelfSort）
  final bool sortAscending; // 排序方向
  final Set<String> missingFileUrls; // 本地书籍文件缺失的 bookUrl 集合

  const BookshelfState({
    this.books = const [],
    this.isLoading = false,
    this.error,
    this.addBookProgress = -1,
    this.groupId = -1, // 默认 -1 = 全部
    this.bookSort = 0,
    this.sortAscending = false,
    this.missingFileUrls = const {},
  });

  BookshelfState copyWith({
    List<BookshelfBook>? books,
    bool? isLoading,
    String? error,
    int? addBookProgress,
    int? groupId,
    int? bookSort,
    bool? sortAscending,
    Set<String>? missingFileUrls,
  }) {
    return BookshelfState(
      books: books ?? this.books,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      addBookProgress: addBookProgress ?? this.addBookProgress,
      groupId: groupId ?? this.groupId,
      bookSort: bookSort ?? this.bookSort,
      sortAscending: sortAscending ?? this.sortAscending,
      missingFileUrls: missingFileUrls ?? this.missingFileUrls,
    );
  }
}

/// 书架 ViewModel（对应原项目 BookshelfViewModel）
@Riverpod(keepAlive: true)
class BookshelfViewModel extends _$BookshelfViewModel {
  @override
  BookshelfState build() {
    // 原 dispose()：Notifier 无 dispose 可覆写，改为注册销毁回调
    ref.onDispose(() {
      unawaited(_bookStreamSubscription?.cancel());
    });
    return const BookshelfState();
  }

  /// 书籍仓储
  BookRepository get _books => ref.read(bookRepositoryProvider);

  /// 书源仓储
  BookSourceRepository get _sources => ref.read(bookSourceRepositoryProvider);

  CancelableOperation<int>? addBookJob;

  bool _isLoadingBooks = false;
  bool _needsReload = false;

  /// 数据库实时监听订阅（对应原项目 BookDao.flowByGroup 的 Flowable 订阅）
  StreamSubscription<List<BookshelfBook>>? _bookStreamSubscription;

  /// 本地文件存在性检查的代次；新流到达时忽略旧检查的迟到结果。
  int _fileCheckGeneration = 0;

  /// 启动数据库实时监听（对应原项目 BookDao.flowByGroup 的 Flowable 订阅）
  /// 当数据库中书籍数据变化时自动刷新书架列表
  void startListening() {
    unawaited(_bookStreamSubscription?.cancel());
    final groupId = state.groupId;
    // 一律走 watchByGroup：内部是 `flowByGroup`，会过滤掉 `notShelf`
    //（未加入书架、仅临时阅读的书籍）。
    // 之前 groupId == -1（全部）直接 `watchAll()` → `flowAll()` 没有这层过滤，
    // 于是「发现页点开阅读但没加入书架」的书会出现在书架里，
    // 直到下次启动 `deleteNotShelfBook()` 清掉临时书籍才消失。
    // 精简查询只读书架展示字段；分组过滤由 UI 层按 group/type 完成，
    // 避免每次切换分组都重新订阅流式查询。
    final stream = _books.watchBookshelfBooks();
    _bookStreamSubscription = stream.listen((books) async {
      // 获取排序方式（优先使用分组自定义排序，否则使用全局排序）
      final bookSort = await AppConfig.instance.getBookSortByGroupId(groupId);
      final sortedBooks = _sortBooks(books, bookSort, state.sortAscending);
      state = state.copyWith(
        books: sortedBooks,
        isLoading: false,
        bookSort: bookSort,
      );
      // 异步检查本地书籍文件存在性（不阻塞 UI）
      unawaited(_checkLocalBookFiles(sortedBooks));
    });
  }

  /// 停止数据库实时监听
  void stopListening() {
    unawaited(_bookStreamSubscription?.cancel());
    _bookStreamSubscription = null;
  }

  /// 检查本地书籍文件存在性（异步，不阻塞 UI）
  ///
  /// 原项目书架不检查文件存在性，仅在打开阅读时检查。
  /// Flutter 优化：书架加载后异步检查本地书籍文件，在书架标识缺失书籍，
  /// 让用户在打开前就能发现文件丢失问题。
  Future<void> _checkLocalBookFiles(List<BookshelfBook> books) async {
    final generation = ++_fileCheckGeneration;
    final localBooks = books.where((b) => b.isLocal).toList();
    if (localBooks.isEmpty) {
      if (state.missingFileUrls.isNotEmpty) {
        state = state.copyWith(missingFileUrls: {});
      }
      return;
    }

    // 同步磁盘访问会对每本书阻塞 UI；书架书多时改用异步检查。
    final existence = await Future.wait<bool>(
      localBooks.map((book) async {
        try {
          return await File(book.bookUrl).exists();
        } catch (_) {
          return false;
        }
      }),
    );
    // 新一次书架流已经到达，旧检查结果不再代表当前列表。
    if (generation != _fileCheckGeneration) return;

    final missing = <String>{};
    for (var i = 0; i < localBooks.length; i++) {
      if (!existence[i]) missing.add(localBooks[i].bookUrl);
    }
    // 仅在缺失集合变化时更新状态，避免不必要的重建
    if (missing.length != state.missingFileUrls.length ||
        !missing.containsAll(state.missingFileUrls)) {
      state = state.copyWith(missingFileUrls: missing);
    }
  }

  /// 设置分组 ID（对应原项目切换分组时更新数据）
  void setGroupId(int groupId) {
    state = state.copyWith(groupId: groupId);
    // 切换分组时重新启动监听
    startListening();
  }

  /// 设置排序方式（对应原项目 upSort）
  void setBookSort(int bookSort) {
    state = state.copyWith(bookSort: bookSort);
    // 排序方式变化时重新加载
    unawaited(loadBooks());
  }

  /// 切换排序方向
  void toggleSortAscending() {
    state = state.copyWith(sortAscending: !state.sortAscending);
    unawaited(loadBooks());
  }

  /// 对书籍列表排序（对应原项目 BooksFragment.upRecyclerData() 排序逻辑）
  ///
  /// 排序方式：
  /// 0 - 按 durChapterTime 降序（最近阅读，默认）
  /// 1 - 按 latestChapterTime 降序（更新时间）
  /// 2 - 按 name 排序（书名，升序）
  /// 3 - 按 order 升序（手动排序）
  /// 4 - 综合排序（降序）
  /// 5 - 按作者排序（升序）
  List<BookshelfBook> _sortBooks(
    List<BookshelfBook> books,
    int bookSort,
    bool ascending,
  ) {
    final sortedBooks = List<BookshelfBook>.from(books);

    switch (bookSort) {
      case 0: // 最近阅读（按 durChapterTime 降序）
        sortedBooks.sort(
          (a, b) => b.durChapterTime.compareTo(a.durChapterTime),
        );
        break;
      case 1: // 更新时间（按 latestChapterTime 降序）
        sortedBooks.sort(
          (a, b) => b.latestChapterTime.compareTo(a.latestChapterTime),
        );
        break;
      case 2: // 书名（按 name 中文拼音排序升序，对应原项目 Collator.getInstance(Locale.CHINA).compare）
        sortedBooks.sort((a, b) => a.name.cnCompare(b.name));
        break;
      case 3: // 手动排序（按 order 升序）
        sortedBooks.sort((a, b) => a.order.compareTo(b.order));
        break;
      case 4: // 综合排序（按 max(durChapterTime, latestChapterTime) 降序）
        sortedBooks.sort((a, b) {
          final aTime = a.durChapterTime > a.latestChapterTime
              ? a.durChapterTime
              : a.latestChapterTime;
          final bTime = b.durChapterTime > b.latestChapterTime
              ? b.durChapterTime
              : b.latestChapterTime;
          return bTime.compareTo(aTime);
        });
        break;
      case 5: // 按作者排序（升序，对应原项目 cnCompare）
        sortedBooks.sort((a, b) => a.author.cnCompare(b.author));
        break;
      default:
        sortedBooks.sort(
          (a, b) => b.durChapterTime.compareTo(a.durChapterTime),
        );
    }

    // ascending 为 true 时反转排序方向（对应原项目排序方向切换）
    if (ascending) {
      return sortedBooks.reversed.toList();
    }
    return sortedBooks;
  }

  Future<void> loadBooks() async {
    if (_isLoadingBooks) {
      _needsReload = true;
      return;
    }
    _isLoadingBooks = true;
    state = state.copyWith(isLoading: true);
    try {
      // 根据分组获取书籍（使用一次性查询，避免 Stream.first 可能的卡死问题）
      final groupId = state.groupId;
      final books = await _books.getBookshelfBooks();

      // 获取排序方式（优先使用分组自定义排序，否则使用全局排序）
      final bookSort = await AppConfig.instance.getBookSortByGroupId(groupId);

      // 排序
      final sortedBooks = _sortBooks(books, bookSort, state.sortAscending);

      state = state.copyWith(
        books: sortedBooks,
        isLoading: false,
        bookSort: bookSort,
      );

      // 异步检查本地书籍文件存在性（不阻塞 UI）
      unawaited(_checkLocalBookFiles(sortedBooks));
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: I18nFmt.loadBookFailed(e),
      );
    } finally {
      _isLoadingBooks = false;
      if (_needsReload) {
        _needsReload = false;
        await loadBooks();
      }
    }
  }

  /// 添加书籍（对应原项目 BookDao.insert）
  Future<void> addBook(Book book) async {
    try {
      await _books.insert(book);
      // watch 流会自动刷新书架，无需手动触发 EventBus
    } catch (e) {
      state = state.copyWith(error: I18nFmt.addBookFailedArg(e));
    }
  }

  /// 删除书籍（对应原项目 BookDao.delete）
  Future<void> deleteBook(Book book) async {
    try {
      // 书籍与章节必须一起删除，级联由 Repository 保证（drift 无外键约束）
      await _books.removeFromShelf(book);
      if (book.isLocal) {
        await BookHelp.clearCacheByBook(book);
      }
      // 不需要手动调用 loadBooks()，startListening() 的数据库 Stream 会自动刷新
      postEvent(EventBus.upBookShelf);
    } catch (e) {
      state = state.copyWith(error: I18nFmt.deleteBookFailedArg(e));
    }
  }

  /// 更新书籍（对应原项目 BookDao.update）
  Future<void> updateBook(Book book) async {
    try {
      await _books.update(book);
      // 不需要手动调用 loadBooks()，startListening() 的数据库 Stream 会自动刷新
      postEvent(EventBus.upBookShelf); // 发出刷新事件
    } catch (e) {
      state = state.copyWith(error: I18nFmt.updateBookFailedArg(e));
    }
  }

  /// 搜索书籍（对应原项目 BookDao.search）
  Future<List<Book>> searchBooks(String keyword) async {
    try {
      return await _books.watchSearch(keyword).first;
    } catch (e) {
      state = state.copyWith(error: I18nFmt.searchFailedArg(e));
      return [];
    }
  }

  /// 根据 URL 获取书籍（对应原项目 BookDao.getByUrl）
  Future<Book?> getBookByUrl(String bookUrl) async {
    try {
      return await _books.findByUrl(bookUrl);
    } catch (e) {
      state = state.copyWith(error: I18nFmt.getBooksFailedArg(e));
      return null;
    }
  }

  /// 更新书籍排序顺序（对应原项目 ItemTouchCallback.swap + onClearView）
  ///
  /// 拖拽完成后更新所有受影响书籍的 order 字段
  Future<void> updateBookOrder(List<Book> reorderedBooks) async {
    try {
      // 更新每本书的 order 字段
      for (var i = 0; i < reorderedBooks.length; i++) {
        reorderedBooks[i].order = i;
      }
      await _books.updateAll(reorderedBooks);
    } catch (e) {
      state = state.copyWith(error: I18nFmt.updateSortFailedArg(e));
    }
  }

  /// 清除状态
  void clear() {
    state = const BookshelfState();
  }

  /// 更新添加书籍进度（对应原项目 addBookProgressLiveData.postValue）
  void updateAddBookProgress(int progress) {
    state = state.copyWith(addBookProgress: progress);
  }

  /// 取消添加书籍任务（对应原项目 addBookJob?.cancel()）
  void cancelAddBookJob() {
    unawaited(addBookJob?.cancel());
    addBookJob = null;
    updateAddBookProgress(-1);
  }

  /// 通过 URL 添加书籍（对应原项目 Line 38-100: addBookByUrl）
  ///
  /// [bookUrls] - 书籍 URL 列表（每行一个）
  Future<void> addBookByUrl(String bookUrls, int groupId) async {
    // 创建可取消的任务（对应原项目 Line 40: addBookJob = execute { ... }）
    addBookJob = CancelableOperation<int>.fromFuture(
      _addBookByUrlInternal(bookUrls, groupId),
    );

    try {
      final successCount = await addBookJob!.value;

      // 成功回调（对应原项目 Line 89-94）
      if (successCount > 0) {
        // 添加成功
      } else {
        // 添加网址失败
      }
    } catch (e) {
      // 错误回调（对应原项目 Line 95-96）
      updateAddBookProgress(-1);
      addBookJob = null;
    }
  }

  /// 合并书籍分组掩码（对应原项目 `mergeBookGroupForUrlAdd`）
  ///
  /// `group` 是位掩码，一本书可同时属于多个分组，所以用 `or` 合并而不是覆盖。
  /// `groupId <= 0` 是「全部 / 本地 / 未分组」这类虚拟分组，不参与合并。
  int _mergeBookGroupForUrlAdd(
    int currentGroupMask,
    int selectedShelfGroupId,
  ) => selectedShelfGroupId > 0
      ? currentGroupMask | selectedShelfGroupId
      : currentGroupMask;

  /// 内部实现：通过 URL 添加书籍
  /// 返回成功添加的书籍数量
  Future<int> _addBookByUrlInternal(String bookUrls, int groupId) async {
    var successCount = 0;

    // 一次性取回所有「已启用且配了 URL 匹配模式」的书源。
    // 此处若改用 hasBookUrlPattern，由于 BookSourcePart 不含 pattern，
    // 匹配时就不得不对每个候选书源再查一次整行 —— 复杂度为
    // O(URL 数 × 书源数) 次全行查询。改为本查询后匹配过程零数据库访问。
    final patternSources = await _sources.bookUrlPatternSources();

    // 分割 URL 列表（对应原项目 Line 44）
    final urls = bookUrls.split('\n');

    for (final url in urls) {
      final bookUrl = url.trim();
      if (bookUrl.isEmpty) continue;

      // 检查书籍是否已存在（对应原项目 Line 48-51）
      final existingBook = await _books.findByUrl(bookUrl);
      if (existingBook != null) {
        // 已存在也要并入当前分组（对应原项目：
        // `existedBook.group = mergeBookGroupForUrlAdd(existedBook.group, groupId)`）
        final merged = _mergeBookGroupForUrlAdd(existingBook.group, groupId);
        if (merged != existingBook.group) {
          existingBook.group = merged;
          await existingBook.save();
        }
        continue;
      }

      // 获取 base URL（对应原项目 Line 52）
      final baseUrl = NetworkUtils.getBaseUrl(bookUrl);
      if (baseUrl == null) continue;

      // 尝试获取书源（对应原项目 Line 53）
      BookSource? source = await _sources.findForAddBook(baseUrl);

      // 如果未找到，尝试匹配 bookUrlPattern（对应原项目 Line 54-65）
      if (source == null) {
        for (final patternSource in patternSources) {
          final pattern = patternSource.bookUrlPattern;
          if (pattern == null || pattern.isEmpty) continue;
          try {
            // 检查 bookUrlPattern 是否匹配（对应原项目 Line 58）
            // 原项目: bookUrl.matches(bs.bookUrlPattern!!.toRegex())——整串匹配
            if (JavaRegex.matches(bookUrl, pattern)) {
              source = await _sources.findByKey(patternSource.bookSourceUrl);
              if (source != null) break;
            }
          } catch (_) {
            // 忽略无效的正则表达式（对应原项目的异常兜底）
          }
        }
      }

      // 如果仍未找到书源，跳过（对应原项目 Line 66）
      if (source == null) continue;

      // 创建书籍对象（对应原项目 Line 67-71）
      final book = Book(
        bookUrl: bookUrl,
        origin: source.bookSourceUrl,
        originName: source.bookSourceName,
      );

      try {
        // 获取书籍信息（对应原项目 Line 73）
        final bookInfo = await WebBook.getBookInfoAwait(source, book);

        // 检查是否已有同名书籍（对应原项目 Line 75）
        final dbBook =
            await _books.existsByNameAuthor(bookInfo.name, bookInfo.author)
            ? await _books.findByNameAuthor(bookInfo.name, bookInfo.author)
            : null;

        if (dbBook != null) {
          // 书籍已存在，迁移数据（对应原项目 Line 77-80）
          final toc = await WebBook.getChapterListAwait(source, bookInfo);
          await dbBook.migrateTo(bookInfo, toc);
          await _books.addToShelf(bookInfo, chapters: toc);
          // 迁移后并入当前分组（对应原项目 migrateBookForUrlAdd：
          // `existingBook.migrateTo(...).apply { group = merge(group, id) }`）
          final merged = _mergeBookGroupForUrlAdd(dbBook.group, groupId);
          if (merged != dbBook.group) {
            dbBook.group = merged;
            await dbBook.save();
          }
        } else {
          // 新书籍，设置 order 并保存（对应原项目 Line 82-84）
          final minOrder = await _books.minOrder;
          bookInfo.order = minOrder - 1;
          // 并入当前分组（对应原项目 `it.group = mergeBookGroupForUrlAdd(...)`）
          bookInfo.group = _mergeBookGroupForUrlAdd(bookInfo.group, groupId);
          // 获取章节列表（对应原项目 Line 82-84）
          final toc = await WebBook.getChapterListAwait(source, bookInfo);
          await bookInfo.save();
          await _books.saveChapters(toc);
        }

        // 增加成功计数（对应原项目 Line 85-86）
        successCount++;
        updateAddBookProgress(successCount);
      } catch (e) {
        // 获取书籍信息失败，忽略
      }
    }

    if (successCount > 0) {
      await loadBooks(); // 重新加载列表
      postEvent(EventBus.upBookShelf); // 发出刷新事件
    }
    return successCount;
  }

  /// 导入书架（对应原项目 Line 131-186: importBookshelf）
  ///
  /// [str] - URL 或 JSON 字符串
  /// [groupId] - 分组 ID
  Future<void> importBookshelf(String str, int groupId) async {
    try {
      final text = str.trim();

      // 判断是否是 URL
      if (_isAbsUrl(text)) {
        // HTTP 下载功能（对应原项目 Line 136-140）
        // 原项目: okHttpClient.newCallResponseBody { url(text) }.decompressed().text()
        // Flutter 实现: HttpHelper().get(url).body
        final response = await UnifiedHttp().get(text);

        if (response.errorBody != null) {
          throw Exception('下载失败: ${response.errorBody}');
        }

        // 递归调用 importBookshelf（对应原项目 Line 139）
        await importBookshelf(response.body ?? '', groupId);
      }

      // 判断是否是 JSON 数组
      if (await _isJsonArray(text)) {
        await _importBookshelfByJson(text, groupId);
      } else {
        throw Exception('格式不对');
      }
    } catch (e) {
      state = state.copyWith(error: I18nFmt.importFailedArg(e));
      rethrow;
    }
  }

  /// 通过 JSON 字符串直接导入书架（对应原项目 Line 156-186: importBookshelfByJson）
  ///
  /// 公共方法，使用当前 state 中的 groupId
  /// [json] - JSON 字符串（书籍信息数组）
  Future<void> importBookshelfByJson(String json) async {
    await _importBookshelfByJson(json, state.groupId);
  }

  /// 通过 JSON 导入书架（对应原项目 Line 156-186: importBookshelfByJson）
  Future<void> _importBookshelfByJson(String json, int groupId) async {
    try {
      final existingBooks = await _books.getBookshelfBooks();
      final existingKeys = existingBooks
          .map((b) => '${b.name}\u0000${b.author}')
          .toSet();

      final callbacks = BookListImportCallbacks(
        createPlaceholder: (item, failed) async {
          final url =
              'legava-importing://${Uri.encodeComponent(item.name)}/${Uri.encodeComponent(item.author)}';
          final existing = await _books.findByUrl(url);
          final book =
              existing ??
              Book(
                bookUrl: url,
                name: item.name,
                author: item.author,
                group: groupId > 0 ? groupId : 0,
              );
          book.type = failed ? BookType.importFailed : BookType.importing;
          if (existing != null) {
            await _books.update(book);
          } else {
            await _books.insert(book);
          }
          return url;
        },
        resolveAndSave: (item) async {
          final sourceParts = await _sources.allEnabledPart();
          final (found, _) = await WebBook.preciseSearchAwaitAll(
            sourceParts,
            item.name,
            item.author,
          );
          if (groupId > 0) found.group = groupId;
          await found.save();
          return found;
        },
        removePlaceholder: (url) async {
          final placeholder = await _books.findByUrl(url);
          if (placeholder != null) await _books.removeFromShelf(placeholder);
        },
        onFinished: () async {
          await loadBooks();
          postEvent(EventBus.upBookShelf);
        },
      );

      final (sessionId, _) = BookListImportCoordinator.instance.start(
        json,
        groupId: groupId,
        existingKeys: existingKeys,
        concurrency: AppConfig.instance.threadCount,
        callbacks: callbacks,
      );
      _lastBookListSessionId = sessionId;
      await BookListImportCoordinator.instance.wait(sessionId);
    } catch (e) {
      state = state.copyWith(error: I18nFmt.jsonImportFailedArg(e));
      rethrow;
    }
  }

  /// 最近一次书单导入会话 id（用于下拉重试失败项）
  String? _lastBookListSessionId;

  /// 重试上次书单导入中的失败项（对应上游 retryFailedBooks）
  Future<void> retryFailedBookListImport() async {
    final id = _lastBookListSessionId;
    if (id == null) return;
    final session = BookListImportCoordinator.instance.sessionOf(id);
    if (session == null || session.failedKeys.isEmpty) return;
    final callbacks = BookListImportCallbacks(
      createPlaceholder: (item, failed) async {
        final url =
            'legava-importing://${Uri.encodeComponent(item.name)}/${Uri.encodeComponent(item.author)}';
        final existing = await _books.findByUrl(url);
        final book =
            existing ??
            Book(
              bookUrl: url,
              name: item.name,
              author: item.author,
              group: state.groupId > 0 ? state.groupId : 0,
            );
        book.type = failed ? BookType.importFailed : BookType.importing;
        if (existing != null) {
          await _books.update(book);
        } else {
          await _books.insert(book);
        }
        return url;
      },
      resolveAndSave: (item) async {
        final sourceParts = await _sources.allEnabledPart();
        final (found, _) = await WebBook.preciseSearchAwaitAll(
          sourceParts,
          item.name,
          item.author,
        );
        await found.save();
        return found;
      },
      removePlaceholder: (url) async {
        final placeholder = await _books.findByUrl(url);
        if (placeholder != null) await _books.removeFromShelf(placeholder);
      },
      onFinished: () async {
        await loadBooks();
        postEvent(EventBus.upBookShelf);
      },
    );
    await BookListImportCoordinator.instance.retry(
      id,
      groupId: state.groupId,
      concurrency: AppConfig.instance.threadCount,
      callbacks: callbacks,
    );
  }

  /// 判断是否是绝对 URL（对应原项目 String.isAbsUrl）
  /// 判断是否为绝对 URL（对应原项目 BookshelfViewModel.kt Line 135: text.isAbsUrl()）
  ///
  /// 注意 http/https 前缀判断是**大小写不敏感**的（StringExtensions.kt Line 36-39）。
  bool _isAbsUrl(String text) => text.isAbsUrl();

  /// 判断是否是 JSON 数组（对应原项目 String.isJsonArray）
  Future<bool> _isJsonArray(String text) async {
    try {
      final decoded = await JsonExtensions.decodeInIsolate(text);
      return decoded is List;
    } catch (e) {
      return false;
    }
  }

  /// 导出书架（对应原项目 Line 102-129: exportBookshelf）
  ///
  /// [books] - 要导出的书籍列表
  /// [success] - 成功回调，返回文件路径
  Future<void> exportBookshelf(
    List<Book>? books,
    void Function(String filePath) success,
  ) async {
    try {
      if (books == null || books.isEmpty) {
        throw Exception('书籍不能为空');
      }

      // 对齐上游 writeBookListJson：按 name+author 去重，跳过导入中/失败占位书
      final jsonString = writeBookListJson(books);

      // 保存文件到应用目录（对应原项目 Line 105-122）
      final directory = await getApplicationDocumentsDirectory();
      final filePath = '${directory.path}/books.json';
      final file = File(filePath);
      await file.writeAsString(jsonString);

      // 调用成功回调（对应原项目 Line 124-125）
      success(filePath);
    } catch (e) {
      state = state.copyWith(error: I18nFmt.exportBookErrorArg(e));
      rethrow;
    }
  }
}
