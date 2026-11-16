/// 书籍缓存服务 - 对应原 Android 项目的 CacheBook.kt
///
/// 负责离线缓存章节内容，支持后台缓存和进度跟踪
library;

import 'package:legava/generated/i18n_keys.dart';
import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/helpers/book/book_help.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/utils/app_i18n.dart'; // AppI18n
import 'package:legava/view_models/read_book.dart';
import 'package:legava/view_models/web_book.dart';

part 'cache_book.g.dart';

/// 缓存任务状态（对应原项目 waitDownloadSet/onDownloadSet）
enum CacheStatus {
  waiting, // 等待中（在 waitDownloadSet 中）
  caching, // 缓存中（在 onDownloadSet 中）
  completed, // 已完成
  failed, // 失败
  paused, // 已暂停
  canceled, // 已取消
}

/// 缓存任务（对应原项目 CacheBookModel）
class CacheTask {
  /// 书源
  final BookSource bookSource;

  /// 书籍
  final Book book;

  /// 等待下载的章节索引集合（对应原项目 waitDownloadSet）
  final Set<int> waitDownloadSet;

  /// 正在下载的章节索引集合（对应原项目 onDownloadSet）
  final Set<int> onDownloadSet;

  /// 当前缓存的章节索引
  int currentIndex;

  /// 已缓存的章节数
  int cachedCount;

  /// 缓存状态
  CacheStatus status;

  /// 错误信息
  String? error;

  /// 开始时间
  final DateTime? startTime;

  /// 完成时间
  DateTime? endTime;

  /// 是否已停止（对应原项目 isStopped）
  bool isStopped;

  /// 是否正在重试（对应原项目 waitingRetry）
  bool waitingRetry;

  /// 是否正在加载（对应原项目 isLoading）
  bool isLoading;

  CacheTask({
    required this.bookSource,
    required this.book,
    Set<int>? waitDownloadSet,
    Set<int>? onDownloadSet,
    this.currentIndex = 0,
    this.cachedCount = 0,
    this.status = CacheStatus.waiting,
    this.error,
    this.startTime,
    this.endTime,
    this.isStopped = false,
    this.waitingRetry = false,
    this.isLoading = false,
  }) : waitDownloadSet = waitDownloadSet ?? <int>{},
       onDownloadSet = onDownloadSet ?? <int>{};

  /// 获取等待下载的数量（对应原项目 waitCount）
  int get waitCount => waitDownloadSet.length;

  /// 获取正在下载的数量（对应原项目 onDownloadCount）
  int get onDownloadCount => onDownloadSet.length;

  /// 是否正在运行（对应原项目 isRun）
  bool get isRun =>
      waitDownloadSet.isNotEmpty || onDownloadSet.isNotEmpty || isLoading;

  /// 是否已停止（对应原项目 isStop）
  bool get isStop => isStopped || (!isRun && !waitingRetry);

  /// 设置加载中状态（对应原项目 setLoading）
  void setLoading() {
    isLoading = true;
  }

  /// 停止缓存（对应原项目 stop）
  void stop() {
    waitDownloadSet.clear();
    isStopped = true;
    isLoading = false;
  }

  /// 添加下载任务（对应原项目 addDownload）
  void addDownload(int start, int end) {
    isStopped = false;
    for (int i = start; i <= end; i++) {
      if (!onDownloadSet.contains(i)) {
        waitDownloadSet.add(i);
      }
    }
    isLoading = false;
  }

  /// 下载成功回调（对应原项目 onSuccess）
  void onSuccess(BookChapter chapter) {
    onDownloadSet.remove(chapter.index);
    cachedCount++;
  }

  /// 下载错误前置处理（对应原项目 onPreError）
  void onPreError(BookChapter chapter) {
    waitingRetry = true;
    onDownloadSet.remove(chapter.index);
  }

  /// 下载错误后置处理（对应原项目 onPostError）
  void onPostError(BookChapter chapter, int retryCount) {
    // 重试3次（对应原项目 Line 271）
    if (retryCount < 3 && !isStopped) {
      waitDownloadSet.add(chapter.index);
    }
    waitingRetry = false;
  }

