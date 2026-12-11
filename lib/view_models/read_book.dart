/// 阅读器核心Model - 对应原 Android 项目的 ReadBook.kt
///
/// 负责管理阅读状态、章节加载、进度保存等核心阅读功能
library;

import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:legava/constants/constants.dart';
import 'package:legava/helpers/config/read_book_config.dart'; // ReadBookConfig
import 'package:legava/helpers/source/source_call_back.dart'; // 书源事件回调
import 'package:legava/services/read_record_cover_cache.dart'; // 阅读记录封面快照
import 'package:legava/view_models/read/page/provider/text_page_factory.dart'; // 相邻章预取阈值
import 'package:legava/view_models/read_aloud.dart'; // ReadAloudNotifier, readAloudProvider
import 'package:legava/data/app_database.dart';
import 'package:legava/data/dao/book_chapter_dao.dart';
import 'package:legava/data/dao/book_dao.dart';
import 'package:legava/data/dao/read_record_dao.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/helpers/book/book_help.dart';
import 'package:legava/data/entities/book_progress.dart'; // BookProgress
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/data/entities/replace_rule.dart' as replace_rule;
import 'package:legava/data/entities/read_record.dart'; // ReadRecord - 阅读记录
import 'package:legava/helpers/app_webdav.dart'; // AppWebDav - 进度同步
import 'package:legava/helpers/book/content_processor.dart';
// BookHelp - 书籍帮助类
import 'package:legava/helpers/config/app_config.dart'; // AppConfig - 应用配置
import 'package:legava/view_models/cache_book.dart'; // CacheBook - 缓存管理
import 'package:legava/view_models/web_book.dart'; // WebBook - 网络书籍内容获取
import 'package:legava/services/audio_service_handler.dart'; // 音频服务处理器
import 'package:legava/view_models/read/page/entities/replace_preview.dart'; // 替换预览
import 'package:legava/view_models/read/page/entities/text_chapter.dart';
import 'package:legava/view_models/read/page/provider/chapter_provider.dart';
import 'package:legava/models/local_book/epub_file.dart';
import 'package:legava/view_models/local_book.dart'; // LocalBookUtils
import 'package:legava/models/local_book/mobi_file.dart';
import 'package:legava/models/local_book/pdf_file.dart';
// Riverpod Ref
import 'package:legava/models/local_book/text_file.dart';
import 'package:legava/models/local_book/umd_file.dart';

part 'read_book.g.dart';
part 'read_book_parts.dart';

/// 阅读状态枚举
enum ReadStatus {
  idle, // 空闲
  loading, // 加载中
  reading, // 阅读中
  error, // 错误
}

/// 阅读器状态
class ReadBookState {
  /// 当前书籍
  final Book? book;

  /// 当前章节索引
  final int durChapterIndex;

  /// 当前页面索引
  final int durPageIndex;

  /// 当前章节内容
  final String? chapterContent;

  /// 章节列表
  final List<BookChapter> chapterList;

  /// 阅读状态
  final ReadStatus status;

  /// 错误信息
  final String? error;

  /// 是否正在加载章节
  final bool isLoadingChapter;

  /// 总页数
  final int totalPages;

  /// 章节内字符位置（对应原项目 durChapterPos）
  final int durChapterPos;

  /// 排版后的章节（对应原项目 cur/prev/nextTextChapter）
  /// 当前章节（已排版）
  final TextChapter? curTextChapter;

  /// 替换预览章节（对应原项目双指长按预览）
  ///
  /// 非空时界面显示它，代替 [curTextChapter]；松开手指后清空。
  /// 预览只是临时展示，不影响进度与已加载的章节。
  final TextChapter? replacePreviewChapter;

  /// 界面实际应显示的章节：预览优先
  TextChapter? get displayTextChapter =>
      replacePreviewChapter ?? curTextChapter;

  final TextChapter? prevTextChapter;
  final TextChapter? nextTextChapter;

  /// 阅读页提示（对应原项目 ReadBook.msg）
  final String? msg;

  /// 初始化是否完成（对应原项目 ReadBookViewModel.isInitFinish）
  final bool isInitFinish;

  /// Web 阅读进度（对应原项目 ReadBook.webBookProgress）
  /// 用于通过 API 更新当前正在阅读的书籍的进度
  final BookProgress? webBookProgress;

  /// 当前书源（对应原项目 ReadBook.bookSource）
  final BookSource? bookSource;

  /// 本地书籍文件是否存在错误（文件被删除或无法访问）
  final bool localFileError;

  const ReadBookState({
    this.book,
    this.durChapterIndex = 0,
    this.durPageIndex = 0,
    this.durChapterPos = 0,
    this.chapterContent,
    this.chapterList = const [],
    this.status = ReadStatus.idle,
    this.error,
    this.isLoadingChapter = false,
    this.totalPages = 1,
    this.curTextChapter,
    this.replacePreviewChapter,
    this.prevTextChapter,
    this.nextTextChapter,
    this.msg,
    this.isInitFinish = false,
    this.webBookProgress,
    this.bookSource,
    this.localFileError = false,
  });

  /// 内容是否加载完成（对应原项目 ReadBook.contentLoadFinish）
  bool get contentLoadFinish =>
      curTextChapter != null || (msg != null && msg!.isNotEmpty);

