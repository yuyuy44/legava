/// 书架 ViewModel - 对应原 Android 项目的 BookshelfViewModel.kt
///
/// 负责管理书架上的书籍列表，包括加载、添加、删除、更新等操作
library;

import 'package:flutter_riverpod/legacy.dart';
import 'dart:convert'; // jsonDecode, JsonEncoder
import 'dart:io'; // File
import 'dart:async'; // StreamSubscription
import 'package:async/async.dart'; // CancelableOperation
import 'package:path_provider/path_provider.dart'; // getApplicationDocumentsDirectory
import 'package:semaphore/semaphore.dart'; // LocalSemaphore
import 'package:legava_flutter/data/app_database.dart';
import 'package:legava_flutter/data/entities/book.dart';
import 'package:legava_flutter/data/entities/book_source.dart'; // BookSource
import 'package:legava_flutter/utils/string_extensions.dart'; // cnCompare
import 'package:legava_flutter/utils/json_extensions.dart'; // JsonExtensions.decodeInIsolate
// BookSourcePart
import 'package:legava_flutter/models/web_book/web_book.dart'; // WebBook.preciseSearchAwait, WebBook.getBookInfoAwait, WebBook.getChapterListAwait
import 'package:legava_flutter/helpers/book/book_help.dart';
import 'package:legava_flutter/helpers/config/app_config.dart'; // AppConfig.threadCount
import 'package:legava_flutter/helpers/http/http_helper.dart'; // HttpHelper
import 'package:legava_flutter/utils/network_utils.dart'; // NetworkUtils.getBaseUrl
import 'package:legava_flutter/utils/app_i18n.dart';
import 'package:legava_flutter/constants/event_bus.dart'; // EventBus

/// 书架状态
class BookshelfState {
  final List<Book> books;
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
    List<Book>? books,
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
class BookshelfViewModel extends StateNotifier<BookshelfState> {
  BookshelfViewModel() : super(const BookshelfState());

  CancelableOperation<int>? addBookJob;

  bool _isLoadingBooks = false;
  bool _needsReload = false;

  /// 数据库实时监听订阅（对应原项目 BookDao.flowByGroup 的 Flowable 订阅）
  StreamSubscription<List<Book>>? _bookStreamSubscription;

  @override
  void dispose() {
    _bookStreamSubscription?.cancel();
    super.dispose();
  }