  /// 下载错误处理（对应原项目 onError）
  void onError(BookChapter chapter, int retryCount) {
    onPreError(chapter);
    onPostError(chapter, retryCount);
  }

  /// 下载取消处理（对应原项目 onCancel）
  void onCancel(int index) {
    onDownloadSet.remove(index);
    if (!isStopped) {
      waitDownloadSet.add(index);
    }
  }

  /// 下载完成处理（对应原项目 onFinally）
  void onFinally() {
    // 如果队列为空，标记为完成
    if (waitDownloadSet.isEmpty && onDownloadSet.isEmpty) {
      status = CacheStatus.completed;
      endTime = DateTime.now();
    }
  }
}

/// 缓存服务状态（对应原项目 cacheBookMap）
class CacheBookState {
  /// 所有缓存任务（bookUrl -> CacheTask）
  final Map<String, CacheTask> cacheBookMap;

  /// 是否正在运行
  final bool isRunning;

  /// 最大并发数（对应原项目 AppConfig.threadCount）
  final int maxConcurrent;

  /// 成功下载的章节集合（对应原项目 successDownloadSet）
  final Set<String> successDownloadSet;

  /// 错误下载的章节映射（对应原项目 errorDownloadMap）
  final Map<String, int> errorDownloadMap;

  /// 错误信息
  final String? error;

  CacheBookState({
    Map<String, CacheTask>? cacheBookMap,
    bool? isRunning,
    int? maxConcurrent,
    Set<String>? successDownloadSet,
    Map<String, int>? errorDownloadMap,
    this.error,
  }) : cacheBookMap = cacheBookMap ?? {},
       isRunning = isRunning ?? false,
       maxConcurrent = maxConcurrent ?? 3,
       successDownloadSet = successDownloadSet ?? {},
       errorDownloadMap = errorDownloadMap ?? {};

  CacheBookState copyWith({
    Map<String, CacheTask>? cacheBookMap,
    bool? isRunning,
    int? maxConcurrent,
    Set<String>? successDownloadSet,
    Map<String, int>? errorDownloadMap,
    String? error,
  }) {
    return CacheBookState(
      cacheBookMap: cacheBookMap ?? this.cacheBookMap,
      isRunning: isRunning ?? this.isRunning,
      maxConcurrent: maxConcurrent ?? this.maxConcurrent,
      successDownloadSet: successDownloadSet ?? this.successDownloadSet,
      errorDownloadMap: errorDownloadMap ?? this.errorDownloadMap,
      error: error,
    );
  }

  /// 获取下载摘要（对应原项目 downloadSummary）
  String get downloadSummary {
    int onDownloadCount = 0;
    int waitCount = 0;

    for (final task in cacheBookMap.values) {
      onDownloadCount += task.onDownloadCount;
      waitCount += task.waitCount;
    }

    return AppI18n.tFormat('download_status_format', [
      onDownloadCount,
      waitCount,
      errorDownloadMap.length,
      successDownloadSet.length,
    ]);
  }

  /// 是否正在运行（对应原项目 isRun）
  bool get isAnyRunning {
    for (final task in cacheBookMap.values) {
      if (task.isRun) {
        return true;
      }
    }
    return false;
  }

  /// 获取总等待数量（对应原项目 waitCount）
  int get totalWaitCount {
    int count = 0;
    for (final task in cacheBookMap.values) {
      count += task.waitCount;
    }
    return count;
  }

  /// 获取总正在下载数量（对应原项目 onDownloadCount）
  int get totalOnDownloadCount {
    int count = 0;
    for (final task in cacheBookMap.values) {
      count += task.onDownloadCount;
    }
    return count;
  }
}

