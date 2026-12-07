part of 'read_book.dart';

/// 预下载组（对应原项目 ReadBook.downloadIndex / preDownload / cancelPreDownloadTask）
///
/// 从 `read_book.dart` 拆出：整组字段 + 方法原样搬移，仅包一层 mixin。
/// 约束在生成的 [_\$ReadBookNotifier] 上，因此 `state`、`ref` 与类的私有成员
/// 都能直接访问（同 library，且 mixin 的 on 类型是子类，不触发 protected 告警）。
///
/// 注意：mixin 的 `on` 只能约束到**父类**（这里是 `_\$ReadBookNotifier`），
/// 不能写 `on ReadBookNotifier`——那样 `class X extends _\$X with M` 会因
/// `_\$X` 不是 `ReadBookNotifier` 的子类型而报 on-constraint 冲突。
mixin _ReadBookPreDownloadMixin on _$ReadBookNotifier {
  // ---- 由 ReadBookNotifier 提供（本 mixin 只声明，实现留在母类）----
  // on 约束是父类 `_$ReadBookNotifier`，看不到子类 ReadBookNotifier 的成员，
  // 故在此声明为抽象成员；母类的字段/方法会自然满足它们。
  CacheBookNotifier get _cacheBookNotifier;

  Future<void> upToc();

  Set<int> get _loadingChapters; // 由 ReadBookNotifier 提供

  /// 已下载的章节索引集合（对应原项目 downloadedChapters Line 91）
  final Set<int> _downloadedChapters = {};

  /// 下载失败的章节索引集合（对应原项目 downloadFailChapters Line 92）
  final Map<int, int> _downloadFailChapters = {};

  /// 下载作用域（对应原项目 downloadScope Line 94）
  ///
  /// 使用 Completer 模拟 CoroutineScope，用于管理所有下载任务的取消
  Completer<void>? _downloadScopeCompleter;
  bool get _isDownloadScopeActive =>
      _downloadScopeCompleter != null && !_downloadScopeCompleter!.isCompleted;

  /// 预下载信号量（对应原项目 preDownloadSemaphore Line 95）
  ///
  /// 限制并发下载数为 2
  static const int _maxConcurrentDownloads = 2;
  int _activeDownloads = 0;
  final List<Completer<void>> _downloadQueue = [];

  /// 预下载任务 Completer（对应原项目 preDownloadTask Line 90）
  Completer<void>? _preDownloadTaskCompleter;

  /// 获取已下载的章节集合
  Set<int> get downloadedChapters => _downloadedChapters;

  /// 获取下载失败的章节集合
  Map<int, int> get downloadFailChapters => _downloadFailChapters;

  /// 取消所有下载任务（对应原项目 downloadScope.coroutineContext.cancelChildren）
  void _cancelAllDownloads() {
    if (_isDownloadScopeActive) {
      _downloadScopeCompleter?.complete();
      _downloadScopeCompleter = null;
    }
    // 清空队列
    for (final completer in _downloadQueue) {
      if (!completer.isCompleted) {
        completer.completeError(Exception('下载已取消'));
      }
    }
    _downloadQueue.clear();
    _activeDownloads = 0;
  }

  /// 信号量控制：等待可用下载槽位（对应原项目 preDownloadSemaphore.acquire）
  ///
  /// 当并发下载数达到上限时，将任务加入队列等待
  Future<void> _acquireDownloadSlot() async {
    if (_activeDownloads < _maxConcurrentDownloads) {
      _activeDownloads++;
      return;
    }

    // 当前并发数已达上限，加入队列等待
    final completer = Completer<void>();
    _downloadQueue.add(completer);
    await completer.future;
    _activeDownloads++;
  }

  /// 信号量控制：释放下载槽位（对应原项目 preDownloadSemaphore.release）
  void _releaseDownloadSlot() {
    _activeDownloads--;

    // 如果队列中有等待的任务，唤醒第一个
    if (_downloadQueue.isNotEmpty) {
      final nextCompleter = _downloadQueue.removeAt(0);
      if (!nextCompleter.isCompleted) {
        nextCompleter.complete();
      }
    }
  }

  /// 预下载章节（对应原项目 ReadBook.downloadIndex Line 89-105）
  ///
  /// [index] 章节索引
  Future<void> preDownloadChapter(int index) async {
    if (state.book == null || index < 0) return;

    final book = state.book!;

    // 检查是否超出章节范围（对应原项目 Line 91-94）
    if (index >= state.chapterList.length) {
      // 尝试刷新目录
      await upToc();
      return;
    }

    final chapter = state.chapterList[index];

    // 检查是否已有内容（对应原项目 Line 97-98）
    if (_downloadedChapters.contains(index)) {
      return;
    }

    // 延迟 1 秒（对应原项目 Line 100）
    await Future.delayed(const Duration(seconds: 1));

    // 检查是否已在加载中（对应原项目 Line 101-103）
    if (_loadingChapters.contains(index)) {
      return;
    }

    _loadingChapters.add(index);

    try {
      // 获取信号量槽位（对应原项目 Line 102）
      await _acquireDownloadSlot();

      try {
        // 调用 CacheBook 下载（对应原项目 downloadIndex）
        await _cacheBookNotifier.download(book.bookUrl, chapter);

        // 标记为已下载
        _downloadedChapters.add(index);
        _downloadFailChapters.remove(index);
      } finally {
        // 释放信号量槽位
        _releaseDownloadSlot();
      }
    } catch (e) {
      // 记录失败次数
      _downloadFailChapters[index] = (_downloadFailChapters[index] ?? 0) + 1;
    } finally {
      _loadingChapters.remove(index);
    }
  }

  /// 批量预下载章节（对应原项目 MainViewModel.addDownload Line 199-207）
  ///
  /// [startIndex] 起始章节索引
  /// [endIndex] 结束章节索引
  /// [preDownloadNum] 预下载数量（对应 AppConfig.preDownloadNum）
  Future<void> batchPreDownload({
    required int startIndex,
    required int endIndex,
    int preDownloadNum = 5,
  }) async {
    if (state.book == null) return;

    final book = state.book!;

    // 计算结束索引（对应原项目 Line 201-204）
    final actualEndIndex = (endIndex < 0)
        ? book.lastChapterIndex
        : (endIndex < book.lastChapterIndex ? endIndex : book.lastChapterIndex);

    // 逐个预下载（对应原项目 Line 205-206）
    for (var i = startIndex; i <= actualEndIndex; i++) {
      // 限制预下载数量
      if (i > startIndex + preDownloadNum) break;

      await preDownloadChapter(i);
    }
  }

  /// 批量预取（对应上游 ReadBook.preDownloadBatch）
  ///
  /// 书源声明了批量正文（contentBatch / JS 源 getContentBatch）时，一次请求
  /// 预取多章：书源在规则里调用 `java.cacheContent` 回存，返回的是**未回存**
  /// 的章节，这些章节留给下面的单章预下载兜底。
  Future<void> _preDownloadBatch(Book book) async {
    final source = await appDb.bookSourceDao.getBookSource(book.origin);
    if (source == null || !source.supportContentBatch()) return;

    final batchSize = source.contentBatchSize();
    if (batchSize <= 1) return;

    final durChapterIndex = state.durChapterIndex;
    final chapterSize = state.chapterList.length;
    if (chapterSize <= 0) return;

    final preDownloadNum = AppConfig.instance.preDownloadNum;
    // 对应上游：min(durChapterIndex + preDownloadNum, chapterSize)
    // 与 max(durChapterIndex - min(5, preDownloadNum), 0)
    final maxChapterIndex = math.min(
      durChapterIndex + preDownloadNum,
      chapterSize - 1,
    );
    final minChapterIndex = math.max(
      durChapterIndex - math.min(5, preDownloadNum),
      0,
    );

    // 先向后、再向前（上游顺序：(dur+2..max) + (dur-2 downTo min)）
    final indexes = <int>[
      for (var i = durChapterIndex + 2; i <= maxChapterIndex; i++) i,
      for (var i = durChapterIndex - 2; i >= minChapterIndex; i--) i,
    ];

    final pending = <BookChapter>[];
    for (final index in indexes) {
      if (index < 0 || index > chapterSize - 1) continue;
      if (_downloadedChapters.contains(index)) continue;
      // 上游：失败 3 次以上不再重试
      if ((_downloadFailChapters[index] ?? 0) >= 3) continue;

      final chapter = state.chapterList[index];
      // 卷章节与已有内容的直接记为已处理（上游同样加入 downloadedChapters）
      if (chapter.isVolume || await BookHelp.hasContent(book, chapter)) {
        _downloadedChapters.add(index);
        continue;
      }
      pending.add(chapter);
    }

    // 少于 2 章不值得走批量（上游同）
    if (pending.length < 2) return;

    // 按 batchSize 分批
    for (var start = 0; start < pending.length; start += batchSize) {
      final end = math.min(start + batchSize, pending.length);
      final batch = pending.sublist(start, end);
      if (batch.length < 2) continue;
      try {
        final missing = await WebBook.getContentBatchAwait(source, book, batch);
        final missingIndexes = missing.map((c) => c.index).toSet();
        for (final chapter in batch) {
          if (missingIndexes.contains(chapter.index)) continue;
          _downloadedChapters.add(chapter.index);
          _downloadFailChapters.remove(chapter.index);
        }
      } catch (e) {
        // 与上游 CacheBook.runBatch 一致：脚本可能已保存了部分章节，
        // 保留这部分进度，剩余章节交给单章流程。
        AppLog().put('批量预下载失败，未完成章节退回单章下载\n$e', error: e);
        break;
      }
    }
  }

  /// 启动后台预下载任务（对应原项目 ReadBook.preDownload Line 928-957）
  ///
  /// 逻辑：
  /// 1. 如果是本地书籍，直接返回
  /// 2. 如果 preDownloadNum < 2，只刷新目录
  /// 3. 取消之前的预下载任务
  /// 4. 启动新的预下载任务：
  ///    - 向前预下载：从 durChapterIndex + 2 到 min(durChapterIndex + preDownloadNum, chapterSize)
  ///    - 向后预下载：从 durChapterIndex - 2 到 max(durChapterIndex - min(5, preDownloadNum), 0)
  Future<void> startPreDownloadTask() async {
    if (state.book == null) return;

    final book = state.book!;

    // 1. 如果是本地书籍，直接返回（对应原项目 Line 929）
    if (BookType.hasType(book.type, BookType.local)) {
      return;
    }

    // 2. 检查 preDownloadNum（对应原项目 Line 931-934）
    final preDownloadNum = AppConfig.instance.preDownloadNum;
    if (preDownloadNum < 2) {
      // 刷新目录
      await upToc();
      return;
    }

    // 3. 取消之前的预下载任务（对应原项目 Line 935）
    await cancelPreDownloadTask();

    // 4. 创建新的预下载任务 Completer
    // 捕获到局部变量: cancelPreDownloadTask 会把字段置 null, finally 中若再用
    // _preDownloadTaskCompleter! 访问会抛 "Null check operator used on a null value"
    // (未捕获异步异常), 故 finally 必须用局部引用。
    final completer = Completer<void>();
    _preDownloadTaskCompleter = completer;

    try {
      // 书源支持批量正文时先整批预取；没取到的章节由下面的单章流程兜底
      // （对应上游 ReadBook.preDownloadTask 里的 preDownloadBatch(source)）
      await _preDownloadBatch(book);

      // 向前预下载（对应原项目 Line 938-946）
      final forwardTask = _preDownloadForward(preDownloadNum);

      // 向后预下载（对应原项目 Line 947-954）
      final backwardTask = _preDownloadBackward(preDownloadNum);

      // 等待两个任务完成
      await Future.wait([forwardTask, backwardTask]);
    } catch (e) {
      if (e is Exception && e.toString().contains('下载已取消')) {
        // 预下载任务已取消
      } else {
        AppLog().putDebug('预下载任务失败: $e');
      }
    } finally {
      // 标记任务完成（使用局部引用，避免字段被 cancel 置 null 后报 TypeError）
      if (!completer.isCompleted) {
        completer.complete();
      }
    }
  }

  /// 向前预下载（对应原项目 Line 938-946）
  ///
  /// 从 durChapterIndex + 2 到 min(durChapterIndex + preDownloadNum, chapterSize)
  Future<void> _preDownloadForward(int preDownloadNum) async {
    final durChapterIndex = state.durChapterIndex;
    final chapterSize = state.chapterList.length;

    // 计算最大章节索引（对应原项目 Line 939-940）
    final maxChapterIndex = (durChapterIndex + preDownloadNum).clamp(
      0,
      chapterSize - 1,
    );

    // 遍历章节（对应原项目 Line 941-945）
    for (int i = durChapterIndex + 2; i <= maxChapterIndex; i++) {
      // 检查是否已下载（对应原项目 Line 942）
      if (_downloadedChapters.contains(i)) {
        continue;
      }

      // 检查失败次数（对应原项目 Line 943）
      if ((_downloadFailChapters[i] ?? 0) >= 3) {
        continue;
      }

      // 预下载章节（对应原项目 Line 944）
      await preDownloadChapter(i);
    }
  }

  /// 向后预下载（对应原项目 Line 947-954）
  ///
  /// 从 durChapterIndex - 2 到 max(durChapterIndex - min(5, preDownloadNum), 0)
  Future<void> _preDownloadBackward(int preDownloadNum) async {
    final durChapterIndex = state.durChapterIndex;

    // 计算最小章节索引（对应原项目 Line 948）
    final minChapterIndex =
        (durChapterIndex - (5 < preDownloadNum ? 5 : preDownloadNum)).clamp(
          0,
          durChapterIndex,
        );

    // 遍历章节（对应原项目 Line 949-953）
    for (int i = durChapterIndex - 2; i >= minChapterIndex; i--) {
      // 检查是否已下载（对应原项目 Line 950）
      if (_downloadedChapters.contains(i)) {
        continue;
      }

      // 检查失败次数（对应原项目 Line 951）
      if ((_downloadFailChapters[i] ?? 0) >= 3) {
        continue;
      }

      // 预下载章节（对应原项目 Line 952）
      await preDownloadChapter(i);
    }
  }

  /// 取消预下载任务（对应原项目 ReadBook.cancelPreDownloadTask Line 959-964）
  ///
  /// 如果内容加载已完成，则取消预下载任务并清空下载作用域
  Future<void> cancelPreDownloadTask() async {
    // 检查是否有活跃的预下载任务（捕获局部引用，避免与 startPreDownloadTask 竞态）
    final completer = _preDownloadTaskCompleter;
    if (completer != null && !completer.isCompleted) {
      // 取消所有下载任务（对应原项目 Line 962）
      // _cancelAllDownloads 会以 '下载已取消' 完成 _downloadQueue 中的 completer,
      // 这些 completer 被 _acquireDownloadSlot await, 异常会被 startPreDownloadTask
      // 的 catch 捕获处理 —— 这是真正的取消信号传递路径。
      _cancelAllDownloads();

      // 标记预下载任务结束。必须 complete() 而非 completeError():
      // 此 completer 无人 await(仅作"任务是否活跃"的状态标志), completeError 会
      // 产生未捕获异步异常, 被 CrashHandler 误判为"崩溃异常"(退出阅读后控制台报
      // "Exception: 预下载任务已取消" 并置 LocalConfig.appCrash=true)。
      if (!completer.isCompleted) {
        completer.complete();
      }

      _preDownloadTaskCompleter = null;
    }
  }
}

