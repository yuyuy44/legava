/// 阅读器核心Model - 对应原 Android 项目的 ReadBook.kt
///
/// 负责管理阅读状态、章节加载、进度保存等核心阅读功能
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:path_provider/path_provider.dart';

import '../constants/constants.dart';
import '../constants/event_bus.dart' as event_bus;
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
import '../utils/event_bus_extensions.dart';
import 'local_book/epub_file.dart';
import 'local_book/local_book.dart'; // LocalBookUtils
import 'local_book/mobi_file.dart';
import 'local_book/pdf_file.dart';
// Riverpod Ref
import 'local_book/text_file.dart';
import 'local_book/umd_file.dart';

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
class ReadBookNotifier extends StateNotifier<ReadBookState> {
  late final BookDao _bookDao;
  late final BookChapterDao _chapterDao;
  late final ReadRecordDao _readRecordDao; // 阅读记录DAO
  final CacheBookNotifier _cacheBookNotifier = CacheBookNotifier();

  ReadBookNotifier() : super(const ReadBookState()) {
    _bookDao = appDb.bookDao;
    _chapterDao = appDb.bookChapterDao;
    _readRecordDao = appDb.readRecordDao;
  }

  // 全局音频服务处理器引用
  static LegavaAudioHandler? _audioHandler;

  // 全局 ReadBookNotifier 引用（用于在其他模块中调用）
  static ReadBookNotifier? _instance;

  // 阅读时间统计（对应原项目 ReadBook.readStartTime, readRecord）
  DateTime? _readStartTime; // 阅读开始时间
  ReadRecord? _currentReadRecord; // 当前阅读记录

  /// 跳转前进度（对应原项目 ReadBook.lastBookProgress）
  BookProgress? _lastBookProgress;

  /// 是否在书架内打开（对应原项目 ReadBook.inBookshelf）
  bool _inBookshelf = true;

  /// 换源操作取消令牌（对应原项目 changeSourceCoroutine）
  /// 用于取消上一次换源操作
  Completer<void>? _changeSourceCompleter;

  bool get inBookshelf => _inBookshelf;

  // ==================== 线程安全机制（对应原项目章节加载锁）====================

  /// 章节加载任务映射（对应原项目 chapterLoadingJobs）
  /// 用于管理和取消正在进行的章节加载任务
  final Map<int, Completer<void>> _chapterLoadingJobs = {};

  /// 上一章节加载锁（对应原项目 prevChapterLoadingLock）
  final _prevChapterLoadingLock = _SimpleMutex();

  /// 当前章节加载锁（对应原项目 curChapterLoadingLock）
  final _curChapterLoadingLock = _SimpleMutex();

  /// 下一章节加载锁（对应原项目 nextChapterLoadingLock）
  final _nextChapterLoadingLock = _SimpleMutex();

  /// 章节加载锁映射，根据 offset 获取对应的锁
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
      if (!mounted) return;

      // 加载章节内容
      await loadChapterContent(chapterIndex);
      if (!mounted) return;

      // 更新阅读时间
      book.durChapterTime = DateTime.now().millisecondsSinceEpoch;
      await _bookDao.updateBook(book: book);
      if (!mounted) return;

