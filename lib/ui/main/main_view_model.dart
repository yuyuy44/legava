/// 主界面 ViewModel - 对应原 Android 项目的 MainViewModel.kt
library;

import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/constants/book_type.dart'; // BookType
import 'package:legado_flutter/constants/event_bus.dart'; // EventBus, postEvent
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/book.dart'; // Book
import 'package:legado_flutter/data/entities/book_source.dart'; // BookSource
import 'package:legado_flutter/data/entities/http_tts.dart';
import 'package:legado_flutter/helpers/app_webdav.dart'; // AppWebDav
import 'package:legado_flutter/helpers/book/book_help.dart'; // BookHelp
import 'package:legado_flutter/helpers/book/content_processor.dart'; // ContentProcessor
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/models/cache_book.dart'; // CacheBookNotifier
import 'package:legado_flutter/models/read_book.dart'; // ReadBookNotifier
import 'package:legado_flutter/models/web_book/web_book.dart'; // WebBook
import 'package:semaphore/semaphore.dart'; // LocalSemaphore

/// 主界面状态
class MainState {
  final int upBooksCount;
  final bool isLoading;
  final String? error;

  const MainState({this.upBooksCount = 0, this.isLoading = false, this.error});

  MainState copyWith({int? upBooksCount, bool? isLoading, String? error}) {
    return MainState(
      upBooksCount: upBooksCount ?? this.upBooksCount,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

/// 主界面 ViewModel
class MainViewModel extends StateNotifier<MainState> {
  MainViewModel() : super(const MainState()) {
    _init();
  }

  /// 等待更新的书籍队列
  final List<String> _waitUpTocBooks = [];

  /// 正在更新的书籍集合
  final Set<String> _onUpTocBooks = {};

  /// 更新目录任务
  Timer? _upTocTimer;

  /// 初始化
  Future<void> _init() async {
    // 删除不在书架的书籍
    await _deleteNotShelfBook();

    // 检查默认数据
    await _checkDefaultData();
  }

  /// 删除不在书架的书籍
  Future<void> _deleteNotShelfBook() async {
    try {
      // 调用 BookDao.deleteNotShelfBook（对应原项目 Line 245）
      await appDb.bookDao.deleteNotShelfBook();
    } catch (e) {
      print('删除不在书架的书籍失败: $e');
    }
  }

  /// 检查默认数据
  Future<void> _checkDefaultData() async {
    try {
      // 检查 HTTP TTS 数据（对应原项目 DefaultData.kt Line 27-28）
      final count = await appDb.httpTTSDao.count;
      if (count == 0) {
        // 插入默认 HTTP TTS 数据（对应原项目 DefaultData.kt Line 113-115）
        await _importDefaultHttpTTS();
      }
    } catch (e) {
      print('检查默认数据失败: $e');
    }
  }

  /// 更新线程池配置
  ///
  /// 对应原项目: MainViewModel.kt Line 72-84 (upPool)
  ///
  /// 注意：Flutter 使用 Semaphore 而非线程池，Semaphore 在使用时创建，
  /// 因此不需要显式更新"池"。此方法主要用于确保配置已读取。
  void upPool() {
    // 读取线程数配置（对应原项目 Line 73）
    final threadCount = AppConfig.instance.threadCount;

    // 检查是否有正在运行的任务（对应原项目 Line 74-76）
    if (_upTocTimer != null) {
      // 如果有正在运行的定时任务，不中断
      return;
    }

    // Flutter 中使用 Semaphore 控制并发，Semaphore 在使用时创建
    // 因此不需要像原项目那样关闭和重建线程池
    // threadCount 将在 _startUpTocJob 等方法中使用时读取
    print('线程池配置已更新，threadCount: $threadCount');
  }

  /// 检查书籍是否正在更新
  bool isUpdate(String bookUrl) {
    return _onUpTocBooks.contains(bookUrl);
  }

  /// 更新所有书籍目录
  Future<void> upAllBookToc() async {
    try {
      // 获取需要更新的书籍列表（对应原项目 Line 92: appDb.bookDao.hasUpdateBooks）
      final books = await appDb.bookDao.getHasUpdateBooks();

      if (books.isEmpty) {
        print('没有需要更新的书籍');
        return;
      }

      // 添加到等待更新队列（对应原项目 Line 92: addToWaitUp）
      addToWaitUp(books);
    } catch (e) {
      state = state.copyWith(error: e.toString());
      print('更新所有书籍目录失败: $e');
    }
  }

  /// 更新指定书籍目录（对应原项目 Line 96-104: upToc）
  Future<void> upToc(List<dynamic> books) async {
    try {
      // 过滤本地书籍和不可更新的书籍（对应原项目 Line 98-100）
      final filteredBooks = books.where((book) {
        return !book.isLocal && book.canUpdate;
      }).toList();

      if (filteredBooks.isEmpty) {
        print('没有需要更新的书籍');
        return;
      }

      // 添加到等待更新队列（对应原项目 Line 101）
      addToWaitUp(filteredBooks);
    } catch (e) {
      state = state.copyWith(error: e.toString());
      print('更新书籍目录失败: $e');
    }
  }

  /// 添加到等待更新队列
  void addToWaitUp(List<dynamic> books) {
    for (final book in books) {
      final bookUrl = _getBookUrl(book);
      if (!_waitUpTocBooks.contains(bookUrl) &&
          !_onUpTocBooks.contains(bookUrl)) {
        _waitUpTocBooks.add(bookUrl);
      }
    }

    // 启动更新任务
    if (_upTocTimer == null) {
      _startUpTocJob();
    }
  }

  /// 启动更新目录任务
  ///
  /// 对应原项目: MainViewModel.kt Line 118-147 (startUpTocJob)
  Future<void> _startUpTocJob() async {
    upPool();
    _postUpBooksLiveData();

    // 创建信号量控制并发（对应原项目 Line 126: onEachParallel(threadCount)）
    final semaphore = LocalSemaphore(AppConfig.instance.threadCount);

    // 启动异步任务处理所有待更新的书籍
    _processAllBooks(semaphore)
        .then((_) {
          // 所有目录更新完后，开始缓存章节（对应原项目 Line 139-142）
          _cacheBook();
        })
        .catchError((e) {
          print('更新目录出错: $e');
        });
  }

  /// 处理所有待更新的书籍（并发）
  Future<void> _processAllBooks(LocalSemaphore semaphore) async {
    final futures = <Future<void>>[];

    while (_waitUpTocBooks.isNotEmpty) {
      final bookUrl = _waitUpTocBooks.removeAt(0);

      // 使用信号量控制并发
      await semaphore.acquire();

      final future = _processBookWithSemaphore(bookUrl, semaphore);
      futures.add(future);
    }

    // 等待所有任务完成
    await Future.wait(futures);
  }

  /// 处理单本书籍（带信号量）
  Future<void> _processBookWithSemaphore(
    String bookUrl,
    LocalSemaphore semaphore,
  ) async {
    try {
      _onUpTocBooks.add(bookUrl);

      // 发送事件通知 UI 更新（对应原项目 Line 128: postEvent(EventBus.UP_BOOKSHELF, it)）
      postEvent(EventBus.upBookShelf, bookUrl);

      // 更新目录
      await _updateToc(bookUrl);
    } catch (e) {
      print('更新书籍 $bookUrl 目录失败: $e');
    } finally {
      _onUpTocBooks.remove(bookUrl);
      _postUpBooksLiveData();

      // 释放信号量
      semaphore.release();
    }
  }

  /// 更新单本书籍目录
  ///
  /// 对应原项目: MainViewModel.kt Line 149-188 (updateToc)
  Future<void> _updateToc(String bookUrl) async {
    try {
      // 1. 获取书籍信息（对应原项目 Line 150）
      final book = await appDb.bookDao.getBook(bookUrl);
      if (book == null) {
        print('书籍不存在: $bookUrl');
        return;
      }

      // 2. 获取书源（对应原项目 Line 151）
      final source = await appDb.bookSourceDao.getBookSource(book.origin);
      if (source == null) {
        // 如果书源不存在，标记为更新错误（对应原项目 Line 152-157）
        if (!book.isType(BookType.updateError)) {
          book.addType([BookType.updateError]);
          await appDb.bookDao.updateBook(book: book);
        }
        return;
      }

      // 3. 保存旧书籍副本（对应原项目 Line 160）
      final oldBook = book.copyWith();

      // 4. 获取书籍信息或执行预更新 JS（对应原项目 Line 161-165）
      if (book.tocUrl.isEmpty) {
        // 如果 tocUrl 为空，获取书籍信息
        await WebBook.getBookInfoAwait(source, book);
      } else {
        // 否则执行预更新 JS（对应原项目 Line 164: WebBook.runPreUpdateJs）
        await WebBook.runPreUpdateJs(source, book);
      }

      // 5. 获取章节列表（对应原项目 Line 166）
      final toc = await WebBook.getChapterListAwait(source, book);

      // 6. 同步书籍信息（对应原项目 Line 167）
      await _syncBook(book, oldBook);

      // 7. 移除更新错误标记（对应原项目 Line 168）
      book.removeType([BookType.updateError]);

      // 8. 更新数据库（对应原项目 Line 169-174）
      if (book.bookUrl == bookUrl) {
        // bookUrl 未变化，直接更新
        await appDb.bookDao.updateBook(book: book);
      } else {
        // bookUrl 变化，需要替换并更新缓存文件夹
        await appDb.bookDao.replaceBook(oldBook, book);
        await BookHelp.updateCacheFolder(oldBook, book);
      }

      // 9. 删除旧章节并插入新章节（对应原项目 Line 175-176）
      await appDb.bookChapterDao.deleteByBook(bookUrl);
      await appDb.bookChapterDao.insertChapter(chaptersList: toc);

      // 10. 通知 ReadBook 章节列表已更新（对应原项目 Line 177: ReadBook.onChapterListUpdated）
      ReadBookNotifier.instance?.onChapterListUpdated(book);

      // 11. 添加预下载任务（对应原项目 Line 178）
      addDownload(source, book);
    } catch (e) {
      // 异常处理（对应原项目 Line 179-187）
      print('更新书籍目录失败: $bookUrl, 错误: $e');

      // 重新获取书籍并标记为更新错误
      final currentBook = await appDb.bookDao.getBook(bookUrl);
      if (currentBook != null) {
        currentBook.addType([BookType.updateError]);
        await appDb.bookDao.updateBook(book: currentBook);
      }
    }
  }

  /// 同步书籍信息（对应原项目 BookExtensions.kt Line 238-251: sync）
  Future<void> _syncBook(Book newBook, Book oldBook) async {
    // 从数据库获取当前书籍的最新信息（对应原项目 Line 239）
    final curBook = await appDb.bookDao.getBook(oldBook.bookUrl);
    if (curBook == null) {
      print('同步书籍信息失败：找不到书籍 ${oldBook.bookUrl}');
      return;
    }

    newBook.durChapterTime = curBook.durChapterTime; // 对应原项目 Line 240
    newBook.durChapterPos = curBook.durChapterPos; // 对应原项目 Line 241

    // 如果章节索引不同，更新章节标题（对应原项目 Line 242-247）
    if (newBook.durChapterIndex != curBook.durChapterIndex) {
      newBook.durChapterIndex = curBook.durChapterIndex;

      // 获取标题替换规则（对应原项目 Line 244）
      final contentProcessor = ContentProcessor.get(newBook);
      final replaceRules = contentProcessor.getTitleReplaceRules();

      // 获取章节并更新标题（对应原项目 Line 245-247）
      final chapter = await appDb.bookChapterDao.getChapterByIndex(
        newBook.bookUrl,
        newBook.durChapterIndex,
      );
      if (chapter != null) {
        newBook.durChapterTitle = chapter.getDisplayTitle(
          replaceRules: replaceRules,
          useReplace: newBook.getUseReplaceRule(),
        );
      }
    }

    newBook.canUpdate = curBook.canUpdate; // 对应原项目 Line 249
    newBook.readConfig = curBook.readConfig; // 对应原项目 Line 250
  }

  /// 更新待更新书籍数量（对外暴露，对应原项目 postUpBooksLiveData）
  void postUpBooksLiveData({bool reset = false}) {
    _postUpBooksLiveData(reset: reset);
  }

  /// 更新待更新书籍数量
  ///
  /// 对应原项目: MainViewModel.kt Line 190-196 (postUpBooksLiveData)
  void _postUpBooksLiveData({bool reset = false}) {
    if (AppConfig.instance.showWaitUpCount) {
      // 如果启用显示等待更新数，计算总数（对应原项目 Line 192）
      state = state.copyWith(
        upBooksCount: _waitUpTocBooks.length + _onUpTocBooks.length,
      );
    } else if (reset) {
      // 如果禁用且需要重置，设置为 0（对应原项目 Line 193-195）
      state = state.copyWith(upBooksCount: 0);
    }
  }

  /// 添加预下载任务
  ///
  /// 对应原项目: MainViewModel.kt Line 198-207 (addDownload)
  void addDownload(BookSource source, Book book) {
    if (AppConfig.instance.preDownloadNum == 0) return;

    // 计算结束章节索引（对应原项目 Line 201-204）
    final endIndex =
        (book.totalChapterNum - 1 <
            book.durChapterIndex + AppConfig.instance.preDownloadNum)
        ? book.totalChapterNum - 1
        : book.durChapterIndex + AppConfig.instance.preDownloadNum;

    // 获取或创建 CacheBookNotifier 实例并添加下载任务（对应原项目 Line 205-206）
    final cacheBookNotifier = CacheBookNotifier();
    cacheBookNotifier.addDownload(book.bookUrl, book.durChapterIndex, endIndex);
  }

  /// 缓存书籍
  ///
  /// 对应原项目: MainViewModel.kt Line 212-225 (cacheBook)
  void _cacheBook() {
    if (AppConfig.instance.preDownloadNum == 0) return;

    // 启动缓存处理任务（对应原项目 Line 223: CacheBook.startProcessJob）
    final cacheBookNotifier = CacheBookNotifier();
    cacheBookNotifier.startProcessJob();
  }

  /// 恢复 WebDav 备份
  ///
  /// 对应原项目: MainViewModel.kt (restoreWebDav)
  Future<void> restoreWebDav(String name) async {
    try {
      // 调用 AppWebDav.restore 方法（对应原项目 AppWebDav.restoreWebDav）
      await AppWebDav().restore(name);
      print('成功恢复 WebDav 备份: $name');
    } catch (e) {
      state = state.copyWith(error: e.toString());
      print('恢复 WebDav 备份失败: $e');
    }
  }

  /// 导入默认 HTTP TTS 数据
  ///
  /// 对应原项目: DefaultData.kt Line 113-115 (importDefaultHttpTTS)
  Future<void> _importDefaultHttpTTS() async {
    try {
      // 读取 assets/defaultData/httpTTS.json 文件（对应原项目 Line 48）
      final jsonString = await rootBundle.loadString(
        'assets/defaultData/httpTTS.json',
      );

      // 解析 JSON 数组（对应原项目 Line 51: HttpTTS.fromJsonArray(json)）
      final List<dynamic> jsonList = jsonDecode(jsonString);

      // 转换为 HttpTTS 列表
      final httpTTSList = jsonList
          .map((json) => HttpTTS.fromJson(json))
          .toList();

      // 删除默认的 HTTP TTS 数据（对应原项目 Line 114）
      await appDb.httpTTSDao.deleteDefault();

      // 插入新的 HTTP TTS 数据（对应原项目 Line 115）
      for (final httpTTS in httpTTSList) {
        await appDb.httpTTSDao.insertHttpTTS(tts: httpTTS);
      }

      print('成功导入 ${httpTTSList.length} 个默认 HTTP TTS 配置');
    } catch (e) {
      print('导入默认 HTTP TTS 数据失败: $e');
    }
  }

  /// 获取书籍 URL
  String _getBookUrl(Book book) {
    // Book.bookUrl 是 String 类型，直接返回（对应原项目 book.bookUrl）
    return book.bookUrl;
  }
}

/// MainViewModel Provider
final mainViewModelProvider = StateNotifierProvider<MainViewModel, MainState>(
  (ref) => MainViewModel(),
);
