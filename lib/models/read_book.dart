/// 阅读器核心Model - 对应原 Android 项目的 ReadBook.kt
///
/// 负责管理阅读状态、章节加载、进度保存等核心阅读功能
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:path_provider/path_provider.dart';

import '../constants/constants.dart';
import '../data/app_database.dart';
import '../data/dao/book_chapter_dao.dart';
import '../data/dao/book_dao.dart';
import '../data/dao/read_record_dao.dart';
import '../data/entities/book.dart';
import '../data/entities/book_chapter.dart';
import '../utils/app_i18n.dart';
import '../helpers/book/book_help.dart';
import '../data/entities/book_progress.dart'; // BookProgress
import '../data/entities/book_source.dart';
import '../data/entities/read_record.dart'; // ReadRecord - 阅读记录
import '../helpers/app_webdav.dart'; // AppWebDav - 进度同步
import '../helpers/book/content_processor.dart';
// BookHelp - 书籍帮助类
import '../helpers/config/app_config.dart'; // AppConfig - 应用配置
import '../models/cache_book.dart'; // CacheBook - 缓存管理
import '../models/web_book/web_book.dart'; // WebBook - 网络书籍内容获取
import '../services/audio_service_handler.dart'; // 音频服务处理器
import '../ui/book/read/page/entities/text_chapter.dart';
import '../ui/book/read/page/provider/chapter_provider.dart';
import 'local_book/epub_file.dart';
import 'local_book/local_book.dart'; // LocalBookUtils
import 'local_book/mobi_file.dart';
import 'local_book/pdf_file.dart';
// Riverpod Ref
import 'local_book/text_file.dart';
import 'local_book/umd_file.dart';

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
  final TextChapter? curTextChapter;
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
    TextChapter? prevTextChapter,
    TextChapter? nextTextChapter,
    String? msg,
    bool? isInitFinish,
    BookProgress? webBookProgress,
    BookSource? bookSource,
    bool clearTextChapters = false,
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
      curTextChapter: clearTextChapters
          ? null
          : (curTextChapter ?? this.curTextChapter),
      prevTextChapter: clearTextChapters
          ? null
          : (prevTextChapter ?? this.prevTextChapter),
      nextTextChapter: clearTextChapters
          ? null
          : (nextTextChapter ?? this.nextTextChapter),
      msg: clearMsg ? null : (msg ?? this.msg),
      isInitFinish: isInitFinish ?? this.isInitFinish,
      webBookProgress: webBookProgress ?? this.webBookProgress,
      bookSource: bookSource ?? this.bookSource,
      localFileError: localFileError,
    );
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
class ReadBookNotifier extends _$ReadBookNotifier with _ReadBookPreDownloadMixin, _ReadBookChangeSourceMixin, _ReadBookChapterLoadMixin, _ReadBookInitMixin, _ReadBookBookDataMixin, _ReadBookChapterNavMixin, _ReadBookShelfMixin {
  @override
  BookDao get _bookDao => appDb.bookDao;
  @override
  BookChapterDao get _chapterDao => appDb.bookChapterDao;
  ReadRecordDao get _readRecordDao => appDb.readRecordDao; // 阅读记录DAO
  // 实现 _ReadBookPreDownloadMixin 声明的抽象成员（预下载组用到）
  @override
  final CacheBookNotifier _cacheBookNotifier = CacheBookNotifier();

  @override
  ReadBookState build() => const ReadBookState();

  // 全局音频服务处理器引用
  static LegavaAudioHandler? _audioHandler;

  // 全局 ReadBookNotifier 引用（用于在其他模块中调用）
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

  /// 打开书籍
  Future<void> openBook(Book book, {int chapterIndex = 0}) async {
    state = state.copyWith(
      book: book,
      durChapterIndex: chapterIndex,
      durPageIndex: 0,
      status: ReadStatus.loading,
      error: null,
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
      state = state.copyWith(status: ReadStatus.error, error: AppI18n.tFormat('open_book_failed_arg', [e]));
    }
  }