/// 换源组（对应原项目 ReadBookViewModel.autoChangeSource / changeTo）
///
/// 同样从 `read_book.dart` 整块搬移，只包一层 mixin。
/// [_changeSourceCompleter]、[upMsg]、[loadContentAwait] 由母类提供。
mixin _ReadBookChangeSourceMixin on _$ReadBookNotifier {
  // 换源取消令牌（对应原项目 changeSourceCoroutine）。
  // 由本 mixin 持有：母类的 releaseAndCancel() 需要读写它。
  Completer<void>? _changeSourceCompleter;

  bool get isChangingSource => _changeSourceCompleter != null;

  void upMsg(String? message);

  /// 换源前把当前阅读进度快照写入阅读记录（由母类实现）
  Future<void> _saveReadRecordOnSourceChange();

  Future<void> loadContentAwait(
    int index, {
    bool upContent,
    bool resetPageOffset,
    bool forceReload,
    VoidCallback? success,
  });

  /// 自动换源 - 对应原项目 ReadBookViewModel.autoChangeSource Line 293-335
  ///
  /// 当书籍没有可用书源时，自动搜索其他书源并切换到可用源
  ///
  /// 逻辑对齐原项目：
  /// 1. 使用 allTextEnabledPart（仅文本类启用的书源）替代 allEnabled
  /// 2. 使用 WebBook.preciseSearchAwait 精确搜索替代 searchBookAwait
  /// 3. 支持取消机制（取消上一次换源操作）
  /// 4. 支持并行搜索（对应原项目 mapParallelSafe）
  Future<void> _autoChangeSource(String name, String author) async {
    if (!AppConfig.instance.autoChangeSource) return;

    // 取消上一次换源操作（对应原项目 changeSourceCoroutine?.cancel()）
    _changeSourceCompleter?.completeError(Exception('换源任务已取消'));
    // 保存局部引用: finally 中需判断 _changeSourceCompleter 是否仍属于自己,
    // 避免旧的 _autoChangeSource 清除新的 _autoChangeSource 设置的 msg
    final myCompleter = Completer<void>();
    _changeSourceCompleter = myCompleter;

    upMsg(AppI18n.t('auto_changing_source'));
    try {
      // 使用 allTextEnabledPart（仅文本类启用的书源）替代 allEnabled
      // 对应原项目 Line 296: val sources = appDb.bookSourceDao.allTextEnabledPart
      final sourceParts = await appDb.bookSourceDao.allTextEnabledPart;
      // 检查是否已取消（releaseAndCancel 在退出时 complete _changeSourceCompleter）
      if (myCompleter.isCompleted) {
        return;
      }
      if (sourceParts.isEmpty) {
        upMsg(AppI18n.t('no_enabled_book_source'));
        return;
      }

      // 并行搜索（对应原项目 mapParallelSafe + flow）
      // 使用 Completer 实现取第一个成功结果（对应原项目 .take(1)）
      final resultCompleter = Completer<BookChapterResult?>();
      var completedCount = 0;
      final totalSources = sourceParts.length;

      for (final sourcePart in sourceParts) {
        // 检查是否已取消
        if (myCompleter.isCompleted) {
          return;
        }

        // 检查是否已找到结果
        if (resultCompleter.isCompleted) break;

        // 获取完整书源（对应原项目 source.getBookSource()）
        final source = await appDb.bookSourceDao.getBookSource(
          sourcePart.bookSourceUrl,
        );
        if (source == null) {
          completedCount++;
          continue;
        }

        // 异步搜索每个书源
        unawaited(
          _searchSourceForAutoChange(
            source,
            name,
            author,
            resultCompleter,
          ).whenComplete(() {
            completedCount++;
            // 所有书源都搜索完毕但未找到结果
            if (completedCount >= totalSources &&
                !resultCompleter.isCompleted) {
              resultCompleter.complete(null);
            }
          }),
        );
      }

      // 等待第一个成功结果（对应原项目 .take(1)）
      final result = await resultCompleter.future;

      // 检查是否已取消
      if (myCompleter.isCompleted) {
        return;
      }

      if (result != null) {
        // 验证成功，切换到此书源（对应原项目 changeTo(book, toc)）
        // changeTo 是 fire-and-forget（对应原项目 execute 返回 Coroutine 不等待）
        // changeTo 内部会设置 msg = "加载中..." 然后清除
        unawaited(changeTo(result.book, result.toc));
      } else {
        upMsg(AppI18n.t('auto_change_source_no_match'));
      }
    } catch (e) {
      // 检查是否是取消导致的异常
      if (myCompleter.isCompleted) {
        return;
      }
      AppLog().put('自动换源失败', error: e);
      upMsg(I18nFmt.autoChangeSourceFailedArg(e));
    } finally {
      // 对应原项目 onCompletion { ReadBook.upMsg(null) }
      // flow 完成（包括成功/失败/取消）时清除 msg
      // 只有自己仍是当前的 _changeSourceCompleter 时才清除 msg 和置 null,
      // 避免旧的 _autoChangeSource 清除新的 _autoChangeSource 设置的 msg
      if (_changeSourceCompleter == myCompleter) {
        _changeSourceCompleter = null;
        upMsg(null);
      }
    }
  }

  /// 搜索单个书源（自动换源辅助方法）
  ///
  /// 对应原项目 mapParallelSafe 内的逻辑：
  /// 1. preciseSearchAwait 精确搜索
  /// 2. 如果 tocUrl 为空，获取书籍详情
  /// 3. 获取目录
  /// 4. 验证书源可用（获取内容）
  Future<void> _searchSourceForAutoChange(
    BookSource source,
    String name,
    String author,
    Completer<BookChapterResult?> resultCompleter,
  ) async {
    try {
      // 精确搜索（对应原项目 WebBook.preciseSearchAwait）
      //
      // 上游在 ReadBookViewModel 里是 `.getOrThrow()`：搜不到就让本次换源
      // 尝试失败（异常由下面的 catch 收尾），不静默继续。
      final book = await WebBook.preciseSearchAwait(source, name, author);

      // 如果 tocUrl 为空，获取书籍详情（对应原项目 Line 307-309）
      if (book.tocUrl.isEmpty) {
        await WebBook.getBookInfoAwait(source, book);
      }

      // 获取目录（对应原项目 Line 310）
      final toc = await WebBook.getChapterListAwait(source, book);
      if (toc.isEmpty) return;

      // 验证书源可用（对应原项目 Line 311-322）
      final chapter = toc.length > state.durChapterIndex
          ? toc[state.durChapterIndex]
          : toc.last;
      final nextChapter = toc.length > chapter.index
          ? toc[chapter.index]
          : toc.first;
      await WebBook.getContentAwait(
        source,
        book,
        chapter,
        nextChapterUrl: nextChapter.url,
      );

      // 搜索成功，设置结果（对应原项目 .take(1)）
      if (!resultCompleter.isCompleted) {
        resultCompleter.complete(BookChapterResult(book: book, toc: toc));
      }
    } catch (e) {
      // 搜索失败，继续尝试其他书源
    }
  }

  /// 换源切换 - 对应原项目 ReadBookViewModel.changeTo Line 270-288
  ///
  /// 逻辑对齐原项目：
  /// 1. 调用 Book.migrateTo 迁移数据
  /// 2. 调用 BookHelp.updateCacheFolder 更新缓存文件夹
  /// 3. 删除旧书籍记录
  /// 4. 插入新书籍和章节
  /// 5. 重置数据并加载内容
  /// 6. 发送 EventBus.SOURCE_CHANGED 事件通知
  Future<void> changeTo(Book book, List<BookChapter> toc) async {
    final oldBook = state.book;
    if (oldBook == null) return;

    // 取消上一次换源操作（对应原项目 changeSourceCoroutine?.cancel()）
    _changeSourceCompleter?.completeError(Exception('换源任务已取消'));
    // 保存局部引用: finally 中需判断 _changeSourceCompleter 是否仍属于自己,
    // 避免清除新的 _autoChangeSource 设置的 _changeSourceCompleter
    final myCompleter = Completer<void>();
    _changeSourceCompleter = myCompleter;

    try {
      // 检查是否已取消（对应原项目协程 isActive 检查）
      // releaseAndCancel 会在退出时 complete _changeSourceCompleter,
      // 此处防止退出后 stale changeTo 设置 msg 残留。
      if (myCompleter.isCompleted) return;
      upMsg(AppI18n.t('loading_dots'));

      // 1. 迁移书籍数据到新书源（对应原项目 ReadBook.book?.migrateTo(book, toc)）
      await oldBook.migrateTo(book, toc);
      if (myCompleter.isCompleted) return;

      // 2. 移除更新错误标记（对应原项目 book.removeType(BookType.updateError)）
      // 同时保留 notShelf 标记：migrateTo 不迁移 type 字段，未加入书架的书籍
      // 换源后仍应保持 notShelf，避免出现在书架中。
      if (oldBook.isNotShelf) {
        book.addType([BookType.notShelf]);
      }
      book.removeType([BookType.updateError]);

      // 3. 更新缓存文件夹（对应原项目 BookHelp.updateCacheFolder）
      await BookHelp.updateCacheFolder(oldBook, book);
      if (myCompleter.isCompleted) return;

      // 4. 换源前保存阅读记录快照（对应上游 oldBook.saveReadRecordSnapshot()）
      await _saveReadRecordOnSourceChange();

      // 5. 事务内原子替换（对应上游 replaceBookAfterSourceChange）：
      //    deleteBook + insertBook 非原子，中途失败会丢书；replaceBook
      //    在事务里同时迁移备忘录，避免换源连带删掉用户笔记。
      await appDb.bookDao.replaceBook(oldBook, book);
      if (myCompleter.isCompleted) return;
      await appDb.bookChapterDao.insertChapter(chaptersList: toc);
      if (myCompleter.isCompleted) return;

      // 6. 重置数据并加载内容（对应原项目 ReadBook.resetData(book) + upMsg(null) + loadContent）
      // 对齐原项目 changeTo Line 279-281:
      //   ReadBook.resetData(book)  // clearTextChapter() 清空 TextChapter, 不清 msg
      //   ReadBook.upMsg(null)     // 清除 msg
      //   ReadBook.loadContent(resetPageOffset = true)  // 加载内容
      // 注意: 不调用 resetData() 因为它会设置 isInitFinish=false,
      // 而 _contentLoadFinish 会重新设置 isInitFinish=true, 中间状态会导致
      // read_view 显示 CircularProgressIndicator。这里手动清空 TextChapter,
      // 不改 isInitFinish, 保持 UI 连续性。
      // 不在此处清除 msg: 保持 "加载中..." 显示, 由下方 upMsg(null) 清除,
      // 对齐原项目 resetData 后 upMsg(null) 的顺序。
      state = state.copyWith(
        book: book,
        chapterList: toc,
        durChapterIndex: book.durChapterIndex,
        durChapterPos: book.durChapterPos,
        clearTextChapters: true,
      );

      // 对齐原项目: upMsg(null) 在 loadContent 之前
      upMsg(null);

      await loadContentAwait(
        state.durChapterIndex,
        upContent: true,
        resetPageOffset: true,
      );
    } catch (e) {
      // 已取消时不处理错误、不清除 msg（msg 已由 releaseAndCancel 清除）
      if (myCompleter.isCompleted) return;
      AppLog().put('换源失败\n$e', error: e, toast: true);
      upMsg(null);
    } finally {
      // 发送 SOURCE_CHANGED 事件通知（对应原项目 postEvent(EventBus.SOURCE_CHANGED, book.bookUrl)）
      // 已取消时不发送事件，避免 stale changeTo 干扰新会话
      if (!myCompleter.isCompleted) {
        postEvent(EventBus.sourceChanged, book.bookUrl);
      }
      // 只有自己仍是当前的 _changeSourceCompleter 时才置 null,
      // 避免清除新的 _autoChangeSource 设置的 _changeSourceCompleter
      if (_changeSourceCompleter == myCompleter) {
        _changeSourceCompleter = null;
      }
    }
  }
}