  /// 启动数据库实时监听（对应原项目 BookDao.flowByGroup 的 Flowable 订阅）
  /// 当数据库中书籍数据变化时自动刷新书架列表
  void startListening() {
    _bookStreamSubscription?.cancel();
    final groupId = state.groupId;
    final stream = groupId == -1
        ? appDb.bookDao.flowAll()
        : appDb.bookDao.flowByGroup(groupId);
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
      _checkLocalBookFiles(sortedBooks);
    });
  }

  /// 停止数据库实时监听
  void stopListening() {
    _bookStreamSubscription?.cancel();
    _bookStreamSubscription = null;
  }

  /// 检查本地书籍文件存在性（异步，不阻塞 UI）
  ///
  /// 原项目书架不检查文件存在性，仅在打开阅读时检查。
  /// Flutter 优化：书架加载后异步检查本地书籍文件，在书架标识缺失书籍，
  /// 让用户在打开前就能发现文件丢失问题。
  Future<void> _checkLocalBookFiles(List<Book> books) async {
    final localBooks = books.where((b) => b.isLocal).toList();
    if (localBooks.isEmpty) {
      if (state.missingFileUrls.isNotEmpty) {
        state = state.copyWith(missingFileUrls: {});
      }
      return;
    }
    final missing = <String>{};
    for (final book in localBooks) {
      try {
        final file = File(book.bookUrl);
        if (!file.existsSync()) {
          missing.add(book.bookUrl);
        }
      } catch (_) {
        missing.add(book.bookUrl);
      }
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
    loadBooks();
  }

  /// 切换排序方向
  void toggleSortAscending() {
    state = state.copyWith(sortAscending: !state.sortAscending);
    loadBooks();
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
  List<Book> _sortBooks(List<Book> books, int bookSort, bool ascending) {
    final sortedBooks = List<Book>.from(books);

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
      final books = await appDb.bookDao.getByGroup(groupId);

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
      _checkLocalBookFiles(sortedBooks);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: AppI18n.tFormat('load_book_failed', [e]),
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
      await appDb.bookDao.insertBook(book: book);
      // watch 流会自动刷新书架，无需手动触发 EventBus
    } catch (e) {
      state = state.copyWith(
        error: AppI18n.tFormat('add_book_failed_arg', [e]),
      );
    }
  }

  /// 删除书籍（对应原项目 BookDao.delete）
  Future<void> deleteBook(Book book) async {
    try {
      await appDb.bookDao.deleteBook(book: book);
      await appDb.bookChapterDao.deleteByBook(book.bookUrl);
      if (book.isLocal) {
        await BookHelp.clearCacheByBook(book);
      }
      // 不需要手动调用 loadBooks()，startListening() 的数据库 Stream 会自动刷新
      postEvent(EventBus.upBookShelf, null);
    } catch (e) {
      state = state.copyWith(
        error: AppI18n.tFormat('delete_book_failed_arg', [e]),
      );
    }
  }

  /// 更新书籍（对应原项目 BookDao.update）
  Future<void> updateBook(Book book) async {
    try {
      await appDb.bookDao.updateBook(book: book);
      // 不需要手动调用 loadBooks()，startListening() 的数据库 Stream 会自动刷新
      postEvent(EventBus.upBookShelf, null); // 发出刷新事件
    } catch (e) {
      state = state.copyWith(
        error: AppI18n.tFormat('update_book_failed_arg', [e]),
      );
    }
  }

  /// 搜索书籍（对应原项目 BookDao.search）
  Future<List<Book>> searchBooks(String keyword) async {
    try {
      return await appDb.bookDao.flowSearch(keyword).first;
    } catch (e) {
      state = state.copyWith(error: AppI18n.tFormat('search_failed_arg', [e]));
      return [];
    }
  }

  /// 根据 URL 获取书籍（对应原项目 BookDao.getByUrl）
  Future<Book?> getBookByUrl(String bookUrl) async {
    try {
      return await appDb.bookDao.getBook(bookUrl);
    } catch (e) {
      state = state.copyWith(
        error: AppI18n.tFormat('get_books_failed_arg', [e]),
      );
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
      await appDb.bookDao.updateBook(booksList: reorderedBooks);
    } catch (e) {
      state = state.copyWith(
        error: AppI18n.tFormat('update_sort_failed_arg', [e]),
      );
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
    addBookJob?.cancel();
    addBookJob = null;
    updateAddBookProgress(-1);
  }

  /// 通过 URL 添加书籍（对应原项目 Line 38-100: addBookByUrl）
  ///
  /// [bookUrls] - 书籍 URL 列表（每行一个）
  Future<void> addBookByUrl(String bookUrls) async {
    // 创建可取消的任务（对应原项目 Line 40: addBookJob = execute { ... }）
    addBookJob = CancelableOperation<int>.fromFuture(
      _addBookByUrlInternal(bookUrls),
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

  /// 内部实现：通过 URL 添加书籍
  /// 返回成功添加的书籍数量
  Future<int> _addBookByUrlInternal(String bookUrls) async {
    var successCount = 0;

    // 一次性取回所有「已启用且配了 URL 匹配模式」的书源。
    // 此处若改用 hasBookUrlPattern，由于 BookSourcePart 不含 pattern，
    // 匹配时就不得不对每个候选书源再查一次整行 —— 复杂度为
    // O(URL 数 × 书源数) 次全行查询。改为本查询后匹配过程零数据库访问。
    final patternSources = await appDb.bookSourceDao.bookUrlPatternSources;

    // 分割 URL 列表（对应原项目 Line 44）
    final urls = bookUrls.split('\n');

    for (final url in urls) {
      final bookUrl = url.trim();
      if (bookUrl.isEmpty) continue;

      // 检查书籍是否已存在（对应原项目 Line 48-51）
      final existingBook = await appDb.bookDao.getBook(bookUrl);
      if (existingBook != null) {
        // 书籍已存在，增加计数
        continue;
      }

      // 获取 base URL（对应原项目 Line 52）
      final baseUrl = NetworkUtils.getBaseUrl(bookUrl);
      if (baseUrl == null) continue;

      // 尝试获取书源（对应原项目 Line 53）
      BookSource? source = await appDb.bookSourceDao.getBookSourceAddBook(
        baseUrl,
      );

      // 如果未找到，尝试匹配 bookUrlPattern（对应原项目 Line 54-65）
      if (source == null) {
        for (final patternSource in patternSources) {
          final pattern = patternSource.bookUrlPattern;
          if (pattern == null || pattern.isEmpty) continue;
          try {
            // 检查 bookUrlPattern 是否匹配（对应原项目 Line 58）
            if (RegExp(pattern).hasMatch(bookUrl)) {
              source = await appDb.bookSourceDao.getBookSource(
                patternSource.bookSourceUrl,
              );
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
            await appDb.bookDao.hasByNameAuthor(bookInfo.name, bookInfo.author)
            ? await appDb.bookDao.getBookByNameAuthor(
                bookInfo.name,
                bookInfo.author,
              )
            : null;

        if (dbBook != null) {
          // 书籍已存在，迁移数据（对应原项目 Line 77-80）
          final toc = await WebBook.getChapterListAwait(source, bookInfo);
          await dbBook.migrateTo(bookInfo, toc);
          await appDb.bookDao.insertBook(book: bookInfo);
          await appDb.bookChapterDao.insertChapter(chaptersList: toc);
        } else {
          // 新书籍，设置 order 并保存（对应原项目 Line 82-84）
          final minOrder = await appDb.bookDao.minOrder;
          bookInfo.order = minOrder - 1;
          // 获取章节列表（对应原项目 Line 82-84）
          final toc = await WebBook.getChapterListAwait(source, bookInfo);
          await bookInfo.save();
          await appDb.bookChapterDao.insertChapter(chaptersList: toc);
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
      postEvent(EventBus.upBookShelf, null); // 发出刷新事件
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
        final response = await HttpHelper().get(text);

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
      state = state.copyWith(error: AppI18n.tFormat('import_failed_arg', [e]));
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
      // 获取所有启用的书源（对应原项目 Line 158）
      final bookSourceParts = await appDb.bookSourceDao.allEnabledPart;

      // 创建信号量控制并发（对应原项目 Line 159）
      final semaphore = LocalSemaphore(AppConfig.instance.threadCount);

      // 解析 JSON 数组（对应原项目 Line 160）
      // 使用 isolate 解码大 JSON，避免阻塞 UI（对齐原项目 Dispatchers.IO）
      final List<dynamic> bookInfoList =
          (await JsonExtensions.decodeInIsolate(json)) as List<dynamic>;

      // 遍历每个书籍信息
      for (final bookInfo in bookInfoList) {
        if (bookInfo is! Map<String, dynamic>) continue;

        final name = bookInfo['name'] ?? '';
        final author = bookInfo['author'] ?? '';

        // 如果名称为空或书籍已存在，则跳过（对应原项目 Line 163-165）
        if (name.isEmpty || await appDb.bookDao.hasByNameAuthor(name, author)) {
          continue;
        }

        // 使用信号量控制并发（对应原项目 Line 166-179）
        await semaphore.acquire();
        try {
          // 遍历所有书源进行精确搜索（对应原项目 Line 167-170）
          Book? foundBook;
          for (final part in bookSourceParts) {
            if (foundBook != null) break;

            // 获取完整的 BookSource
            final source = await appDb.bookSourceDao.getBookSource(
              part.bookSourceUrl,
            );
            if (source == null) continue;

            // 在单个书源中精确搜索
            final book = await WebBook.preciseSearchAwait(source, name, author);
            if (book != null) {
              foundBook = book;
              break; // 找到第一个匹配项就停止
            }
          }

          if (foundBook != null) {
            // 设置分组 ID（对应原项目 Line 172-174）
            if (groupId > 0) {
              foundBook.group = groupId;
            }
            // 保存书籍（对应原项目 Line 175）
            await foundBook.save();
          }
        } catch (e) {
          // 搜索失败，忽略（对应原项目 Line 176-178）
        } finally {
          // 释放信号量
          semaphore.release();
        }
      }

      // 重新加载书籍列表
      await loadBooks();
      postEvent(EventBus.upBookShelf, null); // 发出刷新事件
    } catch (e) {
      state = state.copyWith(
        error: AppI18n.tFormat('json_import_failed_arg', [e]),
      );
      rethrow;
    }
  }

  /// 判断是否是绝对 URL（对应原项目 String.isAbsUrl）
  bool _isAbsUrl(String text) {
    return text.startsWith('http://') || text.startsWith('https://');
  }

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

      // 构建 JSON 数据（对应原项目 Line 112-118）
      final bookMaps = books.map((book) {
        return {
          'name': book.name,
          'author': book.author,
          'intro': book.getDisplayIntro(),
        };
      }).toList();

      // 转换为 JSON 字符串
      final jsonString = const JsonEncoder.withIndent('  ').convert(bookMaps);

      // 保存文件到应用目录（对应原项目 Line 105-122）
      final directory = await getApplicationDocumentsDirectory();
      final filePath = '${directory.path}/books.json';
      final file = File(filePath);
      await file.writeAsString(jsonString);

      // 调用成功回调（对应原项目 Line 124-125）
      success(filePath);
    } catch (e) {
      state = state.copyWith(
        error: AppI18n.tFormat('export_book_error_arg', [e]),
      );
      rethrow;
    }
  }
}

/// Bookshelf Provider（对应原项目 BookshelfViewModel）
final bookshelfProvider =
    StateNotifierProvider<BookshelfViewModel, BookshelfState>((ref) {
      return BookshelfViewModel();
    });