/// 缓存服务 Notifier（对应原项目 CacheBook object）
///
/// 对齐原项目 `object CacheBook` 单例语义：通过 [instance] 静态 getter
/// 暴露当前活动实例，供 MainViewModel、ReadBookNotifier 等模块共享状态。
@Riverpod(keepAlive: true)
class CacheBookNotifier extends _$CacheBookNotifier {
  /// 当前活动实例（对应原项目 CacheBook object 的全局单例）
  static CacheBookNotifier? _instance;

  /// 获取当前活动的 CacheBookNotifier 实例（对应原项目 CacheBook 全局访问）
  ///
  /// 在 Riverpod 创建 CacheBookNotifier 时自动设置，dispose 时自动清除。
  /// 供 ReadBookNotifier、MainViewModel 等外部模块访问同一实例。
  static CacheBookNotifier? get instance => _instance;

  /// 工作状态（对应原项目 `workingState: MutableStateFlow<Boolean>`）
  ///
  /// true: 允许缓存任务执行；false: 暂停缓存任务（有目录更新时优先更新目录）。
  /// 通过 [setWorkingState] 修改，[startProcessJob] 在每轮迭代中检查此状态。
  bool _workingState = true;

  /// 工作状态恢复 Completer
  ///
  /// 当 _workingState 为 false 时，此 Completer 用于暂停 startProcessJob 的迭代，
  /// 直到 setWorkingState(true) 被调用将其 complete。
  Completer<void>? _workingStateCompleter;

  @override
  CacheBookState build() {
    _instance = this;
    // 原 dispose()：Notifier 无 dispose 可覆写，改为注册销毁回调
    ref.onDispose(() {
      if (_instance == this) {
        _instance = null;
      }
    });
    return CacheBookState();
  }

  /// 是否有任务正在运行（对外暴露 state.isAnyRunning）
  ///
  /// Notifier 的 state 是受保护成员，跨 notifier 直接读会触发
  /// invalid_use_of_protected_member，统一走此 getter。
  bool get isAnyRunning => state.isAnyRunning;

  /// 设置工作状态（对应原项目 CacheBook.setWorkingState Line 123-125）
  ///
  /// [value] true: 恢复缓存任务；false: 暂停缓存任务（优先更新目录）
  void setWorkingState(bool value) {
    if (_workingState == value) return;
    _workingState = value;
    if (value) {
      // 恢复执行：complete 暂停中的 Completer
      final completer = _workingStateCompleter;
      _workingStateCompleter = null;
      if (completer != null && !completer.isCompleted) {
        completer.complete();
      }
    } else {
      // 暂停执行：创建新的 Completer 供 await
      _workingStateCompleter = Completer<void>();
    }
  }

  /// 等待工作状态恢复（对应原项目 workingState.first { it }）
  ///
  /// 当工作状态为 false 时暂停调用方，直到 setWorkingState(true) 被调用。
  Future<void> waitForWorkingState() async {
    if (_workingState) return;
    final completer = _workingStateCompleter;
    if (completer != null && !completer.isCompleted) {
      await completer.future;
    }
  }

  /// 获取或创建缓存任务（对应原项目 getOrCreate Line 50-64）
  Future<CacheTask?> getOrCreateByBookUrl(String bookUrl) async {
    // 1. 获取书籍
    final book = await appDb.bookDao.getBook(bookUrl);
    if (book == null) return null;

    // 2. 获取书源
    final bookSource = await appDb.bookSourceDao.getBookSource(book.origin);
    if (bookSource == null) return null;

    // 3. 更新书源（对应原项目 updateBookSource）
    _updateBookSource(bookSource);

    // 4. 检查是否已存在
    var cacheTask = state.cacheBookMap[bookUrl];
    if (cacheTask != null) {
      // 存在时更新，书源可能会变化，必须更新
      cacheTask = CacheTask(
        bookSource: bookSource,
        book: book,
        waitDownloadSet: cacheTask.waitDownloadSet,
        onDownloadSet: cacheTask.onDownloadSet,
        currentIndex: cacheTask.currentIndex,
        cachedCount: cacheTask.cachedCount,
        status: cacheTask.status,
        startTime: cacheTask.startTime,
        isStopped: cacheTask.isStopped,
        waitingRetry: cacheTask.waitingRetry,
        isLoading: cacheTask.isLoading,
      );

      final updatedMap = Map<String, CacheTask>.from(state.cacheBookMap);
      updatedMap[bookUrl] = cacheTask;
      state = state.copyWith(cacheBookMap: updatedMap);

      return cacheTask;
    }

    // 5. 创建新任务
    cacheTask = CacheTask(
      bookSource: bookSource,
      book: book,
      startTime: DateTime.now(),
    );

    final updatedMap = Map<String, CacheTask>.from(state.cacheBookMap);
    updatedMap[bookUrl] = cacheTask;
    state = state.copyWith(cacheBookMap: updatedMap);

    return cacheTask;
  }

