/// 主界面 ViewModel - 对应原 Android 项目的 MainViewModel.kt
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math' show min;
import 'package:flutter/services.dart' show rootBundle;
import 'package:legava/constants/app_const.dart'; // AppConst
import 'package:legava/constants/app_log.dart';
import 'package:legava/constants/book_type.dart'; // BookType
import 'package:legava/constants/event_bus.dart'; // EventBus, postEvent
import 'package:legava/data/app_database.dart';
import 'package:legava/data/repository/book_repository.dart';
import 'package:legava/data/entities/book.dart'; // Book
import 'package:legava/data/entities/book_source.dart'; // BookSource
import 'package:legava/helpers/source/source_call_back.dart'; // 书源事件回调
import 'package:legava/data/entities/http_tts.dart';
import 'package:legava/helpers/app_webdav.dart'; // AppWebDav
import 'package:legava/helpers/book/book_help.dart'; // BookHelp
import 'package:legava/helpers/book/content_processor.dart'; // ContentProcessor
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/view_models/cache_book.dart'; // CacheBookNotifier
import 'package:legava/view_models/read_book.dart'; // ReadBookNotifier
import 'package:legava/view_models/web_book.dart'; // WebBook
import 'package:semaphore/semaphore.dart'; // LocalSemaphore
import 'package:legava/data/repository/repository_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'main_view_model.g.dart';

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
@Riverpod(keepAlive: true)
class MainViewModel extends _$MainViewModel {

  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  @override
  MainState build() {
    // 原构造函数 body：build() 期间不允许读写 state，延迟到下一个 microtask
    unawaited(Future.microtask(() {
      _threadCount = AppConfig.instance.threadCount;
      _poolSize = min(_threadCount, AppConst.maxThread);
      unawaited(_init());
    }));
    return const MainState();
  }

  /// 书籍仓储（可在测试中注入替身）
  BookRepository get _books => ref.read(bookRepositoryProvider);

  /// 线程数（对应原项目 threadCount）
  int _threadCount = 16;

  /// 线程池大小（对应原项目 poolSize，取 threadCount 和 AppConst.maxThread 的较小值）
  int _poolSize = 9;

  /// 等待更新的书籍队列（对应原项目 waitUpTocBooks）
  final List<String> _waitUpTocBooks = [];

  /// 正在更新的书籍集合（对应原项目 onUpTocBooks）
  final Set<String> _onUpTocBooks = {};

  /// 更新目录任务是否正在运行（对应原项目 upTocJob）
  bool _isUpTocRunning = false;

  /// 本轮书架刷新是否已通知 START_SHELF_REFRESH
  /// （任务可能因新书入队而重启，对应上游 putIfAbsent 去重）
  bool _shelfRefreshNotified = false;