  ReadBookState copyWith({
    Book? book,
    int? durChapterIndex,
    int? durPageIndex,
    int? durChapterPos,
    String? chapterContent,
    List<BookChapter>? chapterList,
    ReadStatus? status,
    String? error,
    bool? isLoadingChapter,
    int? totalPages,
    TextChapter? curTextChapter,
    TextChapter? replacePreviewChapter,
    TextChapter? prevTextChapter,
    TextChapter? nextTextChapter,
    String? msg,
    bool? isInitFinish,
    BookProgress? webBookProgress,
    BookSource? bookSource,
    bool clearTextChapters = false,
    bool clearCurTextChapter = false,
    bool clearReplacePreviewChapter = false,
    bool clearPrevTextChapter = false,
    bool clearNextTextChapter = false,
    bool clearMsg = false,
    bool localFileError = false,
  }) {
    return ReadBookState(
      book: book ?? this.book,
      durChapterIndex: durChapterIndex ?? this.durChapterIndex,
      durPageIndex: durPageIndex ?? this.durPageIndex,
      durChapterPos: durChapterPos ?? this.durChapterPos,
      chapterContent: chapterContent ?? this.chapterContent,
      chapterList: chapterList ?? this.chapterList,
      status: status ?? this.status,
      error: error,
      isLoadingChapter: isLoadingChapter ?? this.isLoadingChapter,
      totalPages: totalPages ?? this.totalPages,
      curTextChapter: clearTextChapters || clearCurTextChapter
          ? null
          : (curTextChapter ?? this.curTextChapter),
      replacePreviewChapter: clearReplacePreviewChapter
          ? null
          : (replacePreviewChapter ?? this.replacePreviewChapter),
      prevTextChapter: clearTextChapters || clearPrevTextChapter
          ? null
          : (prevTextChapter ?? this.prevTextChapter),
      nextTextChapter: clearTextChapters || clearNextTextChapter
          ? null
          : (nextTextChapter ?? this.nextTextChapter),
      msg: clearMsg ? null : (msg ?? this.msg),
      isInitFinish: isInitFinish ?? this.isInitFinish,
      webBookProgress: webBookProgress ?? this.webBookProgress,
      bookSource: bookSource ?? this.bookSource,
      localFileError: localFileError,
    );
  }

  /// 取出与目标章节索引匹配、且已完成排版的预加载章节。
  ///
  /// 不能只看预加载字段非空：它可能保留的是旧章节，也可能是预加载失败留下的
  /// 半成品。直接提升会把错误章节当成目标章节，随后又因为 `curTextChapter`
  /// 非空跳过加载，正文就会停在旧章节或空章节上。
  TextChapter? preloadedChapterForTarget(
    TextChapter? chapter,
    int targetIndex,
  ) {
    if (chapter == null || !chapter.isCompleted || chapter.pageSize <= 0) {
      return null;
    }
    if (targetIndex < 0 || targetIndex >= chapterList.length) {
      return null;
    }
    // TextChapter.position 保存的是 BookChapter.index；正常情况下与列表下标
    // 一致，但目录被重新解析后两者可能短暂不同，以列表里的章节 index 为准。
    return chapter.position == chapterList[targetIndex].index ? chapter : null;
  }

  /// 是否有上一章节
  bool get hasPrevChapter => durChapterIndex > 0;

  /// 是否有下一章节
  bool get hasNextChapter => durChapterIndex < chapterList.length - 1;

  /// 是否有上一页
  bool get hasPrevPage => durPageIndex > 0;

  /// 是否有下一页
  bool get hasNextPage {
    final pages = curTextChapter?.pageSize ?? totalPages;
    return durPageIndex < pages - 1;
  }

  /// 当前章节
  BookChapter? get currentChapter {
    if (chapterList.isEmpty || durChapterIndex >= chapterList.length) {
      return null;
    }
    return chapterList[durChapterIndex];
  }
}