  /// 获取或创建缓存任务（对应原项目 getOrCreate Line 67-79）
  Future<CacheTask> getOrCreate(BookSource bookSource, Book book) async {
    // 更新书源
    _updateBookSource(bookSource);

    // 检查是否已存在
    var cacheTask = state.cacheBookMap[book.bookUrl];
    if (cacheTask != null) {
      // 存在时更新
      cacheTask = CacheTask(
        bookSource: bookSource,
        book: book,
        waitDownloadSet: cacheTask.waitDownloadSet,
        onDownloadSet: cacheTask.onDownloadSet,
        currentIndex: cacheTask.currentIndex,
        cachedCount: cacheTask.cachedCount,
        status: cacheTask.status,
        startTime: cacheTask.startTime,
        isStopped: cacheTask.isStopped,
        waitingRetry: cacheTask.waitingRetry,
        isLoading: cacheTask.isLoading,
      );

      final updatedMap = Map<String, CacheTask>.from(state.cacheBookMap);
      updatedMap[book.bookUrl] = cacheTask;
      state = state.copyWith(cacheBookMap: updatedMap);

      return cacheTask;
    }

    // 创建新任务
    cacheTask = CacheTask(
      bookSource: bookSource,
      book: book,
      startTime: DateTime.now(),
    );

    final updatedMap = Map<String, CacheTask>.from(state.cacheBookMap);
    updatedMap[book.bookUrl] = cacheTask;
    state = state.copyWith(cacheBookMap: updatedMap);

    return cacheTask;
  }

  /// 更新所有任务的书源（对应原项目 updateBookSource Line 81-88）
  void _updateBookSource(BookSource newBookSource) {
    final updatedMap = <String, CacheTask>{};

    for (final entry in state.cacheBookMap.entries) {
      final task = entry.value;
      if (task.bookSource.bookSourceUrl == newBookSource.bookSourceUrl) {
        // 更新书源
        final updatedTask = CacheTask(
          bookSource: newBookSource,
          book: task.book,
          waitDownloadSet: task.waitDownloadSet,
          onDownloadSet: task.onDownloadSet,
          currentIndex: task.currentIndex,
          cachedCount: task.cachedCount,
          status: task.status,
          startTime: task.startTime,
          endTime: task.endTime,
          isStopped: task.isStopped,
          waitingRetry: task.waitingRetry,
          isLoading: task.isLoading,
        );
        updatedMap[entry.key] = updatedTask;
      } else {
        updatedMap[entry.key] = task;
      }
    }

    state = state.copyWith(cacheBookMap: updatedMap);
  }

  /// 添加下载任务（对应原项目 addDownload Line 239-249）
  Future<void> addDownload(String bookUrl, int start, int end) async {
    final task = state.cacheBookMap[bookUrl];
    if (task == null) return;

    task.addDownload(start, end);

    final updatedMap = Map<String, CacheTask>.from(state.cacheBookMap);
    updatedMap[bookUrl] = task;
    state = state.copyWith(cacheBookMap: updatedMap);
  }

  /// 停止缓存任务（对应原项目 stop Line 230-236）
  void stop(String bookUrl) {
    final task = state.cacheBookMap[bookUrl];
    if (task == null) return;

    task.stop();

    final updatedMap = Map<String, CacheTask>.from(state.cacheBookMap);
    updatedMap[bookUrl] = task;
    state = state.copyWith(cacheBookMap: updatedMap);
  }