      state = state.copyWith(status: ReadStatus.reading);
    } catch (e) {
      if (!mounted) rethrow;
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
    saveProgress();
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
    saveProgress();

    // 通知页面变化（对应原项目 Line 434: curPageChanged(true)）
    _onPageChanged();
  }

  /// 更新朗读位置 - 对应原项目 ReadBook.durChapterPos = chapterStart
  /// 用于 TTS 进度事件更新朗读高亮位置
  void updateDurChapterPos(int chapterPos) {
    state = state.copyWith(durChapterPos: chapterPos);
  }

  /// 页面变化处理（对应原项目 ReadBook.curPageChanged Line 473-487）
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
    _saveReadRecord();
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
      upToc();
      return;
    }

    // 启动后台预下载任务（对应原项目 Line 935-956）
    // 使用 fire-and-forget 模式，不阻塞 UI
    startPreDownloadTask();
  }

  /// 章节列表更新后的回调（对应原项目 ReadBook.kt Line 966-981: onChapterListUpdated）
  ///
  /// 当书籍目录更新后，通知阅读器更新状态
  ///
  /// @param newBook 更新后的书籍信息
  /// @param loadContent 是否重新加载内容（默认 true）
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
    eventBus.emit(event_bus.EventBus.updateReadActionBar);

    // 如果没有正在阅读，清除文本章节；否则加载内容（对应原项目 Line 975-979）
    // Flutter 中始终加载内容，因为使用 Riverpod 管理状态
    if (loadContent) {
      loadChapterContent(newChapterIndex);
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
  void closeBook() {
    state = const ReadBookState();
  }

  /// 释放资源并取消所有任务（对应原项目 ReadBook.releaseAndCancel Line 1011-1021）
  ///
  /// 对齐原项目: 只取消后台任务并清空 msg, **不清空 book/curTextChapter 等 state**。
  /// 退出阅读页面后保留 state, 重开同一本书时 initBookForRead 的 isSameBook 判定为 true,
  /// 走 upData 路径保留已加载的 TextChapter, 避免重复加载。
  /// state 的完全清空由 [closeBook] 负责。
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
    cancelPreDownloadTask();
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

  /// 切换到上一章（对应原项目 ReadBook.moveToPrevChapter Line 393-419）
  Future<bool> moveToPrevChapter(
    bool showToast, {
    bool toLast = true,
    bool upContentInPlace = true,
  }) async {
    if (state.book == null || state.durChapterIndex <= 0) {
      return false;
    }

    final prevChapter = state.prevTextChapter;
    // 对齐原项目 ReadBook.moveToPrevChapter Line 398:
    //   durChapterPos = if (toLast) prevTextChapter?.lastReadLength ?: Int.MAX_VALUE else 0
    // prevTextChapter 未预加载时用 Int.MAX_VALUE, 配合 _contentLoadFinish 从 durChapterPos
    // 重新计算 durPageIndex, 使跨章落到上一章末页(而非首页)。
    final newPos = toLast ? (prevChapter?.lastReadLength ?? 0x7FFFFFFF) : 0;
    final lastPageIndex = toLast
        ? (prevChapter != null ? prevChapter.pageSize - 1 : 0)
        : 0;

    state = state.copyWith(
      durChapterPos: newPos,
      durChapterIndex: state.durChapterIndex - 1,
      durPageIndex: lastPageIndex,
      nextTextChapter: state.curTextChapter,
      curTextChapter: state.prevTextChapter,
      prevTextChapter: null,
      totalPages: prevChapter?.pageSize ?? 1,
    );

    if (state.curTextChapter == null) {
      await loadContentAwait(
        state.durChapterIndex,
        upContent: true,
        resetPageOffset: false,
      );
    }

    final preload = state.durChapterIndex - 1;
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
  }) async {
    if (state.book == null ||
        state.durChapterIndex >= state.chapterList.length - 1) {
      AppLog().putDebug('跳转下一章失败,没有下一章');
      return false;
    }

    state = state.copyWith(
      durChapterPos: 0,
      durChapterIndex: state.durChapterIndex + 1,
      durPageIndex: 0,
      prevTextChapter: state.curTextChapter,
      curTextChapter: state.nextTextChapter,
      nextTextChapter: null,
      totalPages: state.nextTextChapter?.pageSize ?? 1,
    );

    if (state.curTextChapter == null) {
      AppLog().putDebug('moveToNextChapter-章节未加载,开始加载');
      await loadContentAwait(
        state.durChapterIndex,
        upContent: true,
        resetPageOffset: false,
      );
    }

    final preload = state.durChapterIndex + 1;
    if (preload < state.chapterList.length) {
      unawaited(loadContentAwait(preload, upContent: false));
    }

    await saveProgress();
    return true;
  }

  /// 翻到下一页（对应原项目 ReadBook.moveToNextPage Line 303-317）
  ///
  /// 同章翻页返回 true; 章末返回 false, 由调用者执行跨章(moveToNextChapter)。
  ///
  /// 对齐原项目: 通过 curTextChapter.getNextPageLength(durChapterPos) 计算下一页
  /// 字符位置并更新 durChapterPos, 同时同步 durPageIndex 并 saveRead(true)。
  /// 若只更新 durPageIndex 不更新 durChapterPos, 重新打开书籍会回到章节首页。
  bool moveToNextPage() {
    final textChapter = state.curTextChapter;
    if (textChapter == null) return false;
    final nextPagePos = textChapter.getNextPageLength(state.durChapterPos);
    if (nextPagePos < 0) {
      // 已是本章最后一页, 返回 false 由调用者跨章
      return false;
    }
    state = state.copyWith(
      durChapterPos: nextPagePos,
      durPageIndex: state.durPageIndex + 1,
    );
    saveProgress(pageChanged: true);
    _onPageChanged();
    return true;
  }

  /// 翻到上一页（对应原项目 ReadBook.moveToPrevPage Line 319-331）
  ///
  /// 同章翻页返回 true; 章首返回 false, 由调用者执行跨章(moveToPrevChapter)。
  ///
  /// 对齐原项目: 通过 curTextChapter.getPrevPageLength(durChapterPos) 计算上一页
  /// 字符位置并更新 durChapterPos, 同时同步 durPageIndex 并 saveRead(true)。
  bool moveToPrevPage() {
    final textChapter = state.curTextChapter;
    if (textChapter == null) return false;
    final prevPagePos = textChapter.getPrevPageLength(state.durChapterPos);
    if (prevPagePos < 0) {
      // 已是本章第一页, 返回 false 由调用者跨章
      return false;
    }
    state = state.copyWith(
      durChapterPos: prevPagePos,
      durPageIndex: state.durPageIndex - 1,
    );
    saveProgress(pageChanged: true);
    _onPageChanged();
    return true;
  }

  /// 开始朗读（对应原项目 ReadBook.readAloud Line 492-498）
  ///
  /// 如果当前章节已加载完成，则启动朗读服务
  Future<void> readAloud() async {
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

    try {
      final eventData = {
        'play': true,
        'chapterIndex': state.durChapterIndex,
        'paragraphIndex': 0,
        'textContent': textContent,
      };

      eventBus.emit(event_bus.EventBus.readAloudPlay, eventData);

      // 更新朗读通知（播放状态）
      _updateReadAloudNotification(isPlaying: true);
    } catch (e) {
      state = state.copyWith(
        error: AppI18n.tFormat('start_aloud_failed_arg', [e]),
      );
    }
  }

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
      chapterContent: null,
      chapterList: chapters,
      status: ReadStatus.loading,
      error: null,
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
      state = state.copyWith(bookSource: null);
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
        state = state.copyWith(bookSource: null);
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
    if (state.curTextChapter == null) {
      await loadContentAwait(state.durChapterIndex, upContent: true);
    } else {
      // 已加载，刷新视图（对应原项目 callBack?.upContent()）
      eventBus.emit(event_bus.EventBus.upContent);
    }

    // 下一章节
    if (state.nextTextChapter == null) {
      final nextIndex = state.durChapterIndex + 1;
      if (nextIndex < state.chapterList.length) {
        unawaited(loadContentAwait(nextIndex, upContent: false));
      }
    }

    // 上一章节
    if (state.prevTextChapter == null) {
      final prevIndex = state.durChapterIndex - 1;
      if (prevIndex >= 0) {
        unawaited(loadContentAwait(prevIndex, upContent: false));
      }
    }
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
      eventBus.emit(event_bus.EventBus.showLoading);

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
        eventBus.emit(event_bus.EventBus.upContent);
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
    eventBus.emit(event_bus.EventBus.upContent);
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
  void upMsg(String? message) {
    state = state.copyWith(msg: message, clearMsg: message == null);
  }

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
      upMsg(AppI18n.tFormat('open_local_book_error_arg', [e]));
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
      upMsg(AppI18n.tFormat('book_info_error_arg', [e]));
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
      upMsg(AppI18n.tFormat('auto_change_source_failed_arg', [e]));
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
      final book = await WebBook.preciseSearchAwait(source, name, author);
      if (book == null) return;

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

      // 4. 删除旧书籍记录（对应原项目 ReadBook.book?.delete()）
      await appDb.bookDao.deleteBook(book: oldBook);
      if (myCompleter.isCompleted) return;

      // 5. 插入新书籍和章节（对应原项目 appDb.bookDao.insert(book) + appDb.bookChapterDao.insert）
      await appDb.bookDao.insertBook(book: book);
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
        eventBus.emit(event_bus.EventBus.sourceChanged, book.bookUrl);
      }
      // 只有自己仍是当前的 _changeSourceCompleter 时才置 null,
      // 避免清除新的 _autoChangeSource 设置的 _changeSourceCompleter
      if (_changeSourceCompleter == myCompleter) {
        _changeSourceCompleter = null;
      }
    }
  }

  Future<TextChapter> _buildTextChapter(
    Book book,
    BookChapter chapter,
    String rawContent,
  ) async {
    final processor = await ContentProcessor.getAsync(book);
    final bookContent = await processor.getContent(book, chapter, rawContent, includeTitle: false);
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

  void _assignTextChapter(int chapterIndex, TextChapter textChapter) {
    final offset = chapterIndex - state.durChapterIndex;
    if (offset == -1) {
      state = state.copyWith(prevTextChapter: textChapter);
    } else if (offset == 0) {
      state = state.copyWith(
        curTextChapter: textChapter,
        totalPages: textChapter.pageSize,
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
      if (!mounted) return;
      await _contentLoadFinish(
        book,
        chapter,
        content,
        upContent,
        resetPageOffset,
        chapterIndex: index,
      );

      // 执行成功回调
      success?.call();
    } catch (e) {
      if (!mounted) rethrow;
      // 对齐原项目 loadContentAwait catch:
      //   AppLog.put("加载正文出错\n${e.localizedMessage}")
      // 原项目不设置 error 状态，仅记录 AppLog。原始异常不显示给用户。
      AppLog().put('加载正文出错\n$e', error: e);
    } finally {
      // 移除加载标记（对应原项目 removeLoading Line 152-154）
      _loadingChapters.remove(index);
    }
  }

  /// 正在加载的章节索引集合（对应原项目 loadingChapters）
  final Set<int> _loadingChapters = {};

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
        if (!mounted) return;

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
      if (!mounted) return;
    }
  }

  /// 获取本地书籍内容（内部方法）
  Future<String> _getLocalBookContent(Book book, BookChapter chapter) async {
    // 根据文件扩展名选择解析器
    final extension = book.bookUrl.split('.').last.toLowerCase();
    switch (extension) {
      case 'txt':
        return await TextFile.parseContent(book, chapter) ?? AppI18n.t('content_empty_brackets');
      case 'epub':
        return await EpubFile.parseContent(book, chapter) ?? AppI18n.t('content_empty_brackets');
      case 'pdf':
        return await PdfFile.parseContent(book, chapter) ?? AppI18n.t('content_empty_brackets');
      case 'mobi':
      case 'azw':
      case 'azw3':
        final mobiFile = MobiFile(book);
        return await mobiFile.getContent(book, chapter) ?? AppI18n.t('content_empty_brackets');
      case 'umd':
        final umdFile = UmdFile(book);
        return await umdFile.getContent(book, chapter) ?? AppI18n.t('content_empty_brackets');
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
  }) async {
    // 移除加载标记（对应原项目 Line 789: removeLoading）
    final effectiveIndex = chapterIndex ?? chapter.index;
    _loadingChapters.remove(effectiveIndex);

    // 检查是否已取消或章节不在当前范围（对应原项目 Line 701-703）
    if (canceled ||
        effectiveIndex < state.durChapterIndex - 1 ||
        effectiveIndex > state.durChapterIndex + 1) {
      return;
    }

    final offset = effectiveIndex - state.durChapterIndex;
    final lock = _getChapterLoadingLock(offset);

    try {
      final textChapter =
          await _buildTextChapter(book, chapter, content);
      if (!mounted) return;

      // 使用锁保护 TextChapter 赋值（对应原项目 withLock）
      await lock.withLock(() async {
        if (!mounted) return;

        // 赋值 TextChapter（对应原项目 _assignTextChapter）
        _assignTextChapter(effectiveIndex, textChapter);

        if (offset == 0) {
          // 当前章节加载完成
          // 对齐原项目: durPageIndex 是由 durChapterPos 派生的计算属性
          // (ReadBook.kt Line 505: curTextChapter?.getPageIndexByCharIndex(durChapterPos))
          // Flutter 中 durPageIndex 为存储字段, 章节加载完成时必须从 durChapterPos 重新计算,
          // 否则重新打开书籍会停留在章节首页(resetData 设 durPageIndex=0 但 durChapterPos 为保存值)。
          // 不再依赖 resetPageOffset 门控, 因为原项目 durPageIndex 始终由 durChapterPos 派生,
          // 任何当前章节(重新)加载完成后都应同步 durPageIndex。
          int pageIndex =
              textChapter.getPageIndexByCharIndex(state.durChapterPos);
          if (pageIndex < 0) pageIndex = 0;
          state = state.copyWith(
            durPageIndex: pageIndex,
            isLoadingChapter: false,
            isInitFinish: true,
            clearMsg: true,
          );
          await saveProgress();
          if (!mounted) return;
          _updateReadAloudNotification(isPlaying: false);

          // 当前章节加载完成后自动加载前后章节（对应原项目 loadContent 逻辑）
          final prevIndex = state.durChapterIndex - 1;
          final nextIndex = state.durChapterIndex + 1;
          if (prevIndex >= 0 && state.prevTextChapter == null) {
            unawaited(loadContentAwait(prevIndex, upContent: false));
          }
          if (nextIndex < state.chapterList.length &&
              state.nextTextChapter == null) {
            unawaited(loadContentAwait(nextIndex, upContent: false));
          }
        } else {
          state = state.copyWith(isLoadingChapter: false);
        }
      });
    } catch (e) {
      if (!mounted) rethrow;
      // 对齐原项目 contentLoadFinish Line 769-774:
      //   onError { if (it is CancellationException) return; AppLog.put(...); toastOnUi(...) }
      // 原项目加载失败时不设置 msg, 仅记录日志和 toast。
      // Flutter 之前在 catch 中设置 msg = "加载章节内容失败: ...",
      // 会导致 changeTo 换源后 msg 残留 (changeTo 中 loadContentAwait 失败时
      // msg 被设为错误信息, 但 changeTo 末尾没有 upMsg(null) 清除,
      // _autoChangeSource 的 finally 块在 changeTo 启动后已执行过, 无法清除)。
      if (effectiveIndex == state.durChapterIndex) {
        state = state.copyWith(
          isLoadingChapter: false,
          isInitFinish: true,
          clearMsg: true,
        );
      }
      rethrow;
    }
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
      event_bus.postEvent(event_bus.EventBus.upBookShelf, book.bookUrl);
    } catch (e) {
      AppLog().put('删除书籍失败', error: e);
      rethrow;
    }
  }

  /// 根据 bookUrl 加载书籍详情（对应原项目 ReadBook.getBookByUrl）
  ///
  /// [bookUrl] 书籍 URL
  /// 返回 Book 对象，如果不存在则返回 null
  static Future<Book?> loadBookByUrl(String bookUrl) async {
    try {
      return await appDb.bookDao.getBook(bookUrl);
    } catch (e) {
      return null;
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

/// ReadBook Provider
final readBookProvider = StateNotifierProvider<ReadBookNotifier, ReadBookState>(
  (ref) {
    return ReadBookNotifier();
  },
);