/// 章节排版 / 加载 / 加载完成组
///
/// 覆盖原项目 `_buildTextChapter` / `loadContent` / `loadContentAwait` /
/// `upToc` / `contentLoadFinish` 等一大段。整块搬移，仅包一层 mixin。
///
/// 注意：本 mixin 必须排在 [_ReadBookPreDownloadMixin] 之后——后者把
/// [upToc] 声明为抽象成员，由本 mixin 提供实现。
mixin _ReadBookChapterLoadMixin on _$ReadBookNotifier {
  // ---- 由 ReadBookNotifier 提供 ----
  BookDao get _bookDao;

  BookChapterDao get _chapterDao;

  Set<int> get _loadingChapters;

  Future<void> loadChapterContent(int chapterIndex);

  Future<String> _getNetworkBookContent(Book book, BookChapter chapter);

  Future<BookSource?> _getBookSource(Book book);

  void onChapterListUpdated(Book newBook, {bool loadContent = true});

  void upMsg(String? message);

  bool get isChangingSource;

  _SimpleMutex _getChapterLoadingLock(int offset);

  /// 每个章节最近一次加载请求的序号。
  ///
  /// `forceReload` 会绕过 `_loadingChapters` 的并发检查，同一章可能同时存在
  /// 两个排版任务；旧任务如果后完成，会把新排版的 TextChapter 覆盖回去。
  /// 赋值前用序号确认“自己仍是最新请求”，过期结果直接丢弃。
  final Map<int, int> _chapterLoadGenerations = {};

  int _beginChapterLoad(int index) {
    final generation = (_chapterLoadGenerations[index] ?? 0) + 1;
    _chapterLoadGenerations[index] = generation;
    return generation;
  }

  bool _isLatestChapterLoad(int index, int generation) =>
      _chapterLoadGenerations[index] == generation;

  Future<void> saveProgress({bool pageChanged = false});

  void _updateReadAloudNotification({required bool isPlaying});

  /// 朗读跨章后续接（实现在 _ReadBookChapterNavMixin，那里才有 readAloud）
  void _continueReadAloudAfterChapterChange();

  /// 本书手动选择的替换规则（对应原项目 ReadBook.manualReplaceRules）
  ///
  /// 仅在「按书籍手动选择替换规则」开关打开时返回非 null：
  /// - title / content 分别为选中规则里作用于标题 / 正文的那些；
  /// - enabled = title 或 content 非空——**空选即「一本都不应用」**，
  ///   这是上游的设计：不想被任何替换规则污染的书写法就是全不选。
  ///
  /// 返回 null 表示走全局自动匹配（原有行为）。
  Future<
    ({
      List<replace_rule.ReplaceRule> title,
      List<replace_rule.ReplaceRule> content,
      bool enabled,
    })?
  >
  manualReplaceRules(Book book) async {
    if (!AppConfig.instance.manualReplaceRule) return null;
    final ids = book.config.manualReplaceRuleIds;
    if (ids.isEmpty) {
      // 空选：显式禁用替换（上游 enabled=false）
      return (
        title: const <replace_rule.ReplaceRule>[],
        content: const <replace_rule.ReplaceRule>[],
        enabled: false,
      );
    }
    final rules = await appDb.replaceRuleDao.findByIds(ids);
    return (
      title: rules.where((r) => r.scopeTitle).toList(),
      content: rules.where((r) => r.scopeContent).toList(),
      enabled: true,
    );
  }

  Future<TextChapter> _buildTextChapter(
    Book book,
    BookChapter chapter,
    String rawContent,
  ) async {
    final processor = await ContentProcessor.getAsync(book);
    // 按书籍手动选择了替换规则时，把本书限定在选中的规则上
    // （对应原项目 processChapterContent 的 manualReplaceRules）
    final manual = await manualReplaceRules(book);
    final bookContent = await processor.getContent(
      book,
      chapter,
      rawContent,
      includeTitle: false,
      replaceEnabledOverride: manual?.enabled,
      titleReplaceRulesOverride: manual?.title,
      contentReplaceRulesOverride: manual?.content,
    );
    final textChapter = await ChapterProvider.getTextChapter(
      book: book,
      bookChapter: chapter,
      displayTitle: chapter.title,
      bookContent: bookContent,
      chapterSize: state.chapterList.length,
    );
    textChapter.isCompleted = true;
    return textChapter;
  }

  /// 生成替换预览（对应原项目 `ReadBook.buildReplacePreview`）
  ///
  /// 用当前章节的**原始内容**重新走一遍替换流程并排版，得到预览章节，
  /// 供阅读界面对比「当前显示 / 应用当前替换规则后」的差别。
  ///
  /// 返回 null 表示无法生成（没有书、章节未排版完、读不到原始内容等）。
  Future<ReplacePreview?> buildReplacePreview(int sourcePosition) async {
    final book = state.book;
    final sourceChapter = state.curTextChapter;
    if (book == null || sourceChapter == null || !sourceChapter.isCompleted) {
      return null;
    }
    final chapter = sourceChapter.chapter as BookChapter;
    // 只处理「当前正在看的这一章」，避免跨章产生无意义的预览
    if (chapter.index != state.durChapterIndex ||
        chapter.bookUrl != book.bookUrl) {
      return null;
    }

    try {
      final rawContent = await BookHelp.getContent(book, chapter);
      if (rawContent == null) return null;

      final processor = await ContentProcessor.getAsync(book);
      final manual = await manualReplaceRules(book);
      final bookContent = await processor.getContent(
        book,
        chapter,
        rawContent,
        includeTitle: false,
        replaceEnabledOverride: manual?.enabled,
        titleReplaceRulesOverride: manual?.title,
        contentReplaceRulesOverride: manual?.content,
      );
      final previewChapter = await ChapterProvider.getTextChapter(
        book: book,
        bookChapter: chapter,
        displayTitle: chapter.title,
        bookContent: bookContent,
        chapterSize: state.chapterList.length,
      );
      previewChapter.isCompleted = true;

      final sourceText = _chapterText(sourceChapter);
      final previewText = _chapterText(previewChapter);

      return ReplacePreview(
        sourceChapter: sourceChapter,
        previewChapter: previewChapter,
        sourcePosition: sourcePosition,
        sourceProgressPosition: state.durChapterPos,
        chapterPosition: resolveReplacePreviewPosition(
          sourceText: sourceText,
          sourceTitleLength: chapter.title.length,
          sourcePosition: sourcePosition,
          previewText: previewText,
          previewTitleLength: chapter.title.length,
        ),
        bookUrl: book.bookUrl,
        chapterIndex: chapter.index,
      );
    } catch (_) {
      // 排版失败（比如内容为空）时没有预览，不影响正常阅读
      return null;
    }
  }

  /// 进入替换预览：界面改显预览章节
  ///
  /// 只是临时替换显示，不动进度、不动已加载的章节，
  /// 退出（[exitReplacePreview]）后自然恢复。
  void enterReplacePreview(ReplacePreview preview) {
    state = state.copyWith(replacePreviewChapter: preview.previewChapter);
  }

  /// 退出替换预览
  void exitReplacePreview() {
    state = state.copyWith(clearReplacePreviewChapter: true);
  }

  /// 预览是否仍对应当前阅读状态（对应原项目 `isCurrentReplacePreview`）
  ///
  /// 书、章节、进度有一项变了，之前算出的预览就过期了。
  bool isCurrentReplacePreview(ReplacePreview preview) {
    final book = state.book;
    if (book == null) return false;
    return book.bookUrl == preview.bookUrl &&
        state.durChapterIndex == preview.chapterIndex &&
        state.durChapterPos == preview.sourceProgressPosition &&
        identical(state.curTextChapter, preview.sourceChapter);
  }

  /// 拼接章节全文（对应原项目 `ReadBook.chapterText`）
  ///
  /// 逐页逐行拼接，段末补换行。位置映射要用它来取锚点文本。
  String _chapterText(TextChapter textChapter) {
    final sb = StringBuffer();
    for (final page in textChapter.pages) {
      for (final line in page.lines) {
        sb.write(line.text);
        if (line.isParagraphEnd) sb.write('\n');
      }
    }
    return sb.toString();
  }

  void _assignTextChapter(int chapterIndex, TextChapter textChapter) {
    final offset = chapterIndex - state.durChapterIndex;
    if (offset == -1) {
      state = state.copyWith(prevTextChapter: textChapter);
    } else if (offset == 0) {
      state = state.copyWith(
        curTextChapter: textChapter,
        // 页数至少为 1，避免空章节时页脚显示 1/0、hasNextPage 计算异常。
        totalPages: textChapter.pageSize > 0 ? textChapter.pageSize : 1,
        chapterContent: textChapter.textPages.isNotEmpty
            ? textChapter.textPages.first.text
            : '',
      );
    } else if (offset == 1) {
      state = state.copyWith(nextTextChapter: textChapter);
    }
  }

  /// 加载章节内容（对应原项目 ReadBook.loadContent Line 534-565）
  ///
  /// [reloadChapter] 是否重新加载章节（暂未使用）
  /// [callback] 加载完成后的回调函数
  Future<void> loadContent(bool reloadChapter, VoidCallback callback) async {
    if (state.book == null) {
      callback();
      return;
    }

    try {
      // 加载当前章节内容
      await loadChapterContent(state.durChapterIndex);

      // 执行回调
      callback();
    } catch (e) {
      // 对齐原项目 loadContent onError: AppLog.put("加载正文出错\n${it.localizedMessage}")
      // 原项目不设置 error 状态，仅记录 AppLog
      AppLog().put('加载正文出错\n$e', error: e);
      callback();
    }
  }

  /// 异步加载章节内容（对应原项目 ReadBook.loadContentAwait Line 65-84）
  ///
  /// [index] 章节索引
  /// [upContent] 是否更新内容（暂未使用）
  /// [resetPageOffset] 是否重置页面偏移
  /// [forceReload] 是否强制重新加载（跳过 _loadingChapters 检查，用于双页模式切换等场景）
  /// [success] 成功回调
  Future<void> loadContentAwait(
    int index, {
    bool upContent = true,
    bool resetPageOffset = false,
    bool forceReload = false,
    VoidCallback? success,
  }) async {
    if (state.book == null) {
      return;
    }

    // 检查是否已经在加载中（对应原项目 addLoading Line 145-149）
    // forceReload 时跳过此检查，用于双页模式切换等需要强制重新排版的场景
    if (!forceReload && _loadingChapters.contains(index)) {
      return;
    }

    _loadingChapters.add(index);
    final generation = _beginChapterLoad(index);

    try {
      final book = state.book!;

      // 获取章节信息（对应原项目 Line 74）
      // 对齐原项目: appDb.bookChapterDao.getChapter(book.bookUrl, index) ?: return@async
      // 章节不存在时静默返回，不设置 error 状态，不记录 AppLog
      // 原项目使用 getChapter(bookUrl, index) 返回 null 时 return@async，无任何日志
      // 注意: 不要使用 getChapterList + 索引范围检查，那样会在 DB 为空时
      // 产生误导性的"章节索引超出范围"日志，实际是章节未加载而非索引错误
      final chapter = await _chapterDao.getChapterByIndex(book.bookUrl, index);
      if (chapter == null) {
        // 上游静默返回会让阅读页永远停在「数据加载中」，本端给出可见错误
        if (ref.mounted &&
            upContent &&
            index == state.durChapterIndex &&
            !isChangingSource) {
          upMsg(AppI18n.t('error_load_toc'));
        }
        return;
      }

      // 获取内容（对应原项目 Line 75）
      // 优先从缓存获取，如果不存在则下载
      String content;
      if (BookType.hasType(book.type, BookType.local)) {
        // 本地书籍
        content = await _getLocalBookContent(book, chapter);
      } else {
        // 网络书籍（对应原项目 BookHelp.getContent Line 400-421）
        content = await _getNetworkBookContent(book, chapter);
      }

      // 内容加载完成（对应原项目 contentLoadFinishAwait Line 76）
      if (!ref.mounted) return;
      await _contentLoadFinish(
        book,
        chapter,
        content,
        upContent,
        resetPageOffset,
        chapterIndex: index,
        generation: generation,
      );

      // 执行成功回调
      success?.call();
    } catch (e) {
      if (!ref.mounted) rethrow;
      // 上游只记日志，阅读页会一直停在「数据加载中」；本端补可见错误提示。
      // 换源/后台预取有自己的错误处理，避免错误信息残留或误报。
      AppLog().put('加载正文出错\n$e', error: e);
      if (upContent &&
          index == state.durChapterIndex &&
          !isChangingSource) {
        upMsg(I18nFmt.loadContentFailedArg(e));
      }
    } finally {
      // 移除加载标记（对应原项目 removeLoading Line 152-154）。
      // 只有最新请求才能移除：旧请求结束时新请求可能仍在加载，提前移除会让
      // 后续 loadContentAwait 误判为“没在加载”而重复发起排版。
      if (_isLatestChapterLoad(index, generation)) {
        _loadingChapters.remove(index);
      }
    }
  }

  /// 刷新目录（对应原项目 ReadBook.upToc Line 864-891）
  ///
  /// 逻辑：
  /// 1. 检查书籍是否可以更新
  /// 2. 检查距离最新章节数是否 < 3
  /// 3. 检查上次更新时间是否超过 10 分钟
  /// 4. 从书源获取新章节列表
  /// 5. 如果有新章节，更新数据库和缓存
  Future<void> upToc() async {
    if (state.book == null) {
      return;
    }

    final book = state.book!;

    // 1. 检查书籍是否可以更新（对应原项目 Line 867）
    if (!book.canUpdate) {
      return;
    }

    // 2. 检查距离最新章节数（对应原项目 Line 868）
    // chapterSize - durChapterIndex - 1 >= 3 表示还有至少 3 章未读，不需要更新
    final remainingChapters =
        state.chapterList.length - state.durChapterIndex - 1;
    if (remainingChapters >= 3) {
      return;
    }

    // 3. 检查上次更新时间（对应原项目 Line 869）
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - book.lastCheckTime < 600000) {
      // 10 分钟 = 600000 毫秒
      return;
    }

    // 4. 更新最后检查时间（对应原项目 Line 870）
    book.lastCheckTime = now;

    try {
      // 5. 获取书源（对应原项目 Line 865）
      final bookSource = await _getBookSource(book);
      if (bookSource == null) {
        return;
      }

      // 6. 从书源获取章节列表（对应原项目 WebBook.getChapterList Line 872）
      final newChapterList = await WebBook.getChapterListAwait(
        bookSource,
        book,
      );

      // 7. 如果有新章节，更新数据库和缓存（对应原项目 Line 874-885）
      if (newChapterList.length > state.chapterList.length) {
        // 7.1 保存旧书籍信息（对应原项目 Line 871: val oldBook = book.copy()）
        final oldBook = book.copyWith();

        // 7.2 更新书籍的总章节数（对应原项目 Line 876）
        book.totalChapterNum = newChapterList.length;

        // 7.3 检查 bookUrl 是否变化（书源重定向）（对应原项目 Line 875-879）
        if (oldBook.bookUrl == book.bookUrl) {
          // bookUrl 未变化，直接更新书籍
          await _bookDao.updateBook(book: book);
        } else {
          // bookUrl 变化了（书源重定向），替换旧书籍（对应原项目 appDb.bookDao.replace(oldBook, book)）
          await appDb.bookDao.replaceBook(oldBook, book);
          // 更新缓存文件夹（对应原项目 BookHelp.updateCacheFolder(oldBook, book)）
          await BookHelp.updateCacheFolder(oldBook, book);
        }

        // 7.4 删除旧的章节列表（对应原项目 Line 881）
        await _chapterDao.deleteByBook(oldBook.bookUrl);

        // 7.5 插入新的章节列表（对应原项目 Line 882）
        await _chapterDao.insertChapter(chaptersList: newChapterList);
        if (!ref.mounted) return;

        // 7.6 更新章节列表并通知（对应原项目 onChapterListUpdated(book, false)）
        onChapterListUpdated(book, loadContent: false);

        // 7.7 如果下一章未加载，加载下一章（对应原项目 Line 884）
        if (state.nextTextChapter == null) {
          final nextIndex = state.durChapterIndex + 1;
          if (nextIndex < newChapterList.length) {
            unawaited(loadContentAwait(nextIndex, upContent: false));
          }
        }

        // 7.8 更新状态中的章节列表
        state = state.copyWith(chapterList: newChapterList);
      }
    } catch (e) {
      if (!ref.mounted) return;
    }
  }

  /// 获取本地书籍内容（内部方法）
  Future<String> _getLocalBookContent(Book book, BookChapter chapter) async {
    // 根据文件扩展名选择解析器
    final extension = book.bookUrl.split('.').last.toLowerCase();
    switch (extension) {
      case 'txt':
        return await TextFile.parseContent(book, chapter) ??
            AppI18n.t('content_empty_brackets');
      case 'epub':
        return await EpubFile.parseContent(book, chapter) ??
            AppI18n.t('content_empty_brackets');
      case 'pdf':
        return await PdfFile.parseContent(book, chapter) ??
            AppI18n.t('content_empty_brackets');
      case 'mobi':
      case 'azw':
      case 'azw3':
        final mobiFile = MobiFile(book);
        return await mobiFile.getContent(book, chapter) ??
            AppI18n.t('content_empty_brackets');
      case 'umd':
        final umdFile = UmdFile(book);
        return await umdFile.getContent(book, chapter) ??
            AppI18n.t('content_empty_brackets');
      default:
        throw Exception('不支持的文件格式: .$extension');
    }
  }

  /// 内容加载完成（公共入口，对应原项目 ReadBook.contentLoadFinish Line 691-780）
  ///
  /// 当下载/加载完成时由 CacheBook 等外部模块调用，将内容交给阅读器处理。
  /// 委托给内部 [_contentLoadFinish] 执行完整的内容处理流程：
  /// 构建 TextChapter、赋值 prev/cur/next、更新状态、保存进度等。
  ///
  /// [book] 书籍实体
  /// [chapter] 章节实体
  /// [content] 章节内容
  /// [upContent] 是否更新内容（默认 true，对应原项目默认值）
  /// [resetPageOffset] 是否重置页面偏移
  /// [canceled] 是否已取消（对应原项目 canceled 参数）
  Future<void> contentLoadFinish(
    Book book,
    BookChapter chapter,
    String content, {
    bool upContent = true,
    bool resetPageOffset = false,
    bool canceled = false,
  }) async {
    // 外部（CacheBook 等）送来的内容不登记 generation。
    //
    // generation 只用于用户主动发起的加载（尤其是 forceReload）：它需要让
    // 同一章的旧排版结果失效。缓存/下载完成不是新的用户请求，如果也登记
    // 序号，缓存里的空内容或错误文本会把仍在进行的正常加载直接作废。
    await _contentLoadFinish(
      book,
      chapter,
      content,
      upContent,
      resetPageOffset,
      canceled: canceled,
    );
  }

  /// 内容加载完成处理（对应原项目 ReadBook.contentLoadFinishAwait Line 782-861）
  ///
  /// [book] 书籍实体
  /// [chapter] 章节实体
  /// [content] 章节内容
  /// [upContent] 是否更新内容
  /// [resetPageOffset] 是否重置页面偏移
  /// [canceled] 是否已取消（对应原项目 canceled 参数）
  Future<void> _contentLoadFinish(
    Book book,
    BookChapter chapter,
    String content,
    bool upContent,
    bool resetPageOffset, {
    int? chapterIndex,
    bool canceled = false,
    int? generation,
  }) async {
    final effectiveIndex = chapterIndex ?? chapter.index;

    // 已经取消、被更新的请求取代，或章节不在当前范围（对应原项目 Line 701-703）
    if ((generation != null &&
            !_isLatestChapterLoad(effectiveIndex, generation)) ||
        canceled ||
        effectiveIndex < state.durChapterIndex - 1 ||
        effectiveIndex > state.durChapterIndex + 1) {
      return;
    }

    // 空正文如果直接排版，在“隐藏标题”模式下会得到一页没有任何行的空白页
    // （页脚仍有章节标题）。缓存路径可能把空字符串传进来，这里统一补一个
    // 可见提示，至少不会让用户误以为正文丢失。
    if (!chapter.isVolume && content.trim().isEmpty) {
      content = AppI18n.t('content_empty_brackets');
    }

    // 只有带 generation 的请求（loadContentAwait）才管理加载标记。
    // 外部缓存完成不能提前移除用户请求的标记，否则同一章会被重复加载。
    if (generation != null &&
        _isLatestChapterLoad(effectiveIndex, generation)) {
      _loadingChapters.remove(effectiveIndex);
    }

    try {
      final textChapter = await _buildTextChapter(book, chapter, content);
      if (!ref.mounted) return;

      // 排版是异步的，期间用户可能已经切章或触发了更新的一次重排。
      if (generation != null &&
          !_isLatestChapterLoad(effectiveIndex, generation)) {
        return;
      }
      final currentOffset = effectiveIndex - state.durChapterIndex;
      if (currentOffset < -1 || currentOffset > 1) {
        return;
      }

      final lock = _getChapterLoadingLock(currentOffset);

      // 使用锁保护 TextChapter 赋值（对应原项目 withLock）
      await lock.withLock(() async {
        if (!ref.mounted) return;
        if (generation != null &&
            !_isLatestChapterLoad(effectiveIndex, generation)) {
          return;
        }

        // 等待锁期间章节可能又变了，必须用**此刻**的偏移决定赋值位置。
        final offset = effectiveIndex - state.durChapterIndex;
        if (offset < -1 || offset > 1) return;

        // 赋值 TextChapter（对应原项目 _assignTextChapter）
        _assignTextChapter(effectiveIndex, textChapter);

        if (offset == 0 && state.curTextChapter == textChapter) {
          // 当前章节加载完成
          // 对齐原项目: durPageIndex 是由 durChapterPos 派生的计算属性
          // (ReadBook.kt Line 505: curTextChapter?.getPageIndexByCharIndex(durChapterPos))
          // Flutter 中 durPageIndex 为存储字段, 章节加载完成时必须从 durChapterPos 重新计算,
          // 否则重新打开书籍会停留在章节首页(resetData 设 durPageIndex=0 但 durChapterPos 为保存值)。
          // 不再依赖 resetPageOffset 门控, 因为原项目 durPageIndex 始终由 durChapterPos 派生,
          // 任何当前章节(重新)加载完成后都应同步 durPageIndex。
          final pageSize = textChapter.pageSize;
          int pageIndex = textChapter.getPageIndexByCharIndex(
            state.durChapterPos,
          );
          if (pageSize <= 0) {
            pageIndex = 0;
          } else if (pageIndex < 0 || pageIndex >= pageSize) {
            // durChapterPos 可能来自旧排版/旧章节，越界时落到末页而不是
            // 保留一个取不到页面的下标（getPage 返回 null 会显示加载页）。
            pageIndex = pageSize - 1;
          }
          state = state.copyWith(
            durPageIndex: pageIndex,
            isLoadingChapter: false,
            isInitFinish: true,
            clearMsg: true,
          );
          await saveProgress();
          if (!ref.mounted || state.curTextChapter != textChapter) return;
          _updateReadAloudNotification(isPlaying: false);

          // 朗读跨章续接（对应原项目 curPageChanged -> readAloud(!pause)）：
          // 新章内容就绪后必须重新启动朗读，否则会出现
          //「翻到下一章没有声音、但按钮仍显示正在朗读」。
          _continueReadAloudAfterChapterChange();

          // 当前章节加载完成后自动加载前后章节（对应原项目 loadContent 逻辑）
          final prevIndex = state.durChapterIndex - 1;
          final nextIndex = state.durChapterIndex + 1;
          final prev = state.preloadedChapterForTarget(
            state.prevTextChapter,
            prevIndex,
          );
          final next = state.preloadedChapterForTarget(
            state.nextTextChapter,
            nextIndex,
          );
          if (prevIndex >= 0 && prev == null) {
            unawaited(loadContentAwait(prevIndex, upContent: false));
          }
          if (nextIndex < state.chapterList.length && next == null) {
            unawaited(loadContentAwait(nextIndex, upContent: false));
          }
        }
      });
    } catch (e) {
      if (!ref.mounted) rethrow;
      // 对齐原项目 contentLoadFinish Line 769-774:
      //   onError { if (it is CancellationException) return; AppLog.put(...); toastOnUi(...) }
      // 原项目加载失败时不设置 msg, 仅记录日志和 toast。
      // Flutter 之前在 catch 中设置 msg = "加载章节内容失败: ...",
      // 会导致 changeTo 换源后 msg 残留 (changeTo 中 loadContentAwait 失败时
      // msg 被设为错误信息, 但 changeTo 末尾没有 upMsg(null) 清除,
      // _autoChangeSource 的 finally 块在 changeTo 启动后已执行过, 无法清除)。
      if ((generation == null ||
              _isLatestChapterLoad(effectiveIndex, generation)) &&
          effectiveIndex == state.durChapterIndex) {
        state = state.copyWith(
          isLoadingChapter: false,
          isInitFinish: true,
          clearMsg: true,
        );
      }
      rethrow;
    }
  }
}