  /// 关闭所有缓存任务（对应原项目 close Line 116-121）
  void close() {
    // 停止所有任务
    for (final task in state.cacheBookMap.values) {
      task.stop();
    }

    // 清空映射
    state = CacheBookState(
      cacheBookMap: {},
      successDownloadSet: {},
      errorDownloadMap: {},
    );
  }

  /// 清除状态
  void clear() {
    state = CacheBookState();
  }

  /// 启动缓存处理任务（对应原项目 CacheBook.startProcessJob Line 127-154）
  ///
  /// 使用并发处理所有等待下载的章节
  /// 并发数由 AppConfig.threadCount 控制（对应原项目 onEachParallel）
  Future<void> startProcessJob() async {
    if (state.cacheBookMap.isEmpty) return;

    // 设置工作状态为 true（对应原项目 Line 128）
    state = state.copyWith(isRunning: true);

    // 启用 wakelock 防止应用休眠（对应原项目 CacheBookService 前台服务）
    unawaited(WakelockPlus.enable());

    // 发送下载状态事件（对应原项目 onStart）
    postEvent(EventBus.upDownloadState, '');

    try {
      // 获取并发数（对应原项目 AppConfig.threadCount）
      final maxConcurrent = AppConfig.instance.threadCount;

      // 使用并发池处理下载任务（对应原项目 onEachParallel(threadCount)）
      final activeDownloads = <Completer<void>>[];
      final semaphore = _Semaphore(maxConcurrent);

      // 循环处理所有缓存任务（对应原项目 Line 130-144）
      while (state.cacheBookMap.isNotEmpty) {
        // 对应原项目 Line 138: workingState.first { it }
        // 工作状态为 false 时暂停（有目录更新时优先更新目录）
        await waitForWorkingState();
        if (!ref.mounted) return;

        var hasTask = false;

        // 遍历所有缓存任务（对应原项目 Line 133-139）
        for (final entry in state.cacheBookMap.entries) {
          final bookUrl = entry.key;
          final task = entry.value;

          // 如果任务没有正在加载且有等待下载的任务
          if (!task.isLoading && task.waitDownloadSet.isNotEmpty) {
            hasTask = true;

            // 获取下一个要下载的章节索引
            final chapterIndex = task.waitDownloadSet.first;

            // 标记为加载中
            task.setLoading();
            task.onDownloadSet.add(chapterIndex);
            task.waitDownloadSet.remove(chapterIndex);

            // 更新状态
            final updatedMap = Map<String, CacheTask>.from(state.cacheBookMap);
            updatedMap[bookUrl] = task;
            state = state.copyWith(cacheBookMap: updatedMap);

            // 使用 Completer 跟踪下载任务完成状态
            final completer = Completer<void>();
            activeDownloads.add(completer);

            // 并发下载章节（对应原项目 Line 147-149: onEachParallel）
            unawaited(
              _concurrentDownload(
                semaphore,
                bookUrl,
                chapterIndex,
              ).whenComplete(() {
                if (!completer.isCompleted) {
                  completer.complete();
                }
              }),
            );
          }
        }

        // 清理已完成的下载任务（通过 Completer.isCompleted 同步判断）
        activeDownloads.removeWhere((c) => c.isCompleted);

        // 如果没有任务，等待 1 秒（对应原项目 Line 141-143）
        if (!hasTask) {
          await Future.delayed(const Duration(seconds: 1));
        } else {
          // 短暂延迟，避免 CPU 占用过高
          await Future.delayed(const Duration(milliseconds: 100));
        }

        // 如果活跃下载数达到上限，等待其中一个完成
        if (activeDownloads.length >= maxConcurrent) {
          await Future.any(activeDownloads.map((c) => c.future));
        }
      }

      // 等待所有剩余下载完成
      if (activeDownloads.isNotEmpty) {
        await Future.wait(activeDownloads.map((c) => c.future));
      }
    } finally {
      // 设置工作状态为 false（对应原项目 onCompletion）
      state = state.copyWith(isRunning: false);

      // 禁用 wakelock（对应原项目停止前台服务）
      unawaited(WakelockPlus.disable());

      // 发送下载状态事件（对应原项目 onCompletion）
      postEvent(EventBus.upDownloadState, '');
    }
  }