/// 阅读器Notifier
@Riverpod(keepAlive: true)
class ReadBookNotifier extends _$ReadBookNotifier
    with
        _ReadBookPreDownloadMixin,
        _ReadBookChangeSourceMixin,
        _ReadBookChapterLoadMixin,
        _ReadBookInitMixin,
        _ReadBookBookDataMixin,
        _ReadBookChapterNavMixin,
        _ReadBookShelfMixin,
        _ReadBookRefreshMixin,
        _ReadBookProgressMixin,
        _ReadBookLifecycleMixin {
  @override
  BookDao get _bookDao => appDb.bookDao;
  @override
  BookChapterDao get _chapterDao => appDb.bookChapterDao;
  ReadRecordDao get _readRecordDao => appDb.readRecordDao; // 阅读记录DAO
  // 实现 _ReadBookPreDownloadMixin 声明的抽象成员（预下载组用到）
  //
  // 必须走 provider 取 notifier：CacheBookNotifier 是 Riverpod Notifier，
  // 手工 `new` 出来的实例没有绑定 element，读写 `state` 会抛 StateError。
  //
  // 写成 getter 有两个原因：
  // 1. 字段初始化早于 element 注入，构造期拿不到 ref；
  // 2. 用 `ref.read` 而不是全局 `appContainer`，才能尊重测试里的
  //    `cacheBookProvider.overrideWith(...)` —— 走全局容器会绕过 override，
  //    拿到另一个实例。
  @override
  CacheBookNotifier get _cacheBookNotifier =>
      ref.read(cacheBookProvider.notifier);

  @override
  ReadBookState build() {
    // dispose 时清除「只读旁路」，与 audio_play / cache_book / read_aloud /
    // read_manga 四个同类保持一致（它们都是在 build 里写 _instance、
    // 在 ref.onDispose 里清空）。
    //
    // 这里略有不同的地方：_instance 不是 build 写的，而是 main.dart 通过
    // setInstance() 注入的；但注入的正是本 provider 创建的那个实例，
    // 所以生命周期仍然与 provider 一致，可以在这里注册清理。
    //
    // 不清理的后果：容器销毁后 instance 仍指向已失效的实例，
    // SourceHelp.getBookSource 会把它持有的 bookSource 当成有效的内存缓存。
    //
    // `== this` 守卫不可省：新实例已建立时，旧实例的 dispose 不能把新引用清掉。
    ref.onDispose(() {
      if (_instance == this) {
        _instance = null;
      }
      // PDFium 文档持有原生资源，阅读页销毁后必须释放。
      PdfFile.clearCache();
    });
    return const ReadBookState();
  }

  // 全局音频服务处理器引用
  static LegavaAudioHandler? _audioHandler;

  // 全局 ReadBookNotifier 引用（用于在其他模块中调用）
  //
  // **只读旁路**：由 `main.dart` 的 [setInstance] 注入，dispose 时清除
  // （清除逻辑见 [build] 里注册的 ref.onDispose），供拿不到 `ref` 的模块读取。
  // 这里只是读取，**绝不要写成 `ReadBookNotifier()`** —— Riverpod Notifier
  // 手工 new 的实例没有绑定 element，读写 `state` 会抛 StateError
  // （详见评审文档阶段 4-D）。
  static ReadBookNotifier? _instance;

  // 阅读时间统计（对应原项目 ReadBook.readStartTime, readRecord）
  DateTime? _readStartTime; // 阅读开始时间
  ReadRecord? _currentReadRecord; // 当前阅读记录

  bool get inBookshelf => _inBookshelf;

  // ==================== 线程安全机制（对应原项目章节加载锁）====================

  /// 章节加载任务映射（对应原项目 chapterLoadingJobs）
  /// 用于管理和取消正在进行的章节加载任务
  /// 正在加载的章节索引集合（对应原项目 loadingChapters）
  /// 由母类持有：预下载 mixin 与章节加载 mixin 都要读写它
  @override
  final Set<int> _loadingChapters = {};

  @override
  final Map<int, Completer<void>> _chapterLoadingJobs = {};

  /// 上一章节加载锁（对应原项目 prevChapterLoadingLock）
  final _prevChapterLoadingLock = _SimpleMutex();

  /// 当前章节加载锁（对应原项目 curChapterLoadingLock）
  final _curChapterLoadingLock = _SimpleMutex();

  /// 下一章节加载锁（对应原项目 nextChapterLoadingLock）
  final _nextChapterLoadingLock = _SimpleMutex();

  /// 章节加载锁映射，根据 offset 获取对应的锁
  @override
  _SimpleMutex _getChapterLoadingLock(int offset) {
    switch (offset) {
      case -1:
        return _prevChapterLoadingLock;
      case 0:
        return _curChapterLoadingLock;
      case 1:
        return _nextChapterLoadingLock;
      default:
        return _SimpleMutex();
    }
  }

  /// 设置音频服务处理器（在 main.dart 初始化后调用）
  static void setAudioHandler(LegavaAudioHandler handler) {
    _audioHandler = handler;
  }

  /// 设置 ReadBookNotifier 实例（在 main.dart 初始化后调用）
  static void setInstance(ReadBookNotifier notifier) {
    _instance = notifier;
  }

  /// 获取 ReadBookNotifier 实例
  static ReadBookNotifier? get instance => _instance;

  /// 获取当前书籍（对应原项目 ReadBook.book）
  /// 提供公开访问入口，避免外部直接访问 StateNotifier 的受保护成员 state
  Book? get book => state.book;

  /// 获取当前书源（对应原项目 ReadBook.bookSource）
  /// 提供公开访问入口，供 SourceHelp 等外部模块检查内存缓存
  BookSource? get bookSource => state.bookSource;

  /// 当前页码（对应原项目 ReadBook.durPageIndex）
  /// 提供公开访问入口，避免外部直接访问受保护成员 state
  int get durPageIndex => state.durPageIndex;

  /// 当前 TextChapter（对应原项目 ReadBook.curTextChapter）
  /// 提供公开访问入口，避免外部直接访问受保护成员 state
  TextChapter? get curTextChapter => state.curTextChapter;

  /// 当前章节元数据（对应 ReadBookState.currentChapter）
  ///
  /// 供段落朗读会话记录 chapterUrl，避免服务层直接访问 state。
  BookChapter? get currentChapter => state.currentChapter;

  /// 下一章 TextChapter（供朗读服务预下载下一章音频）
  /// 提供公开访问入口，避免外部直接访问受保护成员 state
  TextChapter? get nextTextChapter => state.nextTextChapter;

  /// 打开书籍
  Future<void> openBook(Book book, {int chapterIndex = 0}) async {
    state = state.copyWith(
      book: book,
      durChapterIndex: chapterIndex,
      durPageIndex: 0,
      status: ReadStatus.loading,
    );

    try {
      // 加载章节列表
      await loadChapterList(book.bookUrl);
      if (!ref.mounted) return;

      // 加载章节内容
      await loadChapterContent(chapterIndex);
      if (!ref.mounted) return;

      // 更新阅读时间
      book.durChapterTime = DateTime.now().millisecondsSinceEpoch;
      await _bookDao.updateBook(book: book);
      if (!ref.mounted) return;

      state = state.copyWith(status: ReadStatus.reading);
    } catch (e) {
      if (!ref.mounted) rethrow;
      state = state.copyWith(
        status: ReadStatus.error,
        error: I18nFmt.openBookFailedArg(e),
      );
    }
  }

  /// 加载章节列表（对应原项目 ReadBookViewModel.loadChapterList Line 181-187）
  ///
  /// 对齐原项目: 调用 loadChapterListAwait，成功时清除 msg。
  /// 失败时 loadChapterListAwait 内部已调用 upMsg 显示错误消息，无需额外处理。
  @override
  Future<void> loadChapterList(String bookUrl) async {
    final book = state.book;
    if (book == null) return;
    if (await loadChapterListAwait(book)) {
      upMsg(null);
    }
  }

  /// 加载章节内容（委托 [loadContentAwait]）
  @override
  Future<void> loadChapterContent(int chapterIndex) async {
    await loadContentAwait(
      chapterIndex,
      upContent: true,
      resetPageOffset: true,
    );
  }

  /// 获取网络书籍内容（对应原项目 BookHelp.getContent Line 400-421）
  ///
  /// 逻辑：
  /// 1. 检查缓存文件是否存在
  /// 2. 如果存在，直接返回缓存内容
  /// 3. 如果不存在，尝试从书源下载
  /// 4. 如果没有书源，返回错误提示
  ///
  /// [book] 书籍实体
  /// [chapter] 章节实体
  /// 返回：章节内容字符串
  @override
  Future<String> _getNetworkBookContent(Book book, BookChapter chapter) async {
    try {
      // 1. 检查缓存文件是否存在。
      //
      // 必须和 BookHelp.saveContent() 使用同一套路径，即 [AppPaths.bookCacheDir]。
      // 历史实现在这里直接用 getExternalStorageDirectory()：后者在 Windows/iOS
      // 上不可用，在 Android 上也与文档目录不同，会导致已缓存章节被当成未缓存。
      final cachedContent = await BookHelp.getContent(book, chapter);
      if (cachedContent != null && cachedContent.isNotEmpty) {
        return cachedContent;
      }

      // 2. 缓存不存在，尝试从书源下载

      // 3. 获取书源（已实现）
      final bookSource = await _getBookSource(book);

      if (bookSource == null) {
        // 4. 没有书源，返回错误
        final errorMsg = AppI18n.t('load_content_failed_no_source');
        return errorMsg;
      }

      // 5. 从书源下载内容（已实现）

      try {
        // 1. 获取或创建缓存任务（对应原项目 CacheBook 初始化）
        final cacheTask = await _cacheBookNotifier.getOrCreate(
          bookSource,
          book,
        );

        // 2. 下载章节
        final content = await _cacheBookNotifier.downloadByTask(
          cacheTask,
          chapter,
        );

        return content;
      } catch (e) {
        AppLog().put('加载正文出错', error: e);
        return I18nFmt.loadContentFailedArg(e);
      }
    } catch (e) {
      AppLog().put('加载正文出错', error: e);
      return I18nFmt.loadContentFailedArg(e);
    }
  }

  /// 获取书源（内部方法）
  ///
  /// 对应原项目 ReadBook.bookSource getter
  /// 通过 book.origin（书源 URL）从 BookSourceDao 获取书源
  @override
  Future<BookSource?> _getBookSource(Book book) async {
    try {
      // 从 BookSourceDao 根据书源 URL 获取书源（对应原项目逻辑）
      // book.origin 存储的是书源的 URL，book.bookUrl 是书籍本身的 URL
      // 原项目: appDb.bookSourceDao.getBookSource(book.origin)
      final bookSource = await appDb.bookSourceDao.getBookSource(book.origin);

      return bookSource;
    } catch (e) {
      return null;
    }
  }

  /// 更新朗读通知（内部方法，对应原项目 BaseReadAloudService.upReadAloudNotification）
  ///
  /// [isPlaying] 是否正在播放
  @override
  void _updateReadAloudNotification({required bool isPlaying}) {
    if (_audioHandler == null || state.book == null) {
      return;
    }

    // 获取章节标题
    final chapterTitle =
        state.chapterList.isNotEmpty &&
            state.durChapterIndex < state.chapterList.length
        ? state.chapterList[state.durChapterIndex].title
        : AppI18n.t('unknown_chapter');

    _audioHandler!.updateReadAloudNotification(
      bookName: state.book!.name,
      chapterTitle: chapterTitle,
      isPlaying: isPlaying,
    );
  }

  /// 下一页（同章翻页或跨章进入下一章首页）
  ///
  /// 对应原项目 ReadBook.moveToNextPage + moveToNextChapterAwait。
  /// 同章由 [moveToNextPage] 处理(更新 durChapterPos 并保存); 章末跨章由
  /// [moveToNextChapter] 处理。避免只更新 durPageIndex 导致进度保存错误,
  /// 以及旧实现用 loadChapterContent 跨章未推进 durChapterIndex 的缺陷。
  Future<void> nextPage() async {
    if (moveToNextPage()) return;
    // 章末, 跨章进入下一章首页
    if (state.hasNextChapter) {
      await moveToNextChapter(true, upContentInPlace: false);
    }
  }

  /// 上一页（同章翻页或跨章进入上一章末页）
  ///
  /// 对应原项目 ReadBook.moveToPrevPage + moveToPrevChapter。
  /// 同章由 [moveToPrevPage] 处理(更新 durChapterPos 并保存); 章首跨章由
  /// [moveToPrevChapter] 处理(进入上一章末页)。
  Future<void> prevPage() async {
    if (moveToPrevPage()) return;
    // 章首, 跨章进入上一章末页
    if (state.hasPrevChapter) {
      await moveToPrevChapter(true, upContentInPlace: false);
    }
  }

  /// 跳转到指定章节
  Future<void> jumpToChapter(int chapterIndex) async {
    // 对齐原项目 ReadBook.openChapter: if (index < chapterSize) { ... }
    // 章节索引超出范围时静默返回，不设置 error 状态
    if (chapterIndex < 0 || chapterIndex >= state.chapterList.length) {
      return;
    }

    await loadChapterContent(chapterIndex);
  }

  /// 跳转到指定页面（对应原项目 ReadBook.skipToPage Line 421-428）
  ///
  /// [pageIndex] 页面索引
  /// [success] 成功回调（可选）
  void skipToPage(int pageIndex, {VoidCallback? success}) {
    final pageSize = state.curTextChapter?.pageSize ?? state.totalPages;
    if (pageIndex < 0 || pageIndex >= pageSize) {
      return;
    }

    final chapterPos =
        state.curTextChapter?.getReadLength(pageIndex) ?? pageIndex;
    state = state.copyWith(durPageIndex: pageIndex, durChapterPos: chapterPos);

    // 跳页同样触发相邻章预取（进度条/目录跳转后也可能直接落在章节边界）
    _preloadAdjacentChapterIfNeeded(pageIndex);

    // 执行回调（对应原项目 Line 423-425）
    success?.call();

    // 页面变化处理（对应原项目 Line 426）
    _onPageChanged();

    // 保存阅读进度（对应原项目 Line 427）
    // 原项目在后台线程执行，Flutter 中使用 fire-and-forget
    unawaited(saveProgress());
  }

  /// 设置页面索引（对应原项目 ReadBook.setPageIndex Line 430-435）
  ///
  /// [index] 页面索引
  void setPageIndex(int index) {
    final pageSize = state.curTextChapter?.pageSize ?? state.totalPages;
    if (index < 0 || index >= pageSize) {
      return;
    }

    final pos = state.curTextChapter?.getReadLength(index) ?? index;
    state = state.copyWith(durPageIndex: index, durChapterPos: pos);

    // 临近章节边界时预取相邻章（对应上游 loadOrUpContent 的相邻章预取，
    // 提前到「翻到末页附近」就发起，避免翻到章节交界时还没有内容）
    _preloadAdjacentChapterIfNeeded(index);

    // 保存阅读进度（对应原项目 Line 433: saveRead(true)）
    unawaited(saveProgress());

    // 通知页面变化（对应原项目 Line 434: curPageChanged(true)）
    _onPageChanged();
  }

  /// 正在预取的章节索引（避免同一章被并发重复加载）
  final Set<int> _preloadingChapters = <int>{};

  /// 临近章节末尾（或开头）时预取相邻章节
  ///
  /// 上游 `ReadBook.loadOrUpContent` 在打开/切章时就预取前后各一章；
  /// 本端此前只在打开书籍、切章时调用它，长章节读到末尾时若那一章已被
  /// 回收（recycleRecorders / 换源 / 缓存失效），翻页动画就会滑入
  /// 「加载数据中…」提示页。这里在**翻到末页前两页**时再补一次预取。
  void _preloadAdjacentChapterIfNeeded(int pageIndex) {
    final chapter = state.curTextChapter;
    if (chapter == null || !chapter.isCompleted || chapter.pageSize == 0) {
      return;
    }
    if (shouldPreloadNextChapter(pageIndex, chapter.pageSize)) {
      _preloadChapter(state.durChapterIndex + 1, forward: true);
    }
    if (shouldPreloadPrevChapter(pageIndex)) {
      _preloadChapter(state.durChapterIndex - 1, forward: false);
    }
  }

  /// 按索引预取某一章（已就绪或正在加载时直接跳过）
  void _preloadChapter(int index, {required bool forward}) {
    if (index < 0 || index >= state.chapterList.length) return;
    final existing = forward ? state.nextTextChapter : state.prevTextChapter;
    final ready =
        existing != null &&
        existing.isCompleted &&
        existing.pageSize > 0 &&
        existing.position == index;
    if (ready) return;
    if (!_preloadingChapters.add(index)) return;

    unawaited(
      loadContentAwait(
        index,
        upContent: false,
      ).whenComplete(() => _preloadingChapters.remove(index)),
    );
  }

  /// 更新朗读位置 - 对应原项目 ReadBook.durChapterPos = chapterStart
  /// 用于 TTS 进度事件更新朗读高亮位置
  void updateDurChapterPos(int chapterPos) {
    // durPageIndex 在原项目是**由 durChapterPos 派生的计算属性**
    // (ReadBook.kt: curTextChapter?.getPageIndexByCharIndex(durChapterPos))，
    // 会随位置自动推进。Flutter 里是存储字段，必须在这里同步重算；
    // 否则朗读推进到下一页后 durPageIndex 仍停留在打开时的页，
    // 高亮计算出的 aloudSpanStart 越界，表现为「部分段落始终不高亮」。
    final chapter = state.curTextChapter;
    final raw = chapter?.getPageIndexByCharIndex(chapterPos) ?? 0;
    state = state.copyWith(
      durChapterPos: chapterPos,
      durPageIndex: raw < 0 ? 0 : raw,
    );
  }

  /// 页面变化处理（对应原项目 ReadBook.curPageChanged Line 473-487）
  @override
  void _onPageChanged({bool byReadAloud = false}) {
    // 原项目功能：
    // 1. callBack?.pageChanged() - 通知 UI 更新
    // 2. upReadTime() - 更新阅读时间
    // 3. preDownload() - 预下载下一章

    // 1. 更新阅读时间（对应原项目 Line 485: upReadTime()）
    upReadTime();

    // 2. 预下载下一章（对应原项目 Line 486: preDownload()）
    _preDownload();

    // 3. 翻页后的朗读处理（对应原项目 curPageChanged Line 1147-1176）
    //
    // 原项目:
    //   val restartReadAloud = ReadAloudManualPagePolicy.shouldRestartFromVisiblePage(
    //       isReadAloudRunning, syncReadAloudFollow,
    //       AppConfig.readAloudFollowManualPage, ReadAloud.followReadAloudPosition)
    //   if (!restartReadAloud) ReadAloud.detachReadAloudFollow()
    //   if (restartReadAloud) readAloud(!pause)
    //
    // 即：开启「手动翻页跟随朗读」时，翻页后从新页重新起读（与显示页保持同步）；
    // 关闭时朗读保持原位继续，显示页与朗读位置脱离（后续由「回到朗读位置」
    // 之类的入口重新跟回）。
    //
    // 必须排除朗读自己触发的翻页：朗读推进时会调 moveToNextPage ->
    // 本方法，若不加区分就会变成「翻页 -> 重新朗读 -> 翻页」的死循环。
    if (!byReadAloud) {
      final aloudNotifier = ref.read(readAloudProvider.notifier);
      final aloud = ref.read(readAloudProvider);
      if (aloud.isSpeaking) {
        final restartReadAloud =
            aloud.followReadAloudPosition &&
            AppConfig.instance.readAloudFollowManualPage;
        if (restartReadAloud) {
          if (ReadBookConfig.instance.pageAnim == 3 &&
              !AppConfig.instance.paragraphReadMode) {
            // 滚动动画模式（上游 !AppConfig.paragraphReadMode && pageAnim() == 3）
            // 段落阅读模式下原生列表自己滚动，翻页动画不应再介入朗读。
            unawaited(aloudNotifier.pause());
          } else {
            unawaited(readAloud());
          }
        } else {
          // 关闭跟随时：仅脱离跟随，不重启朗读（对应 ReadAloud.detachReadAloudFollow）
          aloudNotifier.detachReadAloudFollow();
        }
      }
    }
  }

  /// 更新阅读时间（对应原项目 ReadBook.upReadTime Line 851-872）
  ///
  /// 与上游 saveWithCover 语义一致：
  /// - 书/作者变化时重置记录（对应上游 readRecord.bookName/author 不等判断），
  ///   避免全局单例 Notifier 换书后把时长累到上一本书上；
  /// - 时长以「库中当前值 + 本次间隔」落库（[saveReadRecordDelta]），
  ///   不用内存总值覆盖，历史累计不会丢。
  void upReadTime() {
    // 检查是否启用阅读记录（对应原项目 Line 287-289）
    if (!AppConfig.instance.enableReadRecord) {
      return;
    }

    final book = state.book;
    if (book == null) return;

    final now = DateTime.now();

    // 书/作者变化（或首次）时重置记录（对应上游 resetReadRecord 判断）
    final record = _currentReadRecord;
    if (record == null ||
        record.bookName != book.name ||
        record.author != book.author ||
        _readStartTime == null) {
      _readStartTime = now;
      // D1：记录作者维度与阅读快照（章节/封面），
      // 这样即使之后把书从书架删掉，阅读记录依然可读、可跳转。
      _currentReadRecord = ReadRecord(
        bookName: book.name,
        author: book.author,
        lastChapterTitle: book.durChapterTitle,
        lastChapterIndex: book.durChapterIndex,
        lastChapterPos: book.durChapterPos,
        coverUrl: _snapshotCover(book),
        lastRead: now.millisecondsSinceEpoch,
      );
      // 首次以真实作者阅读：回填旧空作者行的有效作者（对应上游 resolveUnknownAuthor）
      unawaited(_resolveLegacyAuthor(book.name, book.author));
      return;
    }

    // 计算本次间隔并更新快照（对应原项目 Line 862-866）
    final duration = now.difference(_readStartTime!).inMilliseconds;
    _readStartTime = now;
    _currentReadRecord = record.copyWith(
      lastRead: now.millisecondsSinceEpoch,
      lastChapterTitle: book.durChapterTitle,
      lastChapterIndex: book.durChapterIndex,
      lastChapterPos: book.durChapterPos,
      coverUrl: _snapshotCover(book),
    );

    // 异步保存到数据库（增量语义，对应原项目 saveWithCover）
    unawaited(_saveReadRecord(duration));
  }

  /// 回填旧版空作者行的有效作者（对应上游 saveWithCover 内的 resolveUnknownAuthor）
  Future<void> _resolveLegacyAuthor(String bookName, String author) async {
    try {
      await _readRecordDao.resolveUnknownAuthor(bookName, author);
    } catch (e) {
      AppLog().put('回填阅读记录作者出错', error: e);
    }
  }

  /// 取书籍封面作为阅读记录快照（取不到时保留旧值）
  static String? _snapshotCover(Book book) {
    final url = book.getDisplayCover();
    return (url != null && url.isNotEmpty) ? url : null;
  }

  /// 换源前保存阅读记录快照（对应上游 saveReadRecordSnapshot）
  ///
  /// elapsedMs=0 只刷新快照字段，不累计额外时长；随后请求封面快照。
  @override
  Future<void> _saveReadRecordOnSourceChange() async {
    final record = _currentReadRecord;
    if (record == null) return;
    try {
      await _readRecordDao.saveReadRecordDelta(record, 0);
      ReadRecordCoverCache.request(
        record,
        sourceOrigin: state.book?.getCoverSourceOrigin(),
      );
    } catch (e) {
      AppLog().put('换源前保存阅读记录快照失败', error: e);
    }
  }

  /// 保存阅读记录到数据库（增量语义，对应原项目 saveWithCover）
  Future<void> _saveReadRecord(int elapsedMs) async {
    final record = _currentReadRecord;
    if (record == null) return;

    try {
      await _readRecordDao.saveReadRecordDelta(record, elapsedMs);
      // 封面快照（对应上游 ReadRecordCoverCache.request）：异步进行，
      // 不阻塞阅读进度落库；sourceOrigin 用于同源 Referer。
      ReadRecordCoverCache.request(
        record,
        sourceOrigin: state.book?.getCoverSourceOrigin(),
      );
    } catch (e) {
      AppLog().put('保存书籍阅读进度信息出错', error: e);
    }
  }

  /// 预下载下一章（对应原项目 ReadBook.preDownload Line 928-964）
  void _preDownload() {
    final book = state.book;
    if (book == null) return;

    // 本地书籍不需要预下载（对应原项目 Line 929）
    if (book.type & BookType.local != 0) return;

    // 检查预下载配置（对应原项目 Line 931-934）
    final preDownloadNum = AppConfig.instance.preDownloadNum;
    if (preDownloadNum < 2) {
      // 如果预下载数量小于 2，则更新目录
      unawaited(upToc());
      return;
    }

    // 启动后台预下载任务（对应原项目 Line 935-956）
    // 使用 fire-and-forget 模式，不阻塞 UI
    unawaited(startPreDownloadTask());
  }

  /// 章节列表更新后的回调（对应原项目 ReadBook.kt Line 966-981: onChapterListUpdated）
  ///
  /// 当书籍目录更新后，通知阅读器更新状态
  ///
  /// @param newBook 更新后的书籍信息
  /// @param loadContent 是否重新加载内容（默认 true）
  @override
  void onChapterListUpdated(Book newBook, {bool loadContent = true}) {
    final currentBook = state.book;

    // 检查新书籍是否与当前书籍同名同作者（对应原项目 Line 967: isSameNameAuthor）
    if (currentBook == null || !_isSameNameAuthor(currentBook, newBook)) {
      return;
    }

    // 更新书籍信息（对应原项目 Line 968）
    state = state.copyWith(book: newBook);

    // 获取模拟章节数量（对应原项目 Line 970）
    final simulatedChapterSize = newBook.simulatedTotalChapterNum();

    // 如果章节索引超出范围，调整 durChapterIndex（对应原项目 Line 971-973）
    int newChapterIndex = state.durChapterIndex;
    if (simulatedChapterSize > 0 &&
        newChapterIndex > simulatedChapterSize - 1) {
      newChapterIndex = simulatedChapterSize - 1;
    }

    // 通知 UI 更新菜单视图（对应原项目 Line 974: callBack?.upMenuView()）
    postEvent(EventBus.updateReadActionBar);

    // 如果没有正在阅读，清除文本章节；否则加载内容（对应原项目 Line 975-979）
    // Flutter 中始终加载内容，因为使用 Riverpod 管理状态
    if (loadContent) {
      unawaited(loadChapterContent(newChapterIndex));
    }

    // 更新章节索引
    if (newChapterIndex != state.durChapterIndex) {
      state = state.copyWith(durChapterIndex: newChapterIndex);
    }
  }

  /// 检查两本书是否同名同作者（对应原项目 Book.isSameNameAuthor）
  bool _isSameNameAuthor(Book book1, Book book2) {
    return book1.name == book2.name && book1.author == book2.author;
  }

  /// 保存阅读进度（对应原项目 ReadBook.saveRead Line 901-923）
  ///
  /// 完善：
  /// 1. 添加 durChapterTitle 更新（通过 ContentProcessor 获取替换后的标题）
  /// 2. 添加 lastCheckCount 重置
  /// 3. 章节变化时更新 durChapterTitle
  @override
  Future<void> saveProgress({bool pageChanged = false}) async {
    if (state.book == null) return;

    try {
      final book = state.book!;

      // 重置 lastCheckCount（对应原项目 Line 905: book.lastCheckCount = 0）
      book.lastCheckCount = 0;

      book.durChapterTime = DateTime.now().millisecondsSinceEpoch;

      // 检查章节是否变化（对应原项目 Line 907）
      final chapterChanged = book.durChapterIndex != state.durChapterIndex;
      book.durChapterIndex = state.durChapterIndex;
      book.durChapterPos = state.durChapterPos;

      // 更新 durChapterTitle（对应原项目 Line 910-916）
      // 当章节变化或非翻页变化时，通过 ContentProcessor 获取替换后的标题
      if (!pageChanged || chapterChanged) {
        try {
          final chapters = await _chapterDao.getChapterList(book.bookUrl);
          if (state.durChapterIndex >= 0 &&
              state.durChapterIndex < chapters.length) {
            final chapter = chapters[state.durChapterIndex];
            final contentProcessor = await ContentProcessor.getAsync(book);
            book.durChapterTitle = chapter.getDisplayTitle(
              replaceRules: contentProcessor.getTitleReplaceRules(),
              useReplace: book.getUseReplaceRule(),
            );
          }
        } catch (_) {
          // 获取章节标题失败，忽略
        }
      }

      // 书源事件监听（对应上游 ReadBook.saveRead → SAVE_READ）。
      // 只在书源启用了回调时才补查章节，未启用的书源零额外开销。
      // 上游 result 传本次阅读时长 durTime，本端没有该计时器，用上次保存时间代替。
      if (SourceCallBack.isEnabled(state.bookSource)) {
        BookChapter? callbackChapter;
        try {
          final chapters = await _chapterDao.getChapterList(book.bookUrl);
          final index = state.durChapterIndex;
          if (index >= 0 && index < chapters.length) {
            callbackChapter = chapters[index];
          }
        } catch (_) {
          // 章节不存在时仍通知事件，chapter 为 null
        }
        SourceCallBack.callBackBook(
          event: SourceCallBack.saveRead,
          source: state.bookSource,
          book: book,
          chapter: callbackChapter,
          result: book.durChapterTime.toString(),
        );
      }

      await _bookDao.updateBook(book: book);
    } catch (e) {
      AppLog().put('保存书籍阅读进度信息出错', error: e);
    }
  }

  /// 等待指定章节内容加载完成（对应原项目 ReadBook.contentLoadFinishAwait）
  ///
  /// 等待章节加载任务完成后移除任务。
  /// 原项目使用 Kotlin 协程的 join() 等待 Job 完成：
  /// ```kotlin
  /// suspend fun contentLoadFinishAwait(index: Int) {
  ///     chapterLoadingJobs[index]?.let {
  ///         it.join()
  ///         chapterLoadingJobs.remove(index)
  ///     }
  /// }
  /// ```
  ///
  /// Flutter 中使用 Completer.future 等待任务完成。
  ///
  /// [index] 章节索引
  Future<void> contentLoadFinishAwait(int index) async {
    final completer = _chapterLoadingJobs[index];
    if (completer != null) {
      await completer.future;
      _chapterLoadingJobs.remove(index);
    }
  }

  /// 设置 Web 阅读进度（对应原项目 ReadBook.webBookProgress setter）
  ///
  /// 当通过 API 更新阅读进度时，如果当前正在阅读同一本书，
  /// 则更新 webBookProgress 字段，用于 UI 实时反映进度变化
  ///
  /// **参数**：
  /// - `progress`: 新的阅读进度
  void setWebBookProgress(BookProgress progress) {
    state = state.copyWith(webBookProgress: progress);
  }

  /// 清除全文搜索高亮（对应原项目 ReadBook.clearSearchResult Line 231-235）
  void clearSearchResult() {
    state.curTextChapter?.clearSearchResult();
    state.prevTextChapter?.clearSearchResult();
    state.nextTextChapter?.clearSearchResult();
    postEvent(EventBus.upContent);
  }

  /// 上传阅读进度（对应原项目 ReadBook.uploadProgress Line 237-247）
  ///
  /// [toast] 是否显示提示
  /// [successAction] 上传成功后的回调（对应原项目 successAction 参数）
  /// 用于换源后同步进度等场景
  Future<void> uploadProgress({
    bool toast = false,
    VoidCallback? successAction,
  }) async {
    final book = state.book;
    if (book == null) return;

    // 对应原项目: AppWebDav.uploadBookProgress(it, toast) { successAction?.invoke() }
    await AppWebDav.uploadBookProgress(
      book,
      toast: toast,
      onSuccess: successAction,
    );

    // 对应原项目: it.update()
    await _bookDao.updateBook(book: book);
  }

  /// 打开指定章节（对应原项目 ReadBook.openChapter Line 452-468）
  ///
  /// 从目录跳转、进度条跳转等场景使用
  /// 先更新 durChapterIndex，再加载内容
  ///
  /// [chapterPos] 章节内的目标位置（标注/书签跳转要用）。之前写死 0，
  /// 于是"点标注条目"只会跳到章节开头。
  ///
  /// 同章时**不再直接返回**：标注与书签大多就在当前章，早退会导致点了没反应。
  Future<void> openChapter(
    int index, {
    int chapterPos = 0,
    VoidCallback? success,
  }) async {
    if (state.book == null) return;
    if (index < 0 || index >= state.chapterList.length) return;

    state = state.copyWith(
      durChapterIndex: index,
      durChapterPos: chapterPos,
      durPageIndex: 0,
      clearTextChapters: true,
      isLoadingChapter: true,
      isInitFinish: false,
      clearMsg: true,
    );

    await saveProgress();

    await loadContentAwait(
      index,
      upContent: true,
      resetPageOffset: true,
      success: success,
    );

    if (index > 0) {
      unawaited(loadContentAwait(index - 1, upContent: false));
    }
    if (index < state.chapterList.length - 1) {
      unawaited(loadContentAwait(index + 1, upContent: false));
    }
  }

  /// 清除文本章节缓存（对应原项目 ReadBook.clearTextChapter Line 224）
  ///
  /// 清空当前章节内容缓存，释放内存
  @override
  void clearTextChapter() {
    state = state.copyWith(totalPages: 0, clearTextChapters: true);
  }

  /// 更新阅读页消息（对应原项目 ReadBook.upMsg）
  @override
  void upMsg(String? message) {
    state = state.copyWith(msg: message, clearMsg: message == null);
  }

  /// 根据 bookUrl 加载书籍详情（对应原项目 ReadBook.getBookByUrl）
  ///
  /// [bookUrl] 书籍 URL
  /// 返回 Book 对象，如果不存在则返回 null
  ///
  /// 注意：static 方法不能放进 mixin——mixin 的 static 成员属于 mixin 自身，
  /// 外部 `ReadBookNotifier.loadBookByUrl(...)` 会找不到。故留在母类。
  static Future<Book?> loadBookByUrl(String bookUrl) async {
    try {
      return await appDb.bookDao.getBook(bookUrl);
    } catch (e) {
      return null;
    }
  }
}