/// 书籍初始化组（对应原项目 checkLocalBookFileExist / initBookForRead /
/// loadBookInfo / loadChapterListAwait）
mixin _ReadBookInitMixin on _$ReadBookNotifier, _ReadBookChangeSourceMixin {
  // ---- 由 ReadBookNotifier / 前面的 mixin 提供 ----
  BookChapterDao get _chapterDao;

  /// 仅本 mixin 需要读写；声明为可空字段（可空类型无需初始化，
  /// 非空类型在 mixin 里会被当成未初始化实例字段而报错）
  BookProgress? _lastBookProgress;

  /// 是否在书架内打开（对应原项目 ReadBook.inBookshelf）
  ///
  /// 由本 mixin 持有：初始化时赋值，母类的 [ReadBookNotifier.inBookshelf]
  /// 与 addToBookshelf 会读取。
  bool _inBookshelf = true;

  // 下面两个在 _ReadBookChangeSourceMixin 里也声明了（本 mixin 的 on 约束含它），
  // 故需标 @override
  @override
  void upMsg(String? message);

  Future<BookSource?> _getBookSource(Book book);

  Future<void> upData(Book book);

  Future<void> resetData(Book book);

  Future<void> loadOrUpContent();

  @override
  Future<void> loadContentAwait(
    int index, {
    bool upContent,
    bool resetPageOffset,
    bool forceReload,
    VoidCallback? success,
  });

  /// 检查本地书籍文件是否存在（对应原项目 ReadBookViewModel.checkLocalBookFileExist Line 150-161）
  ///
  /// 尝试获取本地书籍输入流，失败时显示错误提示
  /// [book] 书籍实体
  /// 返回 true 表示文件存在可访问，false 表示文件不可访问
  Future<bool> checkLocalBookFileExist(Book book) async {
    try {
      await LocalBookUtils.getBookInputStream(book);
      return true;
    } catch (e) {
      upMsg(I18nFmt.openLocalBookErrorArg(e));
      // 平台差异：对应原项目 permissionDenialLiveData.postValue(0)
      // Flutter 中文件权限处理方式与 Android 不同，原项目通过 LiveData 通知 UI 显示权限拒绝提示，
      // Flutter 已通过 upMsg 显示错误消息实现等效功能，不再单独实现权限拒绝通知
      return false;
    }
  }

  /// 初始化阅读（对应原项目 ReadBookViewModel.initBook Line 111-148）
  ///
  /// 对齐原项目流程：
  /// 1. 根据 isSameBook 调用 upData 或 resetData（仅设置数据，不加载章节）
  /// 2. 如果非本地书籍且 tocUrl 为空，调用 loadBookInfo 获取详情页设置 tocUrl
  /// 3. 如果章节列表为空，调用 loadChapterList 从网络/本地加载
  /// 4. 调用 loadOrUpContent 加载章节内容
  Future<void> initBookForRead(
    Book book, {
    bool inBookshelf = true,
    bool chapterChanged = false,
  }) async {
    _inBookshelf = inBookshelf;
    _lastBookProgress = null;

    // 加载书源（对应原项目 ReadBook.bookSource）
    BookSource? bookSource;
    if (!book.isLocal) {
      bookSource = await _getBookSource(book);
    }

    final isSameBook = state.book?.bookUrl == book.bookUrl;
    if (isSameBook) {
      // 同一本书重新打开，使用 upData 保留已加载的 TextChapter
      // （对应原项目 ReadBookViewModel.initBook Line 113-114）
      await upData(book);
      if (bookSource != null) {
        state = state.copyWith(bookSource: bookSource);
      }
    } else {
      // 不同书籍，重置数据（对应原项目 Line 115-116）
      await resetData(book);
      if (bookSource != null) {
        state = state.copyWith(bookSource: bookSource);
      }
    }

    // 标记初始化完成（对应原项目 Line 118: isInitFinish = true）
    state = state.copyWith(isInitFinish: true);

    // 如果非本地书籍且 tocUrl 为空，加载详情页获取 tocUrl
    // （对应原项目 Line 119: if (!book.isLocal && book.tocUrl.isEmpty() && !loadBookInfo(book)) return）
    if (!book.isLocal && book.tocUrl.isEmpty && !await loadBookInfo(book)) {
      return;
    }

    // 检查本地书籍文件是否存在（对应原项目 Line 122-124）
    if (book.isLocal && !await checkLocalBookFileExist(book)) {
      state = state.copyWith(localFileError: true);
      return;
    }

    // 如果章节列表为空，加载章节列表
    // （对应原项目 Line 125: if ((ReadBook.chapterSize == 0 || book.isLocalModified()) && !loadChapterListAwait(book)) return）
    if (state.chapterList.isEmpty && !await loadChapterListAwait(book)) {
      return;
    }

    // 清除错误消息（对应原项目 Line 128: ReadBook.upMsg(null)）
    upMsg(null);

    // 加载章节内容（对应原项目 Line 129-133）
    if (!chapterChanged) {
      if (!isSameBook) {
        // 不同书籍，重置页面偏移并加载内容（对应原项目 Line 130: ReadBook.loadContent(resetPageOffset = true)）
        await loadContentAwait(book.durChapterIndex, upContent: true);
      } else {
        // 同一本书，判断是否需要重新加载（对应原项目 Line 132: ReadBook.loadOrUpContent()）
        await loadOrUpContent();
      }
    }

    // 自动换源 - 对应原项目 ReadBookViewModel.autoChangeSource Line 144-147, 291-335
    // 当非本地书籍且没有书源时，自动搜索可用书源并切换
    if (!book.isLocal && bookSource == null) {
      unawaited(_autoChangeSource(book.name, book.author));
    }
  }

  /// 加载详情页（对应原项目 ReadBookViewModel.loadBookInfo Line 166-176）
  ///
  /// 当 tocUrl 为空时调用 WebBook.getBookInfoAwait 获取详情页，
  /// 详情页解析会设置 book.tocUrl（对应原项目 BookInfo.kt Line 150-155）
  ///
  /// 返回 true 表示成功，false 表示失败
  Future<bool> loadBookInfo(Book book) async {
    final source = state.bookSource;
    if (source == null) return true; // 无书源，跳过（对应原项目 ?: return true）
    try {
      await WebBook.getBookInfoAwait(source, book, canReName: false);
      // 更新 state 中的 book 引用（tocUrl 等字段已被 getBookInfoAwait 修改）
      state = state.copyWith(book: book);
      return true;
    } catch (e) {
      upMsg(I18nFmt.bookInfoErrorArg(e));
      return false;
    }
  }

  /// 加载章节列表（对应原项目 ReadBookViewModel.loadChapterListAwait Line 189-235）
  ///
  /// 从网络或本地加载章节列表并保存到数据库。
  /// 返回 true 表示成功，false 表示失败
  Future<bool> loadChapterListAwait(Book book) async {
    try {
      if (book.isLocal) {
        // 上游每次打开都重扫全文；大 txt 首开会卡住 UI 动画。
        // 导入时已入库且文件未改动时直接复用，文件变了才重新解析。
        if (!await book.isLocalModified()) {
          final cached = await _chapterDao.getChapterList(book.bookUrl);
          if (cached.isNotEmpty) {
            state = state.copyWith(chapterList: cached);
            return true;
          }
        }
        // 本地书籍：从本地文件解析章节列表
        try {
          final parsedChapters = await LocalBookUtils.getChapterList(book);
          await _chapterDao.deleteByBook(book.bookUrl);
          await _chapterDao.insertChapter(chaptersList: parsedChapters);
          await appDb.bookDao.updateBookDirect(book);
          state = state.copyWith(chapterList: parsedChapters);
          return true;
        } catch (e) {
          if (kDebugMode) {
            debugPrint('LoadTocError: $e');
          }
          // 对齐原项目: ReadBook.upMsg(context.getString(R.string.error_load_toc))
          // 显示人性化提示，原始异常仅记录到 AppLog
          AppLog().put('LoadTocError:$e', error: e);
          upMsg(AppI18n.t('error_load_toc'));
          return false;
        }
      } else {
        // 网络书籍：从书源获取章节列表
        final source = state.bookSource;
        if (source == null) {
          upMsg(AppI18n.t('no_book_source_msg'));
          return false;
        }
        try {
          // 保存旧书籍副本（getChapterListAwait 可能修改 book 的 bookUrl 等字段）
          // 对应原项目 ReadBookViewModel.loadChapterListAwait Line 214: val oldBook = book.copy()
          final oldBook = book.copyWith();
          final parsedChapters = await WebBook.getChapterListAwait(
            source,
            book,
          );
          // 保存书籍到数据库（对应原项目 Line 217-221）
          // getChapterListAwait 会调用 removeAllBookType + addType 修改 book.type,
          // notShelf 标记会被保留（allBookType 不含 notShelf）
          if (oldBook.bookUrl == book.bookUrl) {
            await appDb.bookDao.updateBookDirect(book);
          } else {
            // bookUrl 变化时替换书籍记录（对应原项目 appDb.bookDao.replace(oldBook, book)）
            await appDb.bookDao.replaceBook(oldBook, book);
            await BookHelp.updateCacheFolder(oldBook, book);
          }
          await _chapterDao.deleteByBook(oldBook.bookUrl);
          await _chapterDao.insertChapter(chaptersList: parsedChapters);
          state = state.copyWith(chapterList: parsedChapters);
          return true;
        } catch (e) {
          if (kDebugMode) {
            debugPrint('LoadTocError: $e');
          }
          // 对齐原项目: ReadBook.upMsg(context.getString(R.string.error_load_toc))
          // 显示人性化提示，原始异常仅记录到 AppLog
          AppLog().put('加载目录失败\n$e', error: e);
          upMsg(AppI18n.t('error_load_toc'));
          return false;
        }
      }
    } catch (e) {
      // 对齐原项目: 显示人性化提示，原始异常仅记录到 AppLog
      AppLog().put('加载目录失败\n$e', error: e);
      upMsg(AppI18n.t('error_load_toc'));
      return false;
    }
  }
}