  /// 并发下载章节（通过信号量控制并发数）
  Future<void> _concurrentDownload(
    _Semaphore semaphore,
    String bookUrl,
    int chapterIndex,
  ) async {
    await semaphore.acquire();
    try {
      await _downloadChapter(bookUrl, chapterIndex);
    } finally {
      semaphore.release();
    }
  }

  /// 下载单个章节（内部方法）
  Future<void> _downloadChapter(String bookUrl, int chapterIndex) async {
    final task = state.cacheBookMap[bookUrl];
    if (task == null) return;

    try {
      // 获取章节信息
      final chapter = await appDb.bookChapterDao.getChapterByIndex(
        bookUrl,
        chapterIndex,
      );
      if (chapter == null) {
        task.onError(
          BookChapter(index: chapterIndex, title: AppI18n.t('unknown_chapter')),
          0,
        );
        return;
      }

      // 调用 download 方法下载章节内容
      await download(bookUrl, chapter);
    } catch (e) {
      AppLog().put('下载章节失败', error: e);

      // 错误处理
      final chapter = BookChapter(
        index: chapterIndex,
        title: AppI18n.t('unknown_chapter'),
      );
      task.onError(chapter, 0);

      // 更新状态
      final updatedMap = Map<String, CacheTask>.from(state.cacheBookMap);
      updatedMap[bookUrl] = task;
      state = state.copyWith(cacheBookMap: updatedMap);
    }
  }

  /// 下载章节（对应原项目 CacheTask.downloadAwait Line 381-403）
  ///
  /// [bookUrl] 书籍 URL
  /// [chapter] 章节对象
  /// 返回：章节内容字符串
  /// 通过任务对象下载章节（避免状态同步问题）
  Future<String> downloadByTask(CacheTask task, BookChapter chapter) async {
    return _downloadInternal(task, chapter);
  }

  Future<String> download(String bookUrl, BookChapter chapter) async {
    final task = state.cacheBookMap[bookUrl];
    if (task == null) {
      return AppI18n.t('cache_task_not_found');
    }
    return _downloadInternal(task, chapter);
  }

