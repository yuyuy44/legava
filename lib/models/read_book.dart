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

  ReadBookNotifier() : super(ReadBookState()) {
    _bookDao = appDb.bookDao;
    _chapterDao = appDb.bookChapterDao;
    _readRecordDao = appDb.readRecordDao;
  }

  // 全局音频服务处理器引用
  static LegadoAudioHandler? _audioHandler;

  // 全局 ReadBookNotifier 引用（用于在其他模块中调用）
  static ReadBookNotifier? _instance;

  // 阅读时间统计（对应原项目 ReadBook.readStartTime, readRecord）
  DateTime? _readStartTime; // 阅读开始时间
  ReadRecord? _currentReadRecord; // 当前阅读记录

  /// 跳转前进度（对应原项目 ReadBook.lastBookProgress）
  BookProgress? _lastBookProgress;

  /// 是否在书架内打开（对应原项目 ReadBook.inBookshelf）
  bool _inBookshelf = true;

  bool get inBookshelf => _inBookshelf;

  // ==================== 线程安全机制（对应原项目章节加载锁）====================

  /// 章节加载任务映射（对应原项目 chapterLoadingJobs）
  /// 用于管理和取消正在进行的章节加载任务
  final Map<int, Completer<void>> _chapterLoadingJobs = {};

  /// 设置音频服务处理器（在 main.dart 初始化后调用）
  static void setAudioHandler(LegadoAudioHandler handler) {
    _audioHandler = handler;
  }

  /// 设置 ReadBookNotifier 实例（在 main.dart 初始化后调用）
  static void setInstance(ReadBookNotifier notifier) {
    _instance = notifier;
  }

  /// 获取 ReadBookNotifier 实例
  static ReadBookNotifier? get instance => _instance;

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
      state = state.copyWith(status: ReadStatus.error, error: '打开书籍失败: $e');
    }
  }

  /// 加载章节列表
  Future<void> loadChapterList(String bookUrl) async {
    try {
      final chapters = await _chapterDao.getChapterList(bookUrl);
      if (!mounted) return;
      state = state.copyWith(chapterList: chapters);
    } catch (e) {
      if (!mounted) rethrow;
      state = state.copyWith(error: '加载章节列表失败: $e');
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
      print('ReadBookNotifier._getNetworkBookContent - 开始获取网络书籍内容');
      print('  - 书籍: ${book.name}');
      print('  - 章节: ${chapter.title}');

      // 1. 检查缓存文件是否存在（已实现）
      final cacheFile = await _getCacheFile(book, chapter);
      if (cacheFile != null && await cacheFile.exists()) {
        final content = await cacheFile.readAsString();
        if (content.isNotEmpty) {
          print('ReadBookNotifier._getNetworkBookContent - 从缓存读取成功');
          return content;
        }
      }

      // 2. 缓存不存在，尝试从书源下载
      print('ReadBookNotifier._getNetworkBookContent - 缓存不存在，需要从书源下载');

      // 3. 获取书源（已实现）
      final bookSource = await _getBookSource(book);

      if (bookSource == null) {
        // 4. 没有书源，返回错误
        final errorMsg = '加载正文失败\n没有书源';
        print('ReadBookNotifier._getNetworkBookContent - $errorMsg');
        return errorMsg;
      }

      // 5. 从书源下载内容（已实现）
      print('ReadBookNotifier._getNetworkBookContent - 开始从书源下载内容');
      print('  - 书源: ${bookSource.bookSourceName}');
      print('  - 书源URL: ${bookSource.bookSourceUrl}');

      try {
        // 调用 CacheBook 下载章节（对应原项目 CacheBook.download）
        print('ReadBookNotifier._getNetworkBookContent - 开始从书源下载内容');
        print('  - 书源: ${bookSource.bookSourceName}');
        print('  - 书源URL: ${bookSource.bookSourceUrl}');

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

        print('ReadBookNotifier._getNetworkBookContent - 下载成功');
        print('  - 内容长度: ${content.length} 字符');

        return content;
      } catch (e) {
        print('ReadBookNotifier._getNetworkBookContent - 下载失败: $e');
        return '加载正文失败\n$e';
      }
    } catch (e) {
      print('ReadBookNotifier._getNetworkBookContent - 错误: $e');
      return '加载正文失败\n$e';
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
        print('ReadBookNotifier._getCacheFile - 无法获取外部存储目录');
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

      print('ReadBookNotifier._getCacheFile - 缓存文件路径: ${cacheFile.path}');
      return cacheFile;
    } catch (e) {
      print('ReadBookNotifier._getCacheFile - 错误: $e');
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

      if (bookSource != null) {
        print(
          'ReadBookNotifier._getBookSource - 找到书源: ${bookSource.bookSourceName}',
        );
      } else {
        print(
          'ReadBookNotifier._getBookSource - 未找到书源 (origin: ${book.origin})',
        );
      }

      return bookSource;
    } catch (e) {
      print('ReadBookNotifier._getBookSource - 错误: $e');
      return null;
    }
  }

  /// 更新朗读通知（内部方法，对应原项目 BaseReadAloudService.upReadAloudNotification）
  ///
  /// [isPlaying] 是否正在播放
  void _updateReadAloudNotification({required bool isPlaying}) {
    if (_audioHandler == null || state.book == null) {
      print(
        'ReadBookNotifier._updateReadAloudNotification - audioHandler 或 book 为 null，跳过更新',
      );
      return;
    }

    // 获取章节标题
    final chapterTitle =
        state.chapterList.isNotEmpty &&
            state.durChapterIndex < state.chapterList.length
        ? state.chapterList[state.durChapterIndex].title
        : '未知章节';

    _audioHandler!.updateReadAloudNotification(
      bookName: state.book!.name,
      chapterTitle: chapterTitle,
      isPlaying: isPlaying,
    );

    print('ReadBookNotifier - 已更新朗读通知');
    print('  - 书籍: ${state.book!.name}');
    print('  - 章节: $chapterTitle');
    print('  - 播放状态: ${isPlaying ? "播放中" : "暂停"}');
  }

  /// 上一页
  Future<void> prevPage() async {
    if (!state.hasPrevPage) {
      // 如果是第一页，加载上一章节
      if (state.hasPrevChapter) {
        await loadChapterContent(state.durChapterIndex - 1);
      }
      return;
    }

    state = state.copyWith(durPageIndex: state.durPageIndex - 1);

    await saveProgress();
  }

  /// 下一页
  Future<void> nextPage() async {
    if (!state.hasNextPage) {
      // 如果是最后一页，加载下一章节
      if (state.hasNextChapter) {
        await loadChapterContent(state.durChapterIndex + 1);
      }
      return;
    }

    state = state.copyWith(durPageIndex: state.durPageIndex + 1);

    await saveProgress();
  }

  /// 跳转到指定章节
  Future<void> jumpToChapter(int chapterIndex) async {
    if (chapterIndex < 0 || chapterIndex >= state.chapterList.length) {
      state = state.copyWith(error: '章节索引超出范围');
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
      print('ReadBookNotifier.skipToPage - 页面索引超出范围: $pageIndex');
      return;
    }

    final chapterPos =
        state.curTextChapter?.getReadLength(pageIndex) ?? pageIndex;
    state = state.copyWith(durPageIndex: pageIndex, durChapterPos: chapterPos);

    print('ReadBookNotifier.skipToPage - 跳转到页面: $pageIndex');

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
      print('ReadBookNotifier.setPageIndex - 页面索引超出范围: $index');
      return;
    }

    final pos = state.curTextChapter?.getReadLength(index) ?? index;
    state = state.copyWith(durPageIndex: index, durChapterPos: pos);

    print('ReadBookNotifier.setPageIndex - 设置页面索引: $index');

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

    print('ReadBookNotifier._onPageChanged - 页面已变化: ${state.durPageIndex}');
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
      print('ReadBookNotifier._saveReadRecord - 保存失败: $e');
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

  /// 保存阅读进度
  Future<void> saveProgress() async {
    if (state.book == null) return;

    try {
      final book = state.book!;
      book.durChapterIndex = state.durChapterIndex;
      book.durChapterPos = state.durChapterPos;
      book.durChapterTime = DateTime.now().millisecondsSinceEpoch;

      await _bookDao.updateBook(book: book);
    } catch (e) {
      state = state.copyWith(error: '保存进度失败: $e');
    }
  }

  /// 关闭书籍
  void closeBook() {
    state = const ReadBookState();
  }

  /// 释放资源并取消所有任务（对应原项目 ReadBook.releaseAndCancel）
  ///
  /// 当退出阅读页面时调用，确保：
  /// 1. 取消所有章节加载任务
  /// 2. 取消预下载任务
  /// 3. 释放协程作用域
  /// 4. 清空状态
  void releaseAndCancel() {
    // 取消所有章节加载任务
    clearExpiredChapterLoadingJob(true);

    // 取消预下载任务
    cancelPreDownloadTask();

    // 清空状态
    state = const ReadBookState();

    // 重置实例引用（如果需要）
    // _instance = null;

    print('ReadBookNotifier.releaseAndCancel - 资源已释放');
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
    final newPos = toLast
        ? (prevChapter?.lastReadLength ?? 0)
        : 0;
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

  /// 翻到下一页（对应原项目 ReadBook.moveToNextPage）
  ///
  /// 返回：是否成功翻页（如果已经是最后一页则返回 false）
  bool moveToNextPage() {
    if (state.durPageIndex < state.totalPages - 1) {
      // 同一章节内翻页
      state = state.copyWith(durPageIndex: state.durPageIndex + 1);
      return true;
    } else if (state.durChapterIndex < state.chapterList.length - 1) {
      // 需要翻到下一章
      // 这里不直接调用 moveToNextChapter，因为那是异步的
      // 返回 false 让调用者知道需要加载下一章
      return false;
    }
    // 已经是最后一页
    return false;
  }

  /// 翻到上一页（对应原项目 ReadBook.moveToPrevPage）
  ///
  /// 返回：是否成功翻页（如果已经是第一页则返回 false）
  bool moveToPrevPage() {
    if (state.durPageIndex > 0) {
      // 同一章节内翻页
      state = state.copyWith(durPageIndex: state.durPageIndex - 1);
      return true;
    } else if (state.durChapterIndex > 0) {
      // 需要翻到上一章
      // 返回 false 让调用者知道需要加载上一章
      return false;
    }
    // 已经是第一页
    return false;
  }

  /// 开始朗读（对应原项目 ReadBook.readAloud Line 492-498）
  ///
  /// 如果当前章节已加载完成，则启动朗读服务
  Future<void> readAloud() async {
    if (state.book == null) {
      print('ReadBookNotifier.readAloud - 没有打开书籍');
      return;
    }

    final textContent =
        state.curTextChapter?.textPages
            .map((p) => p.text)
            .where((t) => t.isNotEmpty)
            .join('\n') ??
        state.chapterContent;

    if (textContent == null || textContent.isEmpty) {
      print('ReadBookNotifier.readAloud - 章节内容未加载');
      return;
    }

    try {
      print('ReadBookNotifier.readAloud - 准备启动朗读服务');
      print('  - 书籍: ${state.book!.name}');
      print('  - 章节: ${state.durChapterIndex + 1}');
      print('  - 段落: 0');
      print('  - 内容长度: ${textContent.length} 字符');

      final eventData = {
        'play': true,
        'chapterIndex': state.durChapterIndex,
        'paragraphIndex': 0,
        'textContent': textContent,
      };

      eventBus.emit(event_bus.EventBus.readAloudPlay, eventData);

      print('ReadBookNotifier.readAloud - 已发送 readAloudPlay 事件');
      print('  - 事件数据: $eventData');

      // 更新朗读通知（播放状态）
      _updateReadAloudNotification(isPlaying: true);
    } catch (e) {
      print('ReadBookNotifier.readAloud - 失败: $e');
      state = state.copyWith(error: '启动朗读失败: $e');
    }
  }

  /// 重置书籍数据（对应原项目 ReadBook.resetData Line 98）
  ///
  /// [book] 要重置的书籍
  Future<void> resetData(Book book) async {
    try {
      print('ReadBookNotifier.resetData - 重置书籍数据: ${book.name}');

      // 1. 清空当前状态
      state = state.copyWith(
        book: book,
        durChapterIndex: book.durChapterIndex,
        durPageIndex: 0,
        durChapterPos: 0,
        chapterContent: null,
        chapterList: [],
        status: ReadStatus.loading,
        error: null,
        clearTextChapters: true,
        clearMsg: true,
        isInitFinish: false,
      );

      // 2. 重新加载章节列表
      await loadChapterList(book.bookUrl);

      // 3. 加载当前章节内容
      final chapterIndex = book.durChapterIndex;
      await loadChapterContent(chapterIndex);

      // 4. 更新状态为阅读中，并标记初始化完成
      state = state.copyWith(status: ReadStatus.reading, isInitFinish: true);

      print('ReadBookNotifier.resetData - 重置完成');
    } catch (e) {
      print('ReadBookNotifier.resetData - 失败: $e');
      state = state.copyWith(
        status: ReadStatus.error,
        error: '重置书籍数据失败: $e',
        isInitFinish: true,
      );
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
        await AppWebDav.uploadBookProgress(book);
        await _bookDao.updateBook(book: book);
        uploadSuccessAction?.call();
      } else if (progress.durChapterIndex > book.durChapterIndex ||
          progress.durChapterPos > book.durChapterPos) {
        newProgressAction?.call(progress);
      } else {
        syncSuccessAction?.call();
      }
    } catch (e) {
      print('ReadBookNotifier.syncProgress - 同步失败: $e');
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

  /// 清除全文搜索高亮（对应原项目 ReadBook.clearSearchResult Line 231-235）
  void clearSearchResult() {
    state.curTextChapter?.clearSearchResult();
    state.prevTextChapter?.clearSearchResult();
    state.nextTextChapter?.clearSearchResult();
    eventBus.emit(event_bus.EventBus.upContent);
  }

  /// 上传阅读进度（对应原项目 ReadBook.uploadProgress Line 237-247）
  Future<void> uploadProgress({bool toast = false}) async {
    final book = state.book;
    if (book == null) return;
    await AppWebDav.uploadBookProgress(book, toast: toast);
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
    print('ReadBookNotifier.clearTextChapter - 清除章节内容缓存');

    state = state.copyWith(
      chapterContent: null,
      totalPages: 0,
      clearTextChapters: true,
    );

    print('ReadBookNotifier.clearTextChapter - 清除完成');
  }

  /// 更新阅读页消息（对应原项目 ReadBook.upMsg）
  void upMsg(String? message) {
    state = state.copyWith(msg: message, clearMsg: message == null);
  }

  /// 初始化阅读（对应原项目 ReadBookViewModel.initBook）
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
      state = state.copyWith(
        book: book,
        bookSource: bookSource,
        isInitFinish: false,
        clearMsg: true,
      );
      await loadChapterList(book.bookUrl);
    } else {
      await resetData(book);
      if (bookSource != null) {
        state = state.copyWith(bookSource: bookSource);
      }
    }

    if (!chapterChanged) {
      await loadContentAwait(
        state.durChapterIndex,
        upContent: false,
        resetPageOffset: true,
      );
      final idx = state.durChapterIndex;
      if (idx > 0) {
        unawaited(loadContentAwait(idx - 1, upContent: false));
      }
      if (idx < state.chapterList.length - 1) {
        unawaited(loadContentAwait(idx + 1, upContent: false));
      }
    }

    // 设置初始化完成（对应原项目 ReadBookViewModel.initBook）
    state = state.copyWith(isInitFinish: true);

    // 自动换源 - 对应原项目 ReadBookViewModel.autoChangeSource Line 144-147, 291-335
    // 当非本地书籍且没有书源时，自动搜索可用书源并切换
    if (!book.isLocal && bookSource == null) {
      unawaited(_autoChangeSource(book.name, book.author));
    }
  }

  /// 自动换源 - 对应原项目 ReadBookViewModel.autoChangeSource Line 291-335
  ///
  /// 当书籍没有可用书源时，自动搜索其他书源并切换到可用源
  Future<void> _autoChangeSource(String name, String author) async {
    if (!AppConfig.instance.autoChangeSource) return;

    upMsg('自动换源中...');
    try {
      final sources = await appDb.bookSourceDao.allEnabled;
      if (sources.isEmpty) {
        upMsg('没有启用的书源');
        return;
      }

      for (final source in sources) {
        try {
          // 精确搜索 - 对应原项目 WebBook.preciseSearchAwait
          final searchBooks = await WebBook.searchBookAwait(source, name);
          Book? matchedBook;
          for (final searchBook in searchBooks) {
            if (_isAuthorMatch(searchBook.author, author)) {
              matchedBook = searchBook.toBook();
              break;
            }
          }
          if (matchedBook == null) continue;

          // 获取书籍详情
          matchedBook = await WebBook.getBookInfoAwait(source, matchedBook);

          // 获取目录
          final toc = await WebBook.getChapterListAwait(source, matchedBook);
          if (toc.isEmpty) continue;

          // 尝试获取当前章节内容验证书源可用
          final chapter = toc.length > state.durChapterIndex
              ? toc[state.durChapterIndex]
              : toc.last;
          final nextChapter = toc.length > chapter.index
              ? toc[chapter.index]
              : toc.first;
          await WebBook.getContentAwait(
            source,
            matchedBook,
            chapter,
            nextChapterUrl: nextChapter.url,
          );

          // 验证成功，切换到此书源
          await changeTo(matchedBook, toc);
          upMsg(null);
          return;
        } catch (e) {
          // 继续尝试下一个书源
          continue;
        }
      }
      upMsg('自动换源失败，没有合适书源');
    } catch (e) {
      upMsg('自动换源失败: $e');
    }
  }

  /// 检查作者是否匹配（简化版）
  bool _isAuthorMatch(String? searchAuthor, String currentAuthor) {
    if (searchAuthor == null || searchAuthor.isEmpty) return false;
    return searchAuthor.contains(currentAuthor) ||
        currentAuthor.contains(searchAuthor);
  }

  /// 换源切换 - 对应原项目 ReadBookViewModel.changeTo Line 259-288
  Future<void> changeTo(Book book, List<BookChapter> toc) async {
    final oldBook = state.book;
    if (oldBook == null) return;

    // 迁移书籍数据到新书源
    book.durChapterIndex = oldBook.durChapterIndex;
    book.durChapterPos = oldBook.durChapterPos;
    book.durChapterTitle = oldBook.durChapterTitle;

    // 保存新书
    await appDb.bookDao.insertBook(book: book);

    // 更新目录 - 先删除旧目录再插入新目录
    await appDb.bookChapterDao.deleteByBook(oldBook.bookUrl);
    for (final chapter in toc) {
      await appDb.bookChapterDao.insertChapter(chapter: chapter);
    }

    // 重新加载
    state = state.copyWith(
      book: book,
      chapterList: toc,
      clearMsg: true,
    );

    await loadContentAwait(
      state.durChapterIndex,
      upContent: true,
      resetPageOffset: false,
    );
  }

  Future<TextChapter> _buildTextChapter(
    Book book,
    BookChapter chapter,
    String rawContent,
  ) async {
    final processor = ContentProcessor.get(book);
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
      print('ReadBookNotifier.loadContent - 没有打开书籍');
      callback();
      return;
    }

    try {
      print('ReadBookNotifier.loadContent - 开始加载章节内容');

      // 加载当前章节内容
      await loadChapterContent(state.durChapterIndex);

      print('ReadBookNotifier.loadContent - 加载完成');

      // 执行回调
      callback();
    } catch (e) {
      print('ReadBookNotifier.loadContent - 失败: $e');
      state = state.copyWith(error: '加载章节内容失败: $e');
      callback();
    }
  }

  /// 异步加载章节内容（对应原项目 ReadBook.loadContentAwait Line 65-84）
  ///
  /// [index] 章节索引
  /// [upContent] 是否更新内容（暂未使用）
  /// [resetPageOffset] 是否重置页面偏移
  /// [success] 成功回调
  Future<void> loadContentAwait(
    int index, {
    bool upContent = true,
    bool resetPageOffset = false,
    VoidCallback? success,
  }) async {
    if (state.book == null) {
      print('ReadBookNotifier.loadContentAwait - 没有打开书籍');
      return;
    }

    // 检查是否已经在加载中（对应原项目 addLoading Line 145-149）
    if (_loadingChapters.contains(index)) {
      print('ReadBookNotifier.loadContentAwait - 章节 $index 已在加载中');
      return;
    }

    _loadingChapters.add(index);

    try {
      print('ReadBookNotifier.loadContentAwait - 开始加载章节 $index');

      final book = state.book!;

      // 获取章节信息（对应原项目 Line 74）
      final chapters = await _chapterDao.getChapterList(book.bookUrl);
      if (index < 0 || index >= chapters.length) {
        throw Exception('章节索引超出范围');
      }
      final chapter = chapters[index];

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

      print('ReadBookNotifier.loadContentAwait - 章节 $index 加载成功');
    } catch (e) {
      if (!mounted) rethrow;
      state = state.copyWith(
        error: '加载正文出错\n$e',
        isInitFinish: true, // 即使失败也要设置，避免卡住
        isLoadingChapter: false,
      );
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
      print('ReadBookNotifier.preDownloadChapter - 章节索引超出范围');
      // 尝试刷新目录
      await upToc();
      return;
    }

    final chapter = state.chapterList[index];

    // 检查是否已有内容（对应原项目 Line 97-98）
    if (_downloadedChapters.contains(index)) {
      print('ReadBookNotifier.preDownloadChapter - 章节 $index 已下载');
      return;
    }

    // 延迟 1 秒（对应原项目 Line 100）
    await Future.delayed(const Duration(seconds: 1));

    // 检查是否已在加载中（对应原项目 Line 101-103）
    if (_loadingChapters.contains(index)) {
      print('ReadBookNotifier.preDownloadChapter - 章节 $index 已在加载中');
      return;
    }

    _loadingChapters.add(index);

    try {
      print('ReadBookNotifier.preDownloadChapter - 开始预下载章节 $index');

      // 获取信号量槽位（对应原项目 Line 102）
      await _acquireDownloadSlot();

      try {
        // 调用 CacheBook 下载（对应原项目 downloadIndex）
        await _cacheBookNotifier.download(book.bookUrl, chapter);

        // 标记为已下载
        _downloadedChapters.add(index);
        _downloadFailChapters.remove(index);

        print('ReadBookNotifier.preDownloadChapter - 章节 $index 预下载成功');
      } finally {
        // 释放信号量槽位
        _releaseDownloadSlot();
      }
    } catch (e) {
      print('ReadBookNotifier.preDownloadChapter - 章节 $index 预下载失败: $e');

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

    print(
      'ReadBookNotifier.batchPreDownload - 开始批量预下载: $startIndex -> $actualEndIndex',
    );

    // 逐个预下载（对应原项目 Line 205-206）
    for (var i = startIndex; i <= actualEndIndex; i++) {
      // 限制预下载数量
      if (i > startIndex + preDownloadNum) break;

      await preDownloadChapter(i);
    }

    print('ReadBookNotifier.batchPreDownload - 批量预下载完成');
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
      print('ReadBookNotifier.startPreDownloadTask - 本地书籍，跳过预下载');
      return;
    }

    // 2. 检查 preDownloadNum（对应原项目 Line 931-934）
    final preDownloadNum = AppConfig.instance.preDownloadNum;
    if (preDownloadNum < 2) {
      print('ReadBookNotifier.startPreDownloadTask - preDownloadNum < 2，跳过预下载');
      // 刷新目录
      await upToc();
      return;
    }

    // 3. 取消之前的预下载任务（对应原项目 Line 935）
    await cancelPreDownloadTask();

    // 4. 创建新的预下载任务 Completer
    _preDownloadTaskCompleter = Completer<void>();

    print('ReadBookNotifier.startPreDownloadTask - 开始后台预下载任务');
    print('  - 当前章节索引: ${state.durChapterIndex}');
    print('  - 预下载数量: $preDownloadNum');

    try {
      // 向前预下载（对应原项目 Line 938-946）
      final forwardTask = _preDownloadForward(preDownloadNum);

      // 向后预下载（对应原项目 Line 947-954）
      final backwardTask = _preDownloadBackward(preDownloadNum);

      // 等待两个任务完成
      await Future.wait([forwardTask, backwardTask]);

      print('ReadBookNotifier.startPreDownloadTask - 后台预下载任务完成');
    } catch (e) {
      if (e is Exception && e.toString().contains('下载已取消')) {
        print('ReadBookNotifier.startPreDownloadTask - 预下载任务已取消');
      } else {
        print('ReadBookNotifier.startPreDownloadTask - 预下载任务失败: $e');
      }
    } finally {
      // 标记任务完成
      if (!_preDownloadTaskCompleter!.isCompleted) {
        _preDownloadTaskCompleter!.complete();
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

    print(
      'ReadBookNotifier._preDownloadForward - 向前预下载: ${durChapterIndex + 2} -> $maxChapterIndex',
    );

    // 遍历章节（对应原项目 Line 941-945）
    for (int i = durChapterIndex + 2; i <= maxChapterIndex; i++) {
      // 检查是否已下载（对应原项目 Line 942）
      if (_downloadedChapters.contains(i)) {
        continue;
      }

      // 检查失败次数（对应原项目 Line 943）
      if ((_downloadFailChapters[i] ?? 0) >= 3) {
        print('ReadBookNotifier._preDownloadForward - 章节 $i 失败次数过多，跳过');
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

    print(
      'ReadBookNotifier._preDownloadBackward - 向后预下载: ${durChapterIndex - 2} -> $minChapterIndex',
    );

    // 遍历章节（对应原项目 Line 949-953）
    for (int i = durChapterIndex - 2; i >= minChapterIndex; i--) {
      // 检查是否已下载（对应原项目 Line 950）
      if (_downloadedChapters.contains(i)) {
        continue;
      }

      // 检查失败次数（对应原项目 Line 951）
      if ((_downloadFailChapters[i] ?? 0) >= 3) {
        print('ReadBookNotifier._preDownloadBackward - 章节 $i 失败次数过多，跳过');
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
    // 检查是否有活跃的预下载任务
    if (_preDownloadTaskCompleter != null &&
        !_preDownloadTaskCompleter!.isCompleted) {
      print('ReadBookNotifier.cancelPreDownloadTask - 取消预下载任务');

      // 取消所有下载任务（对应原项目 Line 962）
      _cancelAllDownloads();

      // 标记任务完成
      if (!_preDownloadTaskCompleter!.isCompleted) {
        _preDownloadTaskCompleter!.completeError(Exception('预下载任务已取消'));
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
      print('ReadBookNotifier.upToc - 没有打开书籍');
      return;
    }

    final book = state.book!;

    // 1. 检查书籍是否可以更新（对应原项目 Line 867）
    if (!book.canUpdate) {
      print('ReadBookNotifier.upToc - 书籍不允许更新');
      return;
    }

    // 2. 检查距离最新章节数（对应原项目 Line 868）
    // chapterSize - durChapterIndex - 1 >= 3 表示还有至少 3 章未读，不需要更新
    final remainingChapters =
        state.chapterList.length - state.durChapterIndex - 1;
    if (remainingChapters >= 3) {
      print('ReadBookNotifier.upToc - 剩余章节数 >= 3，跳过更新');
      return;
    }

    // 3. 检查上次更新时间（对应原项目 Line 869）
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - book.lastCheckTime < 600000) {
      // 10 分钟 = 600000 毫秒
      print('ReadBookNotifier.upToc - 上次更新不足 10 分钟，跳过更新');
      return;
    }

    // 4. 更新最后检查时间（对应原项目 Line 870）
    book.lastCheckTime = now;

    try {
      print('ReadBookNotifier.upToc - 开始刷新目录');
      print('  - 书籍: ${book.name}');
      print('  - 当前章节数: ${state.chapterList.length}');

      // 5. 获取书源（对应原项目 Line 865）
      final bookSource = await _getBookSource(book);
      if (bookSource == null) {
        print('ReadBookNotifier.upToc - 未找到书源');
        return;
      }

      // 6. 从书源获取章节列表（对应原项目 WebBook.getChapterList Line 872）
      final newChapterList = await WebBook.getChapterListAwait(
        bookSource,
        book,
      );

      print('ReadBookNotifier.upToc - 从书源获取章节列表完成');
      print('  - 新章节数: ${newChapterList.length}');

      // 7. 如果有新章节，更新数据库和缓存（对应原项目 Line 874-885）
      if (newChapterList.length > state.chapterList.length) {
        print('ReadBookNotifier.upToc - 发现新章节，开始更新');

        // 7.1 保存旧书籍信息（对应原项目 Line 871）
        final oldBook = book.copyWith();

        // 7.2 更新书籍的总章节数（对应原项目 Line 876）
        book.totalChapterNum = newChapterList.length;
        _bookDao.updateBook(book: book);

        // 7.3 删除旧的章节列表（对应原项目 Line 881）
        await _chapterDao.deleteByBook(oldBook.bookUrl);

        // 7.4 插入新的章节列表（对应原项目 Line 882）
        await _chapterDao.insertChapter(chaptersList: newChapterList);
        if (!mounted) return;

        // 7.5 更新状态中的章节列表（对应原项目 onChapterListUpdated）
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
        return await TextFile.parseContent(book, chapter) ?? '[内容为空]';
      case 'epub':
        return await EpubFile.parseContent(book, chapter) ?? '[内容为空]';
      case 'pdf':
        return await PdfFile.parseContent(book, chapter) ?? '[内容为空]';
      case 'mobi':
      case 'azw':
      case 'azw3':
        final mobiFile = MobiFile(book);
        return await mobiFile.getContent(book, chapter) ?? '[内容为空]';
      case 'umd':
        final umdFile = UmdFile(book);
        return await umdFile.getContent(book, chapter) ?? '[内容为空]';
      default:
        throw Exception('不支持的文件格式: .$extension');
    }
  }

  /// 内容加载完成处理（对应原项目 ReadBook.contentLoadFinishAwait）
  ///
  /// [book] 书籍实体
  /// [chapter] 章节实体
  /// [content] 章节内容
  /// [upContent] 是否更新内容
  /// [resetPageOffset] 是否重置页面偏移
  Future<void> _contentLoadFinish(
    Book book,
    BookChapter chapter,
    String content,
    bool upContent,
    bool resetPageOffset, {
    int? chapterIndex,
  }) async {
    try {
      final textChapter = await _buildTextChapter(book, chapter, content);
      if (!mounted) return;
      final effectiveIndex = chapterIndex ?? chapter.index;
      _assignTextChapter(effectiveIndex, textChapter);

      if (effectiveIndex == state.durChapterIndex) {
        state = state.copyWith(
          durPageIndex: resetPageOffset ? 0 : state.durPageIndex,
          isLoadingChapter: false,
          isInitFinish: true,
          clearMsg: true,
        );
        await saveProgress();
        if (!mounted) return;
        _updateReadAloudNotification(isPlaying: false);
      } else {
        state = state.copyWith(isLoadingChapter: false);
      }
    } catch (e) {
      if (!mounted) rethrow;
      final effectiveIndex = chapterIndex ?? chapter.index;
      if (effectiveIndex == state.durChapterIndex) {
        state = state.copyWith(
          isLoadingChapter: false,
          isInitFinish: true,
          msg: '加载章节内容失败: $e',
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
      print('ReadBookNotifier.deleteBook - 删除失败: $e');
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
      print('ReadBookNotifier.loadBookByUrl - 加载失败: $e');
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
      print('ReadBookNotifier.updateBook - 书籍已更新: ${book.name}');
    }
  }
}

/// ReadBook Provider
final readBookProvider = StateNotifierProvider<ReadBookNotifier, ReadBookState>(
  (ref) {
    return ReadBookNotifier();
  },
);