/// 书籍数据更新组（resetData / upWebBook / upData / loadOrUpContent）
///
/// 必须排在 [_ReadBookInitMixin] 之后：后者把 resetData / upData /
/// loadOrUpContent 声明为抽象成员，由本 mixin 提供实现。
mixin _ReadBookBookDataMixin
    on
        _$ReadBookNotifier,
        _ReadBookPreDownloadMixin,
        _ReadBookChapterLoadMixin {
  // ---- 由 ReadBookNotifier 提供 ----
  @override
  BookChapterDao get _chapterDao;

  void releaseAndCancel({String? forBookUrl});

  /// 重置书籍数据（对应原项目 ReadBook.resetData Line 98-126）
  ///
  /// 对齐原项目逻辑：只设置数据（book、chapterSize、contentProcessor 等），
  /// 调用 upWebBook，不加载章节列表和章节内容。
  /// 章节列表加载由 initBookForRead 在 loadBookInfo 之后调用 loadChapterList 完成。
  ///
  /// [book] 要重置的书籍
  Future<void> resetData(Book book) async {
    // 1. 取消所有加载任务（对应原项目 Line 99: releaseAndCancel()）
    releaseAndCancel();

    // 2. 从数据库加载章节列表（对应原项目 Line 103: chapterSize = appDb.bookChapterDao.getChapterCount(book.bookUrl)）
    //    仅从数据库加载，不从网络获取（网络获取由 initBookForRead 在 loadBookInfo 后处理）
    final chapters = await _chapterDao.getChapterList(book.bookUrl);

    // 3. 设置状态（对应原项目 Line 100-112）
    state = state.copyWith(
      book: book,
      durChapterIndex: book.durChapterIndex,
      durPageIndex: 0,
      durChapterPos: book.durChapterPos,
      chapterList: chapters,
      status: ReadStatus.loading,
      clearTextChapters: true,
      clearMsg: true,
      isInitFinish: false,
    );

    // 4. 更新书源配置（对应原项目 Line 117: upWebBook(book)）
    await upWebBook(book);
  }

  /// 根据书籍类型设置 imageStyle 和 pageAnim（对应原项目 ReadBook.upWebBook Line 160-183）
  ///
  /// 逻辑：
  /// 1. 本地书籍：设置 bookSource 为 null，若 imageStyle 为空且是图片/PDF 则设为 imgStyleFull
  /// 2. 网络书籍：从书源获取 contentRule.imageStyle，若为空且是图片/PDF 则设为 imgStyleFull
  /// 3. 若 imageStyle 为 imgStyleSingle（单页模式），则强制设置翻页动画为无动画
  Future<void> upWebBook(Book book) async {
    if (book.isLocal) {
      // 本地书籍：清除书源
      state = state.copyWith();
      if ((book.getImageStyle() ?? '').isEmpty &&
          (book.isImage || book.isPdf)) {
        book.setImageStyle(Book.imgStyleFull);
      }
    } else {
      // 网络书籍：从数据库获取书源
      final bookSource = await appDb.bookSourceDao.getBookSource(book.origin);
      if (bookSource != null) {
        state = state.copyWith(bookSource: bookSource);
        if ((book.getImageStyle() ?? '').isEmpty) {
          var imageStyle = bookSource.getContentRule().imageStyle;
          if ((imageStyle ?? '').isEmpty && (book.isImage || book.isPdf)) {
            imageStyle = Book.imgStyleFull;
          }
          book.setImageStyle(imageStyle);
          // 单页模式强制设置翻页动画为无动画（对应原项目 Line 175-177）
          if (imageStyle?.toUpperCase() == Book.imgStyleSingle.toUpperCase()) {
            book.setPageAnim(0);
          }
        }
      } else {
        state = state.copyWith();
      }
    }
  }

  /// 同一本书重新打开时保留已加载的 TextChapter（对应原项目 ReadBook.upData Line 128-158）
  ///
  /// 对齐原项目逻辑：仅更新 book 引用和从数据库加载章节列表，
  /// 不从网络获取章节。调用 upWebBook。
  /// 章节列表的网络获取由 initBookForRead 在需要时调用 loadChapterList 完成。
  Future<void> upData(Book book) async {
    // 取消所有加载任务（对应原项目 Line 129: releaseAndCancel()）
    releaseAndCancel();

    // 从数据库加载章节列表（对应原项目 Line 131: chapterSize = appDb.bookChapterDao.getChapterCount(book.bookUrl)）
    final chapters = await _chapterDao.getChapterList(book.bookUrl);

    // 更新 book 引用和章节列表（对应原项目 Line 130-131）
    state = state.copyWith(book: book, chapterList: chapters);

    // 如果章节索引变化，需要更新进度并清空 TextChapter（对应原项目 Line 137-141）
    if (state.durChapterIndex != book.durChapterIndex) {
      state = state.copyWith(
        durChapterIndex: book.durChapterIndex,
        durChapterPos: book.durChapterPos,
        clearTextChapters: true,
      );
    }

    // 未完成加载的 TextChapter 需要清空（对应原项目 Line 142-150）
    var curTextChapter = state.curTextChapter;
    var prevTextChapter = state.prevTextChapter;
    var nextTextChapter = state.nextTextChapter;

    if (curTextChapter != null && !curTextChapter.isCompleted) {
      curTextChapter = null;
    }
    if (nextTextChapter != null && !nextTextChapter.isCompleted) {
      nextTextChapter = null;
    }
    if (prevTextChapter != null && !prevTextChapter.isCompleted) {
      prevTextChapter = null;
    }

    state = state.copyWith(
      curTextChapter: curTextChapter,
      prevTextChapter: prevTextChapter,
      nextTextChapter: nextTextChapter,
      // copyWith 的 `??` 语义无法用 null 清空；未完成排版的章节必须显式清掉，
      // 否则重新进入同一本书时会继续复用旧的半成品 TextChapter。
      clearCurTextChapter: curTextChapter == null,
      clearPrevTextChapter: prevTextChapter == null,
      clearNextTextChapter: nextTextChapter == null,
    );

    // 更新书源配置（对应原项目 Line 152: upWebBook(book)）
    await upWebBook(book);

    // 清除加载状态（对应原项目 Line 153-157）
    _loadingChapters.clear();
    _downloadedChapters.clear();
    _downloadFailChapters.clear();
  }

  /// 同一本书重入时判断是否需要重新加载（对应原项目 ReadBook.loadOrUpContent Line 545-557）
  ///
  /// 如果 curTextChapter 已加载，直接刷新视图；
  /// 否则调用 loadContent 加载当前章节。
  /// 同时检查前后章节是否需要加载。
  Future<void> loadOrUpContent() async {
    // 当前章节
    final target = state.currentChapter;
    final cur = state.curTextChapter;
    final curValid =
        cur != null &&
        cur.isCompleted &&
        cur.pageSize > 0 &&
        target != null &&
        cur.position == target.index;

    if (!curValid) {
      // 旧状态可能保留了错误章节（章节索引已变但 curTextChapter 还是旧的）。
      // 必须先显式清空，否则 loadContentAwait 期间/失败后仍会显示旧内容。
      if (cur != null) {
        state = state.copyWith(clearCurTextChapter: true);
      }
      await loadContentAwait(state.durChapterIndex);
    } else {
      // 已加载，刷新视图（对应原项目 callBack?.upContent()）
      postEvent(EventBus.upContent);
    }

    // 下一章节
    final nextIndex = state.durChapterIndex + 1;
    final next = state.preloadedChapterForTarget(
      state.nextTextChapter,
      nextIndex,
    );
    if (nextIndex < state.chapterList.length && next == null) {
      unawaited(loadContentAwait(nextIndex, upContent: false));
    }

    // 上一章节
    final prevIndex = state.durChapterIndex - 1;
    final prev = state.preloadedChapterForTarget(
      state.prevTextChapter,
      prevIndex,
    );
    if (prevIndex >= 0 && prev == null) {
      unawaited(loadContentAwait(prevIndex, upContent: false));
    }
  }
}