  /// 缓存书籍任务是否正在运行（对应原项目 cacheBookJob）
  bool _isCacheBookRunning = false;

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
      await _books.deleteNotOnShelf();
    } catch (e) {
      // 原项目无对应日志
    }
  }

  /// 检查默认数据
  Future<void> _checkDefaultData() async {
    try {
      // 检查 HTTP TTS 数据（对应原项目 DefaultData.kt Line 27-28）
      final count = await _appDb.httpTTSDao.count;
      if (count == 0) {
        // 插入默认 HTTP TTS 数据（对应原项目 DefaultData.kt Line 113-115）
        await _importDefaultHttpTTS();
      }
    } catch (e) {
      // 原项目无对应日志
    }
  }

  /// 更新线程池配置
  ///
  /// 对应原项目: MainViewModel.kt Line 72-84 (upPool)
  ///
  /// Flutter 使用 Semaphore 控制并发，而非线程池。
  /// 此方法更新 threadCount 和 poolSize 字段，
  /// poolSize 将在 _startUpTocJob 中创建 Semaphore 时使用。
  void upPool() {
    // 读取线程数配置（对应原项目 Line 73）
    _threadCount = AppConfig.instance.threadCount;

    // 检查是否有正在运行的任务（对应原项目 Line 74-76）
    if (_isUpTocRunning || _isCacheBookRunning) {
      return;
    }

    // 计算新的池大小（对应原项目 Line 77）
    final newPoolSize = min(_threadCount, AppConst.maxThread);

    // 如果池大小未变化，直接返回（对应原项目 Line 78-80）
    if (_poolSize == newPoolSize) {
      return;
    }

    // 更新池大小（对应原项目 Line 81-83）
    // Flutter 中使用 Semaphore 在使用时创建，因此不需要关闭和重建线程池
    // 只需更新 poolSize 字段，下次创建 Semaphore 时会使用新值
    _poolSize = newPoolSize;
  }

  /// 检查书籍是否正在更新
  bool isUpdate(String bookUrl) {
    return _onUpTocBooks.contains(bookUrl);
  }

  /// 更新所有书籍目录
  Future<void> upAllBookToc() async {
    try {
      // 获取需要更新的书籍列表（对应原项目 Line 92: appDb.bookDao.hasUpdateBooks）
      var books = await _books.hasUpdateBooks();

      // 只更新在读的书（对应原项目 AppConfig.onlyUpdateRead）
      //
      // 上游只存了这个配置、没接过滤逻辑；本端在此补全。
      // 判定：「有阅读进度」= 打开过（durChapterTime > 0）。
      // 注意：这只影响**启动时的自动更新**，手动下拉刷新仍更新全部。
      if (AppConfig.instance.onlyUpdateRead) {
        books = books.where((book) => book.durChapterTime > 0).toList();
      }

      if (books.isEmpty) {
        return;
      }

      // 添加到等待更新队列（对应原项目 Line 92: addToWaitUp）
      addToWaitUp(books);
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }

  /// 更新指定书籍目录（对应原项目 Line 96-104: upToc）
  Future<void> upToc(List<Book> books) async {
    try {
      // 过滤本地书籍和不可更新的书籍（对应原项目 Line 98-100）
      final filteredBooks = books.where((book) {
        return !book.isLocal && book.canUpdate;
      }).toList();

      if (filteredBooks.isEmpty) {
        return;
      }

      // 添加到等待更新队列（对应原项目 Line 101）
      addToWaitUp(filteredBooks);
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }

  /// 添加到等待更新队列
  ///
  /// 对应原项目: MainViewModel.kt Line 106-116 (addToWaitUp)
  ///
  /// 原项目使用 @Synchronized 保证线程安全，
  /// Dart 单线程模型下无需显式同步。
  void addToWaitUp(List<Book> books) {
    for (final book in books) {
      final bookUrl = book.bookUrl;
      if (!_waitUpTocBooks.contains(bookUrl) &&
          !_onUpTocBooks.contains(bookUrl)) {
        _waitUpTocBooks.add(bookUrl);
      }
    }

    // 启动更新任务（对应原项目 Line 113-115: if (upTocJob == null) startUpTocJob()）
    if (!_isUpTocRunning) {
      unawaited(_startUpTocJob());
    }
  }

  /// 启动更新目录任务
  ///
  /// 对应原项目: MainViewModel.kt Line 118-147 (startUpTocJob)
  ///
  /// 使用 Future 并发处理所有待更新的书籍，
  /// 通过 Semaphore 控制并发数（对应原项目 onEachParallel(threadCount)）。
  Future<void> _startUpTocJob() async {
    upPool();
    _postUpBooksLiveData();

    // 书架刷新开始（对应上游 MainViewModel.kt:221-230 START_SHELF_REFRESH）
    // 任务可能因新书入队而递归重启，只在整轮第一次通知。
    if (!_shelfRefreshNotified) {
      _shelfRefreshNotified = true;
      unawaited(
        SourceCallBack.notifyShelfRefresh(SourceCallBack.startShelfRefresh),
      );
    }

    // 标记任务正在运行（对应原项目 upTocJob = viewModelScope.launch(...)）
    _isUpTocRunning = true;

    // 创建信号量控制并发（对应原项目 Line 126: onEachParallel(threadCount)）
    final semaphore = LocalSemaphore(_poolSize);

    try {
      // 启动异步任务处理所有待更新的书籍
      await _processAllBooks(semaphore);

      // 所有目录更新完后，开始缓存章节（对应原项目 Line 139-142）
      // onCompletion: if (it == null && cacheBookJob == null && !CacheBookService.isRun) cacheBook()
      if (!_isCacheBookRunning) {
        _cacheBook();
      }
    } catch (e) {
      // 对应原项目 Line 143-144: catch { AppLog.put(...) }
      AppLog().put('更新目录出错\n$e', error: e);
    } finally {
      // 对应原项目 Line 135: upTocJob = null
      _isUpTocRunning = false;
      _postUpBooksLiveData();

      // 对应原项目 Line 136-138: if (waitUpTocBooks.isNotEmpty) startUpTocJob()
      // 如果在处理过程中有新的书籍加入队列，重新启动任务
      if (_waitUpTocBooks.isNotEmpty) {
        // 不等待递归调用，对应原项目 startUpTocJob() 非阻塞调用
        unawaited(_startUpTocJob());
      } else {
        // 整轮刷新真正结束时才通知 END_SHELF_REFRESH
        // （对应上游 MainViewModel.kt:338），并允许下一轮重新通知
        _shelfRefreshNotified = false;
        unawaited(
          SourceCallBack.notifyShelfRefresh(SourceCallBack.endShelfRefresh),
        );
      }
    }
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
  ///
  /// 对应原项目:
  /// - onEachParallel 块: onUpTocBooks.add(it) + postEvent + updateToc
  /// - onEach 块: onUpTocBooks.remove(it) + postEvent + postUpBooksLiveData
  Future<void> _processBookWithSemaphore(
    String bookUrl,
    LocalSemaphore semaphore,
  ) async {
    try {
      // 对应原项目 onEachParallel 块
      _onUpTocBooks.add(bookUrl);

      // 发送事件通知 UI 更新（对应原项目 Line 128: postEvent(EventBus.UP_BOOKSHELF, it)）
      postEvent(EventBus.upBookShelf, bookUrl);

      // 更新目录
      await _updateToc(bookUrl);
    } catch (e) {
      // 原项目在 updateToc 内部处理错误
    } finally {
      // 对应原项目 onEach 块
      _onUpTocBooks.remove(bookUrl);

      // 再次发送事件通知 UI 更新（对应原项目 Line 132: postEvent(EventBus.UP_BOOKSHELF, it)）
      postEvent(EventBus.upBookShelf, bookUrl);

      _postUpBooksLiveData();

      // 释放信号量
      semaphore.release();
    }
  }

  /// 更新单本书籍目录
  ///
  /// 对应原项目: MainViewModel.kt Line 149-188 (updateToc)
  Future<void> _updateToc(String bookUrl) async {
    Book? book;
    try {
      // 1. 获取书籍信息（对应原项目 Line 150）
      book = await _books.findByUrl(bookUrl);
      if (book == null) {
        return;
      }

      // 2. 获取书源（对应原项目 Line 151）
      final source = await _appDb.bookSourceDao.getBookSource(book.origin);
      if (source == null) {
        // 如果书源不存在，标记为更新错误（对应原项目 Line 152-157）
        if (!book.isType(BookType.updateError)) {
          book.addType([BookType.updateError]);
          await _books.update(book);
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
        await _books.update(book);
      } else {
        // bookUrl 变化，需要替换并更新缓存文件夹
        await _books.replace(oldBook, book);
        await BookHelp.updateCacheFolder(oldBook, book);
      }

      // 9. 删除旧章节并插入新章节（对应原项目 Line 175-176）
      // 两步必须一起完成，否则旧章节会残留；原子性由 Repository 保证
      await _books.replaceChapters(bookUrl: bookUrl, chapters: toc);

      // 10. 通知 ReadBook 章节列表已更新（对应原项目 Line 177: ReadBook.onChapterListUpdated）
      ReadBookNotifier.instance?.onChapterListUpdated(book);

      // 11. 添加预下载任务（对应原项目 Line 178）
      await addDownload(source, book);
    } catch (e) {
      // 异常处理（对应原项目 Line 179-187）
      AppLog().put('${book?.name ?? bookUrl} 更新目录失败\n$e', error: e);

      // 这里可能因为时间太长书籍信息已经更改,所以重新获取
      // 对应原项目 Line 183: appDb.bookDao.getBook(book.bookUrl)
      // 使用 book.bookUrl（可能已被 WebBook 修改）而非传入的 bookUrl
      final currentBook = await _books.findByUrl(book?.bookUrl ?? bookUrl);
      if (currentBook != null) {
        currentBook.addType([BookType.updateError]);
        await _books.update(currentBook);
      }
    }
  }

  /// 同步书籍信息（对应原项目 BookExtensions.kt Line 238-251: sync）
  Future<void> _syncBook(Book newBook, Book oldBook) async {
    // 从数据库获取当前书籍的最新信息（对应原项目 Line 239）
    final curBook = await _books.findByUrl(oldBook.bookUrl);
    if (curBook == null) {
      return;
    }

    newBook.durChapterTime = curBook.durChapterTime; // 对应原项目 Line 240
    newBook.durChapterPos = curBook.durChapterPos; // 对应原项目 Line 241

    // 如果章节索引不同，更新章节标题（对应原项目 Line 242-247）
    if (newBook.durChapterIndex != curBook.durChapterIndex) {
      newBook.durChapterIndex = curBook.durChapterIndex;

      // 获取标题替换规则（对应原项目 Line 244）
      final contentProcessor = await ContentProcessor.getAsync(newBook);
      final replaceRules = contentProcessor.getTitleReplaceRules();

      // 获取章节并更新标题（对应原项目 Line 245-247）
      final chapter = await _books.chapterByIndex(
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
  ///
  /// 原项目使用 @Synchronized 保证线程安全，
  /// Dart 单线程模型下无需显式同步。
  ///
  /// 原项目 CacheBook.getOrCreate 是同步方法，
  /// Flutter 中 CacheBookNotifier.getOrCreate 是异步方法（涉及状态更新），
  /// 因此此方法为 async。
  Future<void> addDownload(BookSource source, Book book) async {
    if (AppConfig.instance.preDownloadNum == 0) return;

    // 计算结束章节索引（对应原项目 Line 201-204）
    final endIndex =
        (book.totalChapterNum - 1 <
            book.durChapterIndex + AppConfig.instance.preDownloadNum)
        ? book.totalChapterNum - 1
        : book.durChapterIndex + AppConfig.instance.preDownloadNum;

    // 获取或创建缓存任务，并添加下载任务（对应原项目 Line 205-206）
    final cacheBookNotifier = _getCacheBookNotifier();
    // 先调用 getOrCreate 确保任务存在（对应原项目 CacheBook.getOrCreate(source, book)）
    await cacheBookNotifier.getOrCreate(source, book);
    // 添加下载任务（对应原项目 cacheBook.addDownload(...)）
    await cacheBookNotifier.addDownload(
      book.bookUrl,
      book.durChapterIndex,
      endIndex,
    );
  }

  /// 缓存书籍
  ///
  /// 对应原项目: MainViewModel.kt Line 212-225 (cacheBook)
  ///
  /// 原项目使用 cacheBookJob 跟踪任务，这里使用 _isCacheBookRunning 标志。
  /// 原项目通过 cacheBookJob?.cancel() 取消旧任务，
  /// Dart 中无法直接取消 Future，使用标志位防止重复启动。
  void _cacheBook() {
    if (AppConfig.instance.preDownloadNum == 0) return;

    // 对应原项目 Line 214: cacheBookJob?.cancel()
    // Dart 中无法直接取消 Future，通过标志位防止重复启动
    if (_isCacheBookRunning) return;

    // 标记任务正在运行（对应原项目 Line 215: cacheBookJob = viewModelScope.launch(...)）
    _isCacheBookRunning = true;

    final cacheBookNotifier = _getCacheBookNotifier();

    // 启动异步任务（对应原项目 viewModelScope.launch(upTocPool) { ... }）
    // 不等待，对应原项目 cacheBookJob 在后台运行
    unawaited(
      Future.wait([
            // 子任务1: 工作状态循环（对应原项目 Line 216-222）
            _workingStateLoop(cacheBookNotifier),
            // 子任务2: 启动缓存处理任务（对应原项目 Line 223: CacheBook.startProcessJob(upTocPool)）
            cacheBookNotifier.startProcessJob(),
          ])
          .then((_) {
            // 任务完成后重置标志
            _isCacheBookRunning = false;
          })
          .catchError((e) {
            _isCacheBookRunning = false;
            AppLog().put('缓存书籍出错\n$e', error: e);
          }),
    );
  }

  /// 工作状态循环
  ///
  /// 对应原项目: MainViewModel.kt Line 216-222 (cacheBook 内的 launch 块)
  ///
  /// 有目录更新时不缓存，优先更新目录（现在更多网站限制并发）。
  /// 通过设置工作状态来控制缓存任务的暂停/恢复。
  Future<void> _workingStateLoop(CacheBookNotifier cacheBookNotifier) async {
    // 对应原项目: while (isActive && CacheBook.isRun)
    while (cacheBookNotifier.isAnyRunning) {
      // 对应原项目 Line 219: CacheBook.setWorkingState(waitUpTocBooks.isEmpty() && onUpTocBooks.isEmpty())
      // 有目录更新任务时暂停缓存（workingState=false），无目录更新时恢复缓存（workingState=true）
      cacheBookNotifier.setWorkingState(
        _waitUpTocBooks.isEmpty && _onUpTocBooks.isEmpty,
      );

      // 对应原项目 Line 220: delay(1000)
      await Future.delayed(const Duration(seconds: 1));
    }
  }

  /// 恢复 WebDav 备份
  ///
  /// 对应原项目: MainViewModel.kt (restoreWebDav)
  Future<void> restoreWebDav(String name) async {
    try {
      // 调用 AppWebDav.restore 方法（对应原项目 AppWebDav.restoreWebDav）
      await AppWebDav().restore(name);
    } catch (e) {
      state = state.copyWith(error: e.toString());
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
      await _appDb.httpTTSDao.deleteDefault();

      // 批量插入新的 HTTP TTS 数据（单事务，对应原项目 Line 115）
      await _appDb.httpTTSDao.insertHttpTTS(ttsList: httpTTSList);
    } catch (e) {
      // 原项目无对应日志
    }
  }

  /// 获取 CacheBookNotifier 实例（对应原项目 `object CacheBook` 单例语义）
  ///
  /// 统一走 provider 取 notifier。这里不能手工 `new CacheBookNotifier()`：
  /// Riverpod Notifier 只有被 provider 创建时才会绑定 element，手工实例读写
  /// `state` 会抛 StateError；且它与界面 watch 的不是同一个，会造成状态分裂。
  ///
  /// `cacheBookProvider` 是 keepAlive，`ref.read` 每次返回同一实例，无需本地缓存。
  CacheBookNotifier _getCacheBookNotifier() =>
      ref.read(cacheBookProvider.notifier);
}