  /// 加载章节列表（对应原项目 ReadBookViewModel.loadChapterList Line 181-187）
  ///
  /// 对齐原项目: 调用 loadChapterListAwait，成功时清除 msg。
  /// 失败时 loadChapterListAwait 内部已调用 upMsg 显示错误消息，无需额外处理。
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
      // 1. 检查缓存文件是否存在（已实现）
      final cacheFile = await _getCacheFile(book, chapter);
      if (cacheFile != null && await cacheFile.exists()) {
        final content = await cacheFile.readAsString();
        if (content.isNotEmpty) {
          return content;
        }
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
        return AppI18n.tFormat('load_content_failed_arg', [e]);
      }
    } catch (e) {
      AppLog().put('加载正文出错', error: e);
      return AppI18n.tFormat('load_content_failed_arg', [e]);
    }
  }

  /// 获取缓存文件路径（内部方法）
  ///
  /// 对应原项目 BookHelp.kt Line 184-188:
  ///   downloadDir.getFile(
  ///     cacheFolderName,
  ///     book.getFolderName(),
  ///     bookChapter.getFileName(),
  ///   )
  ///
  /// 路径结构: {externalFilesDir}/book_cache/{bookFolder}/{chapterFileName}
  Future<File?> _getCacheFile(Book book, BookChapter chapter) async {
    try {
      // 1. 获取外部文件目录（对应原项目 appCtx.externalFiles）
      final externalDir = await getExternalStorageDirectory();
      if (externalDir == null) {
        return null;
      }

      // 2. 构建缓存文件夹路径（对应原项目 cacheFolderName = "book_cache"）
      final cacheDir = Directory('${externalDir.path}/book_cache');

      // 3. 创建书籍文件夹（对应原项目 book.getFolderName()）
      final bookFolderName = book.getFolderName();
      final bookDir = Directory('${cacheDir.path}/$bookFolderName');
      if (!await bookDir.exists()) {
        await bookDir.create(recursive: true);
      }

      // 4. 构建章节文件路径（对应原项目 bookChapter.getFileName()）
      final chapterFileName = chapter.getFileName(suffix: 'nb');
      final cacheFile = File('${bookDir.path}/$chapterFileName');

      return cacheFile;
    } catch (e) {
      return null;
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
      await moveToPrevChapter(true, toLast: true, upContentInPlace: false);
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

    // 保存阅读进度（对应原项目 Line 433: saveRead(true)）
    unawaited(saveProgress());

    // 通知页面变化（对应原项目 Line 434: curPageChanged(true)）
    _onPageChanged();
  }

  /// 更新朗读位置 - 对应原项目 ReadBook.durChapterPos = chapterStart
  /// 用于 TTS 进度事件更新朗读高亮位置
  void updateDurChapterPos(int chapterPos) {
    state = state.copyWith(durChapterPos: chapterPos);
  }

  /// 页面变化处理（对应原项目 ReadBook.curPageChanged Line 473-487）
  @override
  void _onPageChanged() {
    // 原项目功能：
    // 1. callBack?.pageChanged() - 通知 UI 更新
    // 2. upReadTime() - 更新阅读时间
    // 3. preDownload() - 预下载下一章

    // 1. 更新阅读时间（对应原项目 Line 485: upReadTime()）
    _upReadTime();

    // 2. 预下载下一章（对应原项目 Line 486: preDownload()）
    _preDownload();
  }

  /// 更新阅读时间（对应原项目 ReadBook.upReadTime Line 285-295）
  void _upReadTime() {
    // 检查是否启用阅读记录（对应原项目 Line 287-289）
    if (!AppConfig.instance.enableReadRecord) {
      return;
    }

    final book = state.book;
    if (book == null) return;

    // 初始化阅读记录（对应原项目 Line 290-292）
    if (_readStartTime == null) {
      _readStartTime = DateTime.now();
      _currentReadRecord = ReadRecord(
        bookName: book.name,
        readTime: 0,
        lastRead: DateTime.now().millisecondsSinceEpoch,
      );
    }

    // 计算阅读时长并更新（对应原项目 Line 290-293）
    final now = DateTime.now();
    final duration = now.difference(_readStartTime!).inMilliseconds;
    _currentReadRecord = _currentReadRecord!.copyWith(
      readTime: _currentReadRecord!.readTime + duration,
      lastRead: now.millisecondsSinceEpoch,
    );
    _readStartTime = now;

    // 异步保存到数据库（对应原项目 Line 293: appDb.readRecordDao.insert）
    unawaited(_saveReadRecord());
  }

  /// 保存阅读记录到数据库
  Future<void> _saveReadRecord() async {
    final record = _currentReadRecord;
    if (record == null) return;

    try {
      await _readRecordDao.insertReadRecord(record: record);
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

      await _bookDao.updateBook(book: book);
    } catch (e) {
      AppLog().put('保存书籍阅读进度信息出错', error: e);
    }
  }

  /// 关闭书籍
  @override
  void closeBook() {
    state = const ReadBookState();
  }

  /// 释放资源并取消所有任务（对应原项目 ReadBook.releaseAndCancel Line 1011-1021）
  ///
  /// 对齐原项目: 只取消后台任务并清空 msg, **不清空 book/curTextChapter 等 state**。
  /// 退出阅读页面后保留 state, 重开同一本书时 initBookForRead 的 isSameBook 判定为 true,
  /// 走 upData 路径保留已加载的 TextChapter, 避免重复加载。
  /// state 的完全清空由 [closeBook] 负责。
  @override
  void releaseAndCancel() {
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
        await loadContentAwait(
          progress.durChapterIndex,
          upContent: true,
          resetPageOffset: true,
        );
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
    await loadContentAwait(
      state.durChapterIndex,
      upContent: true,
      resetPageOffset: false,
    );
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
  Future<void> openChapter(int index, {VoidCallback? success}) async {
    if (state.book == null) return;
    if (index < 0 || index >= state.chapterList.length) return;

    if (index == state.durChapterIndex) {
      success?.call();
      return;
    }

    state = state.copyWith(
      durChapterIndex: index,
      durChapterPos: 0,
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
  void clearTextChapter() {
    state = state.copyWith(
      chapterContent: null,
      totalPages: 0,
      clearTextChapters: true,
    );
  }

  /// 更新阅读页消息（对应原项目 ReadBook.upMsg）
  @override
  void upMsg(String? message) {
    state = state.copyWith(msg: message, clearMsg: message == null);
  }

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
    await loadContentAwait(
      state.durChapterIndex,
      upContent: true,
      resetPageOffset: false,
    );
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
    await loadContentAwait(
      state.durChapterIndex,
      upContent: true,
      resetPageOffset: false,
    );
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
    await loadContentAwait(
      state.durChapterIndex,
      upContent: true,
      resetPageOffset: false,
    );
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
    await loadContentAwait(
      state.durChapterIndex,
      upContent: true,
      resetPageOffset: false,
    );
  }

  /// 移除重复标题（对应原项目 ReadBookViewModel.reverseRemoveSameTitle）
  Future<void> reverseRemoveSameTitle() async {
    final textChapter = state.curTextChapter;
    if (textChapter != null && !textChapter.sameTitleRemoved) {
      // 未找到可移除的重复标题
    }
    clearTextChapter();
    await loadContentAwait(
      state.durChapterIndex,
      upContent: true,
      resetPageOffset: false,
    );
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