/// 翻章组（moveToPrevChapter / moveToNextChapter / moveToNextPage / moveToPrevPage / readAloud）
mixin _ReadBookChapterNavMixin
    on _$ReadBookNotifier, _ReadBookChapterLoadMixin {
  // ---- 由 ReadBookNotifier 提供 ----
  /// [byReadAloud] 本次翻页是否由朗读推进触发
  void _onPageChanged({bool byReadAloud});

  // 下面两个在 _ReadBookChapterLoadMixin 里也声明了，需标 @override
  @override
  void _updateReadAloudNotification({required bool isPlaying});

  @override
  Future<void> saveProgress({bool pageChanged = false});

  /// 切换到上一章（对应原项目 ReadBook.moveToPrevChapter Line 393-419）
  Future<bool> moveToPrevChapter(
    bool showToast, {
    bool toLast = true,
    bool upContentInPlace = true,
    bool byReadAloud = false,
  }) async {
    // 与 moveToNextChapter 同理：朗读推进的翻章需在内容就绪后续接朗读
    if (byReadAloud) pendingReadAloudAfterChapterChange = true;
    if (state.book == null || state.durChapterIndex <= 0) {
      return false;
    }

    final targetIndex = state.durChapterIndex - 1;
    final oldCurChapter = state.curTextChapter;
    final prevChapter = state.preloadedChapterForTarget(
      state.prevTextChapter,
      targetIndex,
    );
    // 对齐原项目 ReadBook.moveToPrevChapter Line 398:
    //   durChapterPos = if (toLast) prevTextChapter?.lastReadLength ?: Int.MAX_VALUE else 0
    // prevTextChapter 未预加载时用 Int.MAX_VALUE, 配合 _contentLoadFinish 从 durChapterPos
    // 重新计算 durPageIndex, 使跨章落到上一章末页(而非首页)。
    final newPos = toLast ? (prevChapter?.lastReadLength ?? 0x7FFFFFFF) : 0;
    final lastPageIndex = toLast && prevChapter != null
        ? prevChapter.pageSize - 1
        : 0;

    state = state.copyWith(
      durChapterPos: newPos,
      durChapterIndex: targetIndex,
      durPageIndex: lastPageIndex,
      // 上一章的“下一章”就是当前章；当前章未加载时也要显式清空，
      // 避免 copyWith 保留一个不属于目标位置的旧引用。
      nextTextChapter: oldCurChapter,
      clearNextTextChapter: oldCurChapter == null,
      curTextChapter: prevChapter,
      clearCurTextChapter: prevChapter == null,
      clearPrevTextChapter: true,
      totalPages: prevChapter?.pageSize ?? 1,
    );

    if (prevChapter == null) {
      await loadContentAwait(targetIndex);
    }

    final preload = targetIndex - 1;
    if (preload >= 0) {
      unawaited(loadContentAwait(preload, upContent: false));
    }

    await saveProgress();
    return true;
  }

  /// 切换到下一章（对应原项目 ReadBook.moveToNextChapter Line 334-360）
  Future<bool> moveToNextChapter(
    bool showToast, {
    bool upContentInPlace = true,
    bool byReadAloud = false,
  }) async {
    // 朗读推进导致的翻章：新章内容加载完成后需要续接朗读，
    // 否则服务仍在运行（isRun 为真）却不再发声。
    if (byReadAloud) pendingReadAloudAfterChapterChange = true;
    if (state.book == null ||
        state.durChapterIndex >= state.chapterList.length - 1) {
      AppLog().putDebug('跳转下一章失败,没有下一章');
      return false;
    }

    final targetIndex = state.durChapterIndex + 1;
    final oldCurChapter = state.curTextChapter;
    final nextChapter = state.preloadedChapterForTarget(
      state.nextTextChapter,
      targetIndex,
    );

    state = state.copyWith(
      durChapterPos: 0,
      durChapterIndex: targetIndex,
      durPageIndex: 0,
      prevTextChapter: oldCurChapter,
      clearPrevTextChapter: oldCurChapter == null,
      curTextChapter: nextChapter,
      clearCurTextChapter: nextChapter == null,
      // 提升后必须清空 nextTextChapter：预加载慢时它可能仍指向同一个对象，
      // 下一次翻章会再次“提升”当前章，导致原地不动且不再触发加载。
      clearNextTextChapter: true,
      totalPages: nextChapter?.pageSize ?? 1,
    );

    if (nextChapter == null) {
      AppLog().putDebug('moveToNextChapter-章节未加载,开始加载');
      await loadContentAwait(targetIndex);
    }

    final preload = targetIndex + 1;
    if (preload < state.chapterList.length) {
      unawaited(loadContentAwait(preload, upContent: false));
    }

    await saveProgress();
    return true;
  }

  /// 朗读推进导致的翻章，等待新章内容就绪后续接朗读
  ///
  /// 对应原项目 curPageChanged -> readAloud(!pause) 的续读机制。
  /// 缺失时会出现「翻到下一章没有声音、但按钮仍显示正在朗读」。
  bool pendingReadAloudAfterChapterChange = false;

  /// 朗读跨章后续接：新章内容就绪后重新启动朗读
  ///
  /// 由章节加载完成处调用；仅在确实是由朗读触发的翻章时才续接。
  @override
  void _continueReadAloudAfterChapterChange() {
    if (!pendingReadAloudAfterChapterChange) return;
    pendingReadAloudAfterChapterChange = false;
    final aloud = ref.read(readAloudProvider);
    if (!aloud.isRun) return;
    unawaited(readAloud());
  }

  /// 翻到下一页（对应原项目 ReadBook.moveToNextPage Line 303-317）
  ///
  /// 同章翻页返回 true; 章末返回 false, 由调用者执行跨章(moveToNextChapter)。
  ///
  /// 对齐原项目: 通过 curTextChapter.getNextPageLength(durChapterPos) 计算下一页
  /// 字符位置并更新 durChapterPos, 同时同步 durPageIndex 并 saveRead(true)。
  /// 若只更新 durPageIndex 不更新 durChapterPos, 重新打开书籍会回到章节首页。
  bool moveToNextPage({bool byReadAloud = false}) {
    final textChapter = state.curTextChapter;
    if (textChapter == null) return false;
    final nextPagePos = textChapter.getNextPageLength(state.durChapterPos);
    if (nextPagePos < 0) {
      // 已是本章最后一页, 返回 false 由调用者跨章
      return false;
    }
    // 页码由字符位置反推，而不是简单 +1：排版变化或 durPageIndex 越界后，
    // 两者可能已经不同步，继续 +1 会落到错误页甚至越界页。
    final nextPageIndex = textChapter.getPageIndexByCharIndex(nextPagePos);
    state = state.copyWith(
      durChapterPos: nextPagePos,
      durPageIndex: nextPageIndex < 0 ? 0 : nextPageIndex,
    );
    unawaited(saveProgress(pageChanged: true));
    _onPageChanged(byReadAloud: byReadAloud);
    return true;
  }

  /// 翻到上一页（对应原项目 ReadBook.moveToPrevPage Line 319-331）
  ///
  /// 同章翻页返回 true; 章首返回 false, 由调用者执行跨章(moveToPrevChapter)。
  ///
  /// 对齐原项目: 通过 curTextChapter.getPrevPageLength(durChapterPos) 计算上一页
  /// 字符位置并更新 durChapterPos, 同时同步 durPageIndex 并 saveRead(true)。
  bool moveToPrevPage({bool byReadAloud = false}) {
    final textChapter = state.curTextChapter;
    if (textChapter == null) return false;
    final prevPagePos = textChapter.getPrevPageLength(state.durChapterPos);
    if (prevPagePos < 0) {
      // 已是本章第一页, 返回 false 由调用者跨章
      return false;
    }
    final prevPageIndex = textChapter.getPageIndexByCharIndex(prevPagePos);
    state = state.copyWith(
      durChapterPos: prevPagePos,
      durPageIndex: prevPageIndex < 0 ? 0 : prevPageIndex,
    );
    unawaited(saveProgress(pageChanged: true));
    _onPageChanged(byReadAloud: byReadAloud);
    return true;
  }

  /// 开始朗读（对应原项目 ReadBook.readAloud Line 1181-1196）
  ///
  /// 如果当前章节已加载完成，则启动朗读服务。
  ///
  /// [rewindToSentenceStart] 是否回退到句首起读。
  /// 传 null 时取 [AppConfig.readAloudStartAtSentence]（默认句首，随备份恢复）；
  /// 「朗读选中内容」类入口应显式传 false，从选中位置精确起读。
  Future<void> readAloud({bool? rewindToSentenceStart}) async {
    if (state.book == null) {
      return;
    }

    final textContent =
        state.curTextChapter?.textPages
            .map((p) => p.text)
            .where((t) => t.isNotEmpty)
            .join('\n') ??
        state.chapterContent;

    if (textContent == null || textContent.isEmpty) {
      return;
    }

    // 起始位置必须由当前阅读进度推导，不能恒为 0。
    // 原项目: ReadAloud.play(pageIndex = ReadBook.durPageIndex, startPos = 0)
    // —— 传的是**页码**；legava 此前传的是 durChapterIndex（章节号），
    // 语义错配，且 paragraphIndex 写死 0，于是每次朗读都从章节首段开始。
    final chapter = state.curTextChapter;
    final rawPageIndex =
        chapter?.getPageIndexByCharIndex(state.durChapterPos) ?? 0;
    final pageIndex = rawPageIndex < 0 ? 0 : rawPageIndex;

    int paragraphIndex = 0;
    int startPos = 0;
    if (chapter != null) {
      // getParagraphNum 返回 1 基的段落号（服务里 nowSpeak = num - 1）
      final num = chapter.getParagraphNum(
        state.durChapterPos,
        AppConfig.instance.readAloudByPage,
      );
      if (num > 0) {
        paragraphIndex = num - 1;
        // 必须带上「段落内偏移」，不能只给段落号：
        // 一个段落被分页切断时，段落首部位于**上一页底部**，而当前页首
        // 是它的下半部分。只按段落号起读会导致朗读从上一页的段落开头开始，
        // 与高亮所在的当前页错位。
        final paragraphs = chapter.getParagraphs(
          AppConfig.instance.readAloudByPage,
        );
        if (paragraphIndex < paragraphs.length) {
          final offset =
              state.durChapterPos - paragraphs[paragraphIndex].chapterPosition;
          if (offset > 0) startPos = offset;
        }
      }
    }

    try {
      // 对应上游 ReadBook.readAloud Line 1209-1214：段落模式走 playParagraph，
      // 且服务已运行但用户已脱离跟随时不得打断当前朗读。
      final paragraphMode = AppConfig.instance.paragraphReadMode;
      if (paragraphMode) {
        final aloud = ref.read(readAloudProvider);
        if (aloud.isRun && !aloud.followReadAloudPosition) return;
      }
      final anchor = state.book?.readConfig?.paragraphAnchor;
      final currentChapter = state.currentChapter;
      final anchorItemId =
          anchor != null && currentChapter != null &&
              anchor.chapterUrl == currentChapter.url
          ? anchor.itemId
          : null;

      final eventData = {
        'play': true,
        'chapterIndex': state.durChapterIndex,
        'pageIndex': pageIndex,
        'paragraphIndex': paragraphIndex,
        'startPos': startPos,
        'rewindToSentenceStart':
            rewindToSentenceStart ??
            AppConfig.instance.readAloudStartAtSentence,
        'textContent': textContent,
        'paragraph': paragraphMode,
        'paragraphPosition': state.durChapterPos,
        'paragraphItemId': anchorItemId,
        'preservePlaybackState': ref.read(readAloudProvider).isRun,
      };

      postEvent(EventBus.readAloudPlay, eventData);

      // 更新朗读通知（播放状态）
      _updateReadAloudNotification(isPlaying: true);
    } catch (e) {
      state = state.copyWith(
        error: I18nFmt.startAloudFailedArg(e),
      );
    }
  }
}