  /// 内部下载方法
  Future<String> _downloadInternal(CacheTask task, BookChapter chapter) async {
    final bookUrl = task.book.bookUrl;

    // 1. 同步检查是否已在下载（对应原项目 Line 382-385）
    if (task.onDownloadSet.contains(chapter.index)) {
      return AppI18n.t('chapter_already_downloading');
    }

    // 2. 检查是否是卷名章节（对应原项目 L322-327）
    // 卷名章节不需要下载正文，发送 SAVE_CONTENT 事件通知 UI 更新缓存状态
    if (chapter.isVolume) {
      // 发送 SAVE_CONTENT 事件（对应原项目 postEvent(EventBus.SAVE_CONTENT, Pair(book, chapter))）
      postEvent(EventBus.saveContent, {'book': task.book, 'chapter': chapter});
      // 修正下载计数：从等待列表移除
      task.waitDownloadSet.remove(chapter.index);

      final updatedMap0 = Map<String, CacheTask>.from(state.cacheBookMap);
      updatedMap0[bookUrl] = task;
      state = state.copyWith(cacheBookMap: updatedMap0);

      return '';
    }

    // 3. 检查图片内容是否完整（对应原项目 L328-331）
    // 如果正文和图片都已缓存，直接返回缓存正文。
    //
    // 注意：hasImageContent() 对“纯文本、无图片”的章节也会返回 true，
    // 因此这里绝不能直接 return ''——那会让所有已缓存章节都变成
    // “[内容为空]”。必须把缓存正文读出来返回。
    if (await BookHelp.hasImageContent(task.book, chapter)) {
      final cachedContent = await BookHelp.getContent(task.book, chapter);
      if (cachedContent != null && cachedContent.isNotEmpty) {
        task.waitDownloadSet.remove(chapter.index);

        final updatedMap0 = Map<String, CacheTask>.from(state.cacheBookMap);
        updatedMap0[bookUrl] = task;
        state = state.copyWith(cacheBookMap: updatedMap0);

        _downloadFinish(task.book, chapter, cachedContent);
        return cachedContent;
      }
    }

    // 4. 添加到正在下载集合（对应原项目 Line 383-384）
    task.onDownloadSet.add(chapter.index);
    task.waitDownloadSet.remove(chapter.index);

    final updatedMap = Map<String, CacheTask>.from(state.cacheBookMap);
    updatedMap[bookUrl] = task;
    state = state.copyWith(cacheBookMap: updatedMap);

    try {
      // 5. 检查是否已有内容（对应原项目 L334-354）
      // 已有内容则只下载图片，不重新获取正文
      if (await BookHelp.hasContent(task.book, chapter)) {
        final cachedContent = await BookHelp.getContent(task.book, chapter);
        if (cachedContent != null && cachedContent.isNotEmpty) {
          // 只下载图片（对应原项目 BookHelp.saveImages(bookSource, book, chapter, it, 1)）
          await BookHelp.saveImages(
            task.bookSource,
            task.book,
            chapter,
            cachedContent,
            concurrency: 1,
          );

          // 下载成功处理
          task.onSuccess(chapter);

          // 更新成功下载集合（对应原项目 ReadBook.downloadedChapters）
          final successSet = <String>{...state.successDownloadSet};
          successSet.add('${chapter.bookUrl}_${chapter.index}');

          // 从错误集合中移除（对应原项目 ReadBook.downloadFailChapters.remove）
          final errorMap = Map<String, int>.from(state.errorDownloadMap);
          errorMap.remove('${chapter.bookUrl}_${chapter.index}');

          final updatedMapCached = Map<String, CacheTask>.from(
            state.cacheBookMap,
          );
          updatedMapCached[bookUrl] = task;
          state = state.copyWith(
            cacheBookMap: updatedMapCached,
            successDownloadSet: successSet,
            errorDownloadMap: errorMap,
          );

          // 通知 ReadBook 内容加载完成（对应原项目 downloadFinish）
          _downloadFinish(task.book, chapter, cachedContent);

          return cachedContent;
        }
        // 空缓存文件：当作未缓存，继续走下面的书源下载。
      }

      // 6. 调用 WebBook 获取内容（对应原项目 Line 387）
      final content = await WebBook.getContentAwait(
        task.bookSource,
        task.book,
        chapter,
      );

      // 7. 下载成功（对应原项目 Line 388-390）
      task.onSuccess(chapter);

      // 8. 更新成功下载集合（对应原项目 ReadBook.downloadedChapters）
      final successSet = <String>{...state.successDownloadSet};
      successSet.add('${chapter.bookUrl}_${chapter.index}');

      // 9. 从错误集合中移除（对应原项目 ReadBook.downloadFailChapters.remove）
      final errorMap = Map<String, int>.from(state.errorDownloadMap);
      errorMap.remove('${chapter.bookUrl}_${chapter.index}');

      final updatedMap2 = Map<String, CacheTask>.from(state.cacheBookMap);
      updatedMap2[bookUrl] = task;
      state = state.copyWith(
        cacheBookMap: updatedMap2,
        successDownloadSet: successSet,
        errorDownloadMap: errorMap,
      );

      // 通知 ReadBook 内容加载完成（对应原项目 downloadFinish L443-456）
      _downloadFinish(task.book, chapter, content);

      return content;
    } catch (e) {
      // 10. 下载失败（对应原项目 Line 392-399）

      // 11. 检查是否是取消异常（对应原项目 Line 393-395）
      if (e is Exception && e.toString().contains('cancelled')) {
        task.onCancel(chapter.index);
      } else {
        // 12. 获取重试次数（对应原项目 Line 397-398）
        final chapterKey = '${chapter.bookUrl}_${chapter.index}';
        final retryCount = state.errorDownloadMap[chapterKey] ?? 0;

        // 13. 错误前置处理（对应原项目 onPreError）
        task.onPreError(chapter);

        // 14. 错误重试延迟（对应原项目 L269-280: delay(1000)）
        // 出现错误等待一秒后重新加入待下载列表
        await Future.delayed(const Duration(seconds: 1));

        // 15. 错误后置处理（对应原项目 onPostError）
        task.onPostError(chapter, retryCount);

        // 16. 更新错误集合（对应原项目 Line 397-398）
        final errorMap = Map<String, int>.from(state.errorDownloadMap);
        errorMap[chapterKey] = retryCount + 1;

        final updatedMap3 = Map<String, CacheTask>.from(state.cacheBookMap);
        updatedMap3[bookUrl] = task;
        state = state.copyWith(
          cacheBookMap: updatedMap3,
          errorDownloadMap: errorMap,
        );

        // 通知 ReadBook 下载失败（对应原项目 downloadFinish with error message L371）
        _downloadFinish(
          task.book,
          chapter,
          I18nFmt.getContentFailedArg(e),
        );
      }

      return I18nFmt.getContentFailed(e);
    } finally {
      // 17. 完成处理（对应原项目 Line 400-402）
      task.onFinally();

      final updatedMap4 = Map<String, CacheTask>.from(state.cacheBookMap);
      updatedMap4[bookUrl] = task;
      state = state.copyWith(cacheBookMap: updatedMap4);

      // 18. 发送 UP_DOWNLOAD 事件（对应原项目 postEvent(EventBus.UP_DOWNLOAD, book.bookUrl)）
      postEvent(EventBus.upDownload, bookUrl);
    }
  }