/// 简单互斥锁实现（对应原项目 kotlinx.coroutines.sync.Mutex）
///
/// 用于保护章节加载的并发安全，防止多个异步操作同时修改同一章节的 TextChapter
class _SimpleMutex {
  bool _locked = false;
  final List<Completer<void>> _waitQueue = [];

  /// 获取锁（对应原项目 Mutex.lock）
  Future<void> lock() async {
    if (!_locked) {
      _locked = true;
      return;
    }
    // 锁已被占用，加入等待队列
    final completer = Completer<void>();
    _waitQueue.add(completer);
    await completer.future;
  }

  /// 释放锁（对应原项目 Mutex.unlock）
  void unlock() {
    if (_waitQueue.isNotEmpty) {
      // 唤醒下一个等待者
      final next = _waitQueue.removeAt(0);
      next.complete();
    } else {
      _locked = false;
    }
  }

  /// 使用锁保护执行操作（对应原项目 Mutex.withLock）
  ///
  /// [action] 要执行的操作
  Future<T> withLock<T>(Future<T> Function() action) async {
    await lock();
    try {
      return await action();
    } finally {
      unlock();
    }
  }
}

/// 换源搜索结果（自动换源辅助类）
///
/// 用于封装换源搜索成功后的书籍和章节列表
class BookChapterResult {
  final Book book;
  final List<BookChapter> toc;

  BookChapterResult({required this.book, required this.toc});
}