/// 书架与书籍操作组（addToBookshelf / removeFromBookshelf / 进度展示 / deleteBook / loadBookByUrl / updateBook）
mixin _ReadBookShelfMixin on _$ReadBookNotifier {
  // ---- 由 ReadBookNotifier 提供 ----
  BookDao get _bookDao;

  void closeBook();

  /// 加入书架（对应原项目 ReadBookActivity.finish 中的加入书架逻辑）
  Future<void> addToBookshelf() async {
    final book = state.book;
    if (book == null) return;
    book.removeType([BookType.notShelf]);
    await appDb.bookDao.updateBook(book: book);
  }

  /// 从书架移除（对应原项目 ReadBookViewModel.removeFromBookshelf）
  Future<void> removeFromBookshelf() async {
    final book = state.book;
    if (book == null) return;
    await BookHelp.clearCacheByBook(book);
    await appDb.bookDao.deleteBook(book: book);
  }

  /// 获取阅读进度百分比
  double getProgressPercent() {
    if (state.chapterList.isEmpty) return 0.0;
    return (state.durChapterIndex + 1) / state.chapterList.length * 100;
  }

  /// 获取当前页在章节中的位置
  String getCurrentPosition() {
    return '${state.durPageIndex + 1}/${state.totalPages}';
  }

  /// 删除书籍（对应原项目 Book.delete()）
  ///
  /// 如果删除的是当前正在阅读的书籍，会自动清除阅读状态
  ///
  /// [book] 要删除的书籍
  Future<void> deleteBook(Book book) async {
    try {
      if (state.book?.bookUrl == book.bookUrl) {
        closeBook();
      }
      await _bookDao.deleteBook(book: book);
      await appDb.bookChapterDao.deleteByBook(book.bookUrl);
      if (book.isLocal) {
        await BookHelp.clearCacheByBook(book);
      }
      postEvent(EventBus.upBookShelf, book.bookUrl);
    } catch (e) {
      AppLog().put('删除书籍失败', error: e);
      rethrow;
    }
  }

  /// 更新当前书籍（对应原项目 ReadBook.book = book）
  ///
  /// 用于在书籍信息编辑后同步更新 ReadBook 的状态
  ///
  /// [book] 更新后的书籍对象
  void updateBook(Book book) {
    if (state.book?.bookUrl == book.bookUrl) {
      state = state.copyWith(book: book);
    }
  }
}

/// 刷新与正文处理组（refreshChapterList / refreshContentAfter / refreshContentAll / reverseContent / refreshImage / reverseRemoveSameTitle）
mixin _ReadBookRefreshMixin
    on
        _$ReadBookNotifier,
        _ReadBookPreDownloadMixin,
        _ReadBookChapterLoadMixin {
  // ---- 由 ReadBookNotifier 提供 ----
  Future<void> loadChapterList(String bookUrl);

  void clearTextChapter();

  /// 刷新章节列表
  Future<void> refreshChapterList() async {
    if (state.book == null) return;
    await loadChapterList(state.book!.bookUrl);
  }

  /// 刷新当前章节及后续章节内容（对应原项目 refreshContentAfter）
  Future<void> refreshContentAfter() async {
    final book = state.book;
    if (book == null) return;
    // 清除当前章节及后续章节的缓存
    for (int i = state.durChapterIndex; i < state.chapterList.length; i++) {
      _downloadedChapters.remove(i);
      _downloadFailChapters.remove(i);
    }
    await BookHelp.clearCacheByBook(book);
    // 重新加载当前章节
    await loadContentAwait(state.durChapterIndex);
  }

  /// 刷新全部章节内容（对应原项目 refreshContentAll）
  Future<void> refreshContentAll() async {
    final book = state.book;
    if (book == null) return;
    // 清除所有章节的缓存和下载状态
    _downloadedChapters.clear();
    _downloadFailChapters.clear();
    await BookHelp.clearCacheByBook(book);
    // 重新加载当前章节
    await loadContentAwait(state.durChapterIndex);
  }

  /// 重取当前章及前后预加载章节的正文与图片资源
  /// （对应原项目 ReadBookViewModel.refreshResources，菜单「刷新全部数据」）
  ///
  /// 与 [refreshContentAll] 的区别：那个只清缓存、之后翻到哪章联网到哪章；
  /// 本方法**立即**重新拉取范围内的章节，并且删掉这些章节正文里引用的
  /// 图片缓存——源站换了图、或想重置图片清晰度时，只有删掉图片缓存重下
  /// 才有意义（对应原项目 ResourceRefresh.refreshBookResources 的 staging
  /// + ImageProvider.replaceResources 流程，Flutter 端落为逐章重下）。
  ///
  /// [includePreloaded] 是否包含前后预加载章节（对应原项目同名参数）。
  Future<void> refreshResources({bool includePreloaded = true}) async {
    final book = state.book;
    if (book == null || book.isLocal) return;
    final chapterList = state.chapterList;
    final current = state.durChapterIndex;
    if (chapterList.isEmpty) return;

    // 范围与处理顺序（由近及远）见 [computeResourceRefreshIndexes]
    final indexes = computeResourceRefreshIndexes(
      current: current,
      chapterCount: chapterList.length,
      preDownloadNum: AppConfig.instance.preDownloadNum,
      includePreloaded: includePreloaded,
    );

    for (var i = indexes.first; i <= indexes.last; i++) {
      _downloadedChapters.remove(i);
      _downloadFailChapters.remove(i);
    }

    for (final i in indexes) {
      final chapter = chapterList[i];
      if (chapter.isVolume) continue;
      try {
        // 先把旧正文里的图片地址拿出来：删掉正文缓存后就取不到了
        final oldContent = await BookHelp.getContent(book, chapter);
        if (oldContent != null && oldContent.isNotEmpty) {
          await for (final src in BookHelp.flowImages(chapter, oldContent)) {
            try {
              await BookHelp.deleteImageCache(book, src);
            } catch (_) {
              // 单张图片删除失败不阻塞其余章节
            }
          }
        }
        await BookHelp.delContent(book, chapter);
        // 立即重新下载该章（对应原项目 prepared 阶段重新拉正文与图片）
        await _cacheBookNotifier.download(book.bookUrl, chapter);
        _downloadedChapters.add(i);
      } catch (e) {
        AppLog().putDebug('刷新全部数据失败: ${chapter.title}\n$e');
        _downloadFailChapters[i] = (_downloadFailChapters[i] ?? 0) + 1;
      }
    }

    // 重新加载当前章节显示（对应原项目 onPublished 里的 loadContent）
    await loadContentAwait(current);
  }

  /// 倒序内容（对应原项目 ReadBookViewModel.reverseContent）
  Future<void> reverseContent(Book book) async {
    clearTextChapter();
    final chapterList = state.chapterList;
    if (chapterList.isEmpty) return;
    // 反转章节列表
    final reversedList = chapterList.reversed.toList();
    for (var i = 0; i < reversedList.length; i++) {
      reversedList[i].index = i;
    }
    state = state.copyWith(chapterList: reversedList);
    await loadContentAwait(state.durChapterIndex);
  }

  /// 刷新图片（对应原项目 ReadBookViewModel.refreshImage Line 499-509）
  ///
  /// 删除图片缓存后重新加载内容
  Future<void> refreshImage(String src) async {
    final book = state.book;
    if (book == null) return;
    try {
      // 对应原项目: BookHelp.getImage(book, src) -> 删除缓存文件
      await BookHelp.deleteImageCache(book, src);
    } catch (e) {
      // 删除缓存失败，继续重新加载
    }
    // 对应原项目: ReadBook.loadContent(false)
    await loadContentAwait(state.durChapterIndex);
  }

  /// 移除重复标题（对应原项目 ReadBookViewModel.reverseRemoveSameTitle）
  Future<void> reverseRemoveSameTitle() async {
    final textChapter = state.curTextChapter;
    if (textChapter != null && !textChapter.sameTitleRemoved) {
      // 未找到可移除的重复标题
    }
    clearTextChapter();
    await loadContentAwait(state.durChapterIndex);
  }
}