  /// 下载完成通知 ReadBook（对应原项目 CacheBookModel.downloadFinish L443-456）
  ///
  /// 当下载完成后，如果当前正在阅读同一本书，通知 ReadBook 内容已加载完成
  ///
  /// [book] 书籍实体
  /// [chapter] 章节实体
  /// [content] 章节内容
  /// [resetPageOffset] 是否重置页面偏移
  void _downloadFinish(
    Book book,
    BookChapter chapter,
    String content, {
    bool resetPageOffset = false,
  }) {
    // 检查 ReadBook 是否正在阅读同一本书（对应原项目 ReadBook.book?.bookUrl == book.bookUrl）
    final readBook = ReadBookNotifier.instance;
    if (readBook == null) return;
    if (readBook.book?.bookUrl != book.bookUrl) return;

    // 通知 ReadBook 内容加载完成（对应原项目 ReadBook.contentLoadFinish）
    // 调用公共 contentLoadFinish，将 book/chapter/content 传递给阅读器
    // 进行 TextChapter 构建、状态更新、进度保存等完整处理
    unawaited(
      readBook.contentLoadFinish(
        book,
        chapter,
        content,
        resetPageOffset: resetPageOffset,
      ),
    );
  }
}

/// 简单信号量实现（用于并发控制）
///
/// 对应原项目 Kotlin 的 Semaphore 和 onEachParallel 的并发控制
class _Semaphore {
  final int _maxCount;
  int _currentCount = 0;
  final _waitQueue = <Completer<void>>[];

  _Semaphore(this._maxCount);

  /// 获取许可（对应原项目 Semaphore.acquire）
  Future<void> acquire() async {
    if (_currentCount < _maxCount) {
      _currentCount++;
      return;
    }
    // 等待有许可释放
    final completer = Completer<void>();
    _waitQueue.add(completer);
    await completer.future;
  }

  /// 释放许可（对应原项目 Semaphore.release）
  void release() {
    if (_waitQueue.isNotEmpty) {
      final completer = _waitQueue.removeAt(0);
      completer.complete();
    } else {
      _currentCount--;
    }
  }
}