/// 计算「刷新全部数据」要重取的章节索引（由近及远排序）
///
/// 对应原项目 ReadBookViewModel.refreshResources Line 470-480：
/// ```kotlin
/// val before = if (includePreloaded) maxOf(1, minOf(5, AppConfig.preDownloadNum)) else 0
/// val after = if (includePreloaded) maxOf(1, AppConfig.preDownloadNum) else 0
/// val indexes = maxOf(0, currentIndex - before)..minOf(ReadBook.chapterSize - 1, currentIndex + after)
/// // chapters.sortedBy { kotlin.math.abs(it.index - currentIndex) }
/// ```
///
/// 前 -> 5 封顶（向后只需要刚好够翻页预览的少量章节），后 -> preDownloadNum。
List<int> computeResourceRefreshIndexes({
  required int current,
  required int chapterCount,
  required int preDownloadNum,
  bool includePreloaded = true,
}) {
  if (chapterCount <= 0) return const [];
  final before = includePreloaded
      ? math.max(1, math.min(5, preDownloadNum))
      : 0;
  final after = includePreloaded ? math.max(1, preDownloadNum) : 0;
  final from = math.max(0, current - before);
  final to = math.min(chapterCount - 1, current + after);
  if (from > to) return const [];
  final indexes = List<int>.generate(to - from + 1, (i) => from + i)
    ..sort((a, b) => (a - current).abs() - (b - current).abs());
  return indexes;
}

/// 阅读进度组（syncProgress / setProgress / saveCurrentBookProgress / restoreLastBookProgress / clearLastBookProgress / upBookSource / replaceRuleChanged）
mixin _ReadBookProgressMixin
    on _$ReadBookNotifier, _ReadBookChapterLoadMixin, _ReadBookInitMixin {
  // ---- 由 ReadBookNotifier 提供 ----
  // 这三个在前面的 mixin 里也声明过，需标 @override
  @override
  BookDao get _bookDao;

  @override
  Future<BookSource?> _getBookSource(Book book);

  @override
  Future<void> saveProgress({bool pageChanged = false});

  /// 同步阅读进度（对应原项目 ReadBook.syncProgress Line 253-283）
  Future<void> syncProgress({
    void Function(BookProgress progress)? newProgressAction,
    VoidCallback? uploadSuccessAction,
    VoidCallback? syncSuccessAction,
  }) async {
    if (!_inBookshelf || state.book == null) return;
    if (!AppConfig().syncBookProgress) return;

    try {
      final book = state.book!;
      final progress = await AppWebDav().getBookProgress(book);

      if (progress == null ||
          progress.durChapterIndex < book.durChapterIndex ||
          (progress.durChapterIndex == book.durChapterIndex &&
              progress.durChapterPos < book.durChapterPos)) {
        // 对应原项目: AppWebDav.uploadBookProgress(BookProgress(book), uploadSuccessAction)
        await AppWebDav.uploadBookProgressWithCallback(
          BookProgress.fromBook(book),
          onSuccess: uploadSuccessAction,
        );
        await _bookDao.updateBook(book: book);
      } else if (progress.durChapterIndex > book.durChapterIndex ||
          progress.durChapterPos > book.durChapterPos) {
        newProgressAction?.call(progress);
      } else {
        syncSuccessAction?.call();
      }
    } catch (e) {
      AppLog().put('拉取阅读进度失败', error: e);
    }
  }

  /// 设置进度（对应原项目 ReadBook.setProgress Line 196-207）
  Future<void> setProgress(BookProgress progress) async {
    if (state.book == null) return;

    final chapterSize = state.chapterList.length;
    if (progress.durChapterIndex >= chapterSize) return;

    if (state.durChapterIndex != progress.durChapterIndex ||
        state.durChapterPos != progress.durChapterPos) {
      postEvent(EventBus.showLoading);

      if (progress.durChapterIndex == state.durChapterIndex) {
        final pageIndex =
            state.curTextChapter?.getPageIndexByCharIndex(
              progress.durChapterPos,
            ) ??
            0;
        state = state.copyWith(
          durChapterPos: progress.durChapterPos,
          durPageIndex: pageIndex,
        );
        postEvent(EventBus.upContent);
      } else {
        state = state.copyWith(
          durChapterIndex: progress.durChapterIndex,
          durChapterPos: progress.durChapterPos,
          durPageIndex: 0,
          clearTextChapters: true,
        );
        await loadContentAwait(progress.durChapterIndex, resetPageOffset: true);
        final pageIndex =
            state.curTextChapter?.getPageIndexByCharIndex(
              progress.durChapterPos,
            ) ??
            0;
        state = state.copyWith(durPageIndex: pageIndex);
      }

      await saveProgress();
    }
  }

  /// 暂时保存跳转前进度（对应原项目 ReadBook.saveCurrentBookProgress Line 211-214）
  void saveCurrentBookProgress() {
    if (_lastBookProgress != null) return;
    final book = state.book;
    if (book == null) return;
    _lastBookProgress = BookProgress.fromBook(book);
  }

  /// 恢复跳转前进度（对应原项目 ReadBook.restoreLastBookProgress Line 217-221）
  Future<void> restoreLastBookProgress() async {
    final progress = _lastBookProgress;
    if (progress == null) return;
    await setProgress(progress);
    _lastBookProgress = null;
  }

  /// 获取跳转前进度（对应原项目 ReadBook.lastBookProgress getter）
  BookProgress? get lastBookProgress => _lastBookProgress;

  /// 清除跳转前进度（对应原项目 ReadBook.lastBookProgress = null）
  void clearLastBookProgress() {
    _lastBookProgress = null;
  }

  /// 更新书源（对应原项目 ReadBookViewModel.upBookSource Line 337-344）
  ///
  /// 书源编辑后重新加载书源并刷新内容
  Future<void> upBookSource(VoidCallback? success) async {
    final book = state.book;
    if (book == null) return;
    final bookSource = await _getBookSource(book);
    if (bookSource != null) {
      state = state.copyWith(bookSource: bookSource);
    }
    success?.call();
  }

  /// 替换规则变化后刷新内容（对应原项目 ReadBookViewModel.replaceRuleChanged Line 346-352）
  ///
  /// 清除文本章节缓存并重新加载内容
  Future<void> replaceRuleChanged() async {
    state.curTextChapter?.clearSearchResult();
    state.prevTextChapter?.clearSearchResult();
    state.nextTextChapter?.clearSearchResult();
    await loadContentAwait(state.durChapterIndex);
  }

  /// 保存本书手动选择的替换规则 ID 列表（对应原项目 ManualReplaceRulesDialog 的
  /// `book.config.manualReplaceRuleIds = ids; ReadBook.saveRead(); replaceRuleChanged()`）
  ///
  /// [ids] 选中的替换规则 ID；空列表表示「一本都不应用」（上游语义）。
  Future<void> saveManualReplaceRuleIds(List<int> ids) async {
    final book = state.book;
    if (book == null) return;
    book.config.manualReplaceRuleIds = ids;
    await appDb.bookDao.updateBook(book: book);
    state = state.copyWith(book: book);
    await replaceRuleChanged();
  }

  /// 准备重新导入本书书源（对应上游 ReadBookViewModel.prepareSourceReimport）
  ///
  /// 读取当前书籍的来源书源并序列化为 JSON，通过 [EventBus.sourceReimport]
  /// 通知阅读页打开导入对比弹窗（复用已安装书源的替换与预览）。
  /// 载荷为 [bookUrl, sourceUrl, sourceJson]；sourceJson 为空表示未找到书源
  /// （由阅读页提示）。取消则保留原书源；确认后由导入流程刷新 [bookSource]，
  /// 下一次未缓存请求即使用更新规则，阅读进度不变。
  Future<void> prepareSourceReimport() async {
    final book = state.book;
    if (book == null || book.isLocal) return;
    final bookUrl = book.bookUrl;
    final sourceUrl = book.origin;
    final source = await appDb.bookSourceDao.getBookSource(sourceUrl);
    final json = source == null ? '' : jsonEncode(source.toJson());
    postEvent(EventBus.sourceReimport, [bookUrl, sourceUrl, json]);
  }
}

/// 生命周期组（closeBook / releaseAndCancel / clearExpiredChapterLoadingJob）
mixin _ReadBookLifecycleMixin
    on
        _$ReadBookNotifier,
        _ReadBookChangeSourceMixin,
        _ReadBookPreDownloadMixin {
  // ---- 由 ReadBookNotifier 提供 ----
  Map<int, Completer<void>> get _chapterLoadingJobs;

  @override
  Set<int> get _loadingChapters;

  /// 关闭书籍
  void closeBook() {
    state = const ReadBookState();
  }

  /// 释放资源并取消所有任务（对应原项目 ReadBook.releaseAndCancel Line 1011-1021）
  ///
  /// 对齐原项目: 只取消后台任务并清空 msg, **不清空 book/curTextChapter 等 state**。
  /// 退出阅读页面后保留 state, 重开同一本书时 initBookForRead 的 isSameBook 判定为 true,
  /// 走 upData 路径保留已加载的 TextChapter, 避免重复加载。
  /// state 的完全清空由 [closeBook] 负责。
  void releaseAndCancel({String? forBookUrl}) {
    // 快速切书保护：旧阅读页 dispose 时新书可能已经开始加载。
    // 此时 state.book 已换成新书，旧页面的取消动作会打断新书的章节加载/换源
    // （表现为新书一直"加载中"）。只在仍是同一本书时才取消。
    final currentUrl = state.book?.bookUrl;
    if (forBookUrl != null && currentUrl != null && currentUrl != forBookUrl) {
      return;
    }

    // 取消换源操作（对应原项目 coroutineContext.cancelChildren() 取消 changeSourceCoroutine）
    // 不取消会导致退出后 _autoChangeSource/changeTo 继续运行, 设置 msg="加载中..."，
    // 重新打开同一书籍时 msg 残留，页面一直显示"正在加载中..."。
    // 置 null 防止已取消任务的 finally 块判定 _changeSourceCompleter == myCompleter
    // 而错误清除新会话设置的 msg。
    _changeSourceCompleter?.completeError(Exception('换源任务已取消'));
    _changeSourceCompleter = null;

    // 取消所有章节加载任务
    clearExpiredChapterLoadingJob(true);

    // 取消预下载任务（_cancelAllDownloads 会完成队列中等待的 completer 并清空）
    unawaited(cancelPreDownloadTask());
    // 兜底: 即使预下载 completer 已失效, 也确保下载队列被清空, 防止槽位等待者泄漏
    _cancelAllDownloads();

    // 清空章节加载/预下载的瞬态索引。
    // loadContentAwait 用 _loadingChapters 去重(line 1863), 退出时若仍有 in-flight
    // 加载任务未结束, 其索引会残留, 导致重新打开同一书籍时 loadContentAwait 命中
    // 去重直接 return, curTextChapter 不加载 → 阅读界面卡死。
    _loadingChapters.clear();
    _downloadedChapters.clear();
    _downloadFailChapters.clear();

    // 对齐原项目 ReadBook.kt Line 1012: msg = null
    // 仅清空 msg, 保留 book/curTextChapter 等 state。
    state = state.copyWith(clearMsg: true);
  }

  /// 清除过期的章节加载任务（对应原项目 ReadBook.clearExpiredChapterLoadingJob）
  ///
  /// [clearAll] 是否清除所有任务（true）还是只清除过期任务（false）
  void clearExpiredChapterLoadingJob(bool clearAll) {
    if (clearAll) {
      // 取消所有任务
      for (final completer in _chapterLoadingJobs.values) {
        if (!completer.isCompleted) {
          completer.completeError(Exception('章节加载任务已取消'));
        }
      }
      _chapterLoadingJobs.clear();
    } else {
      // 只清除过期任务（非当前/上一/下一章节）
      final validIndices = {
        state.durChapterIndex - 1,
        state.durChapterIndex,
        state.durChapterIndex + 1,
      };
      final expiredKeys = _chapterLoadingJobs.keys
          .where((index) => !validIndices.contains(index))
          .toList();
      for (final key in expiredKeys) {
        final completer = _chapterLoadingJobs[key];
        if (completer != null && !completer.isCompleted) {
          completer.completeError(Exception('章节加载任务已过期'));
        }
        _chapterLoadingJobs.remove(key);
      }
    }
  }
}

/// 内容获取组（_getNetworkBookContent / _getCacheFile / _getBookSource / _updateReadAloudNotification）
