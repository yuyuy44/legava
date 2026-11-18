/// 漫画阅读器 - 对应原 Android 项目的 ReadManga.kt
///
/// 负责漫画阅读的状态管理、页面加载、预加载等功能
library;

import 'package:legava/generated/i18n_keys.dart';
import 'dart:async';
import 'dart:io';

import '../utils/app_paths.dart'; // AppPaths

import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/data/entities/book_progress.dart'; // BookProgress
import 'package:legava/data/entities/read_record.dart'; // ReadRecord
import 'package:legava/data/app_database.dart';
import 'package:legava/services/read_record_cover_cache.dart'; // 阅读记录封面快照
import 'package:legava/helpers/book/book_help.dart'; // BookHelp
import 'package:legava/helpers/config/app_config.dart'; // AppConfig
import 'package:legava/helpers/app_webdav.dart'; // AppWebDav
import 'package:legava/constants/event_bus.dart'; // EventBus
import 'package:legava/constants/app_log.dart'; // AppLog
import 'package:legava/utils/app_i18n.dart'; // AppI18n
import 'package:legava/view_models/web_book.dart';

part 'read_manga.g.dart';

/// 漫画页面（对应原项目 MangaPage）
class MangaPage {
  /// 图片URL
  final String imageUrl;

  /// 当前章节位置（对齐原项目 BaseMangaPage.index）
  final int index;

  /// 章节索引
  final int chapterIndex;

  /// 章节名称
  final String chapterName;

  /// 是否已加载
  final bool isLoaded;

  const MangaPage({
    required this.imageUrl,
    required this.index,
    required this.chapterIndex,
    required this.chapterName,
    this.isLoaded = false,
  });

  MangaPage copyWith({
    String? imageUrl,
    int? index,
    int? chapterIndex,
    String? chapterName,
    bool? isLoaded,
  }) {
    return MangaPage(
      imageUrl: imageUrl ?? this.imageUrl,
      index: index ?? this.index,
      chapterIndex: chapterIndex ?? this.chapterIndex,
      chapterName: chapterName ?? this.chapterName,
      isLoaded: isLoaded ?? this.isLoaded,
    );
  }
}

/// 漫画章节
class MangaChapter {
  /// 章节信息
  final BookChapter chapter;

  /// 页面列表
  final List<MangaPage> pages;

  /// 是否已加载
  final bool isLoaded;

  const MangaChapter({
    required this.chapter,
    this.pages = const [],
    this.isLoaded = false,
  });

  MangaChapter copyWith({
    BookChapter? chapter,
    List<MangaPage>? pages,
    bool? isLoaded,
  }) {
    return MangaChapter(
      chapter: chapter ?? this.chapter,
      pages: pages ?? this.pages,
      isLoaded: isLoaded ?? this.isLoaded,
    );
  }
}

/// 漫画阅读状态
class ReadMangaState {
  /// 当前书籍
  final Book? book;

  /// 当前章节索引
  final int durChapterIndex;

  /// 当前页面位置
  final int durChapterPos;

  /// 前一章节
  final MangaChapter? prevChapter;

  /// 当前章节
  final MangaChapter? currentChapter;

  /// 下一章节
  final MangaChapter? nextChapter;

  /// 是否正在加载
  final bool isLoading;

  /// 错误信息
  final String? error;

  /// 模拟章节总数（对应原项目 ReadManga.simulatedChapterSize Line 60）
  final int simulatedChapterSize;

  /// 总章节数（对应原项目 ReadManga.chapterSize Line 50）
  final int chapterSize;

  /// 章节是否已跳转（对应原项目 ReadManga.chapterChanged Line 52）
  final bool chapterChanged;

  /// 是否在书架内打开（对应原项目 ReadManga.inBookshelf Line 46）
  final bool inBookshelf;

  /// 当前书源（对应原项目 ReadManga.bookSource）
  final BookSource? bookSource;

  const ReadMangaState({
    this.book,
    this.durChapterIndex = 0,
    this.durChapterPos = 0,
    this.prevChapter,
    this.currentChapter,
    this.nextChapter,
    this.isLoading = false,
    this.error,
    this.simulatedChapterSize = 0,
    this.chapterSize = 0,
    this.chapterChanged = false,
    this.inBookshelf = false,
    this.bookSource,
  });

  ReadMangaState copyWith({
    Book? book,
    int? durChapterIndex,
    int? durChapterPos,
    MangaChapter? prevChapter,
    MangaChapter? currentChapter,
    MangaChapter? nextChapter,
    bool? isLoading,
    String? error,
    int? simulatedChapterSize,
    int? chapterSize,
    bool? chapterChanged,
    bool? inBookshelf,
    BookSource? bookSource,
  }) {
    return ReadMangaState(
      book: book ?? this.book,
      durChapterIndex: durChapterIndex ?? this.durChapterIndex,
      durChapterPos: durChapterPos ?? this.durChapterPos,
      prevChapter: prevChapter ?? this.prevChapter,
      currentChapter: currentChapter ?? this.currentChapter,
      nextChapter: nextChapter ?? this.nextChapter,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      simulatedChapterSize: simulatedChapterSize ?? this.simulatedChapterSize,
      chapterSize: chapterSize ?? this.chapterSize,
      chapterChanged: chapterChanged ?? this.chapterChanged,
      inBookshelf: inBookshelf ?? this.inBookshelf,
      bookSource: bookSource ?? this.bookSource,
    );
  }

  /// 是否有上一章节
  bool get hasPrevChapter => durChapterIndex > 0;

  /// 是否有下一章节（对应原项目 ReadManga.hasNextChapter）
  bool get hasNextChapter =>
      simulatedChapterSize > 0 && durChapterIndex < simulatedChapterSize - 1;
}

/// 漫画阅读器Notifier
@Riverpod(keepAlive: true)
class ReadMangaNotifier extends _$ReadMangaNotifier {
  /// 当前书源
  BookSource? _bookSource;

  /// 全局单例实例（用于非 Riverpod 上下文访问）
  ///
  /// 对应原项目 ReadManga 单例对象，供 SourceHelp 等外部模块检查内存缓存
  ///
  /// **只读旁路**：由 [build] 写入，dispose 时清除，只做读取、不构造实例。
  /// **绝不要写成 `ReadMangaNotifier()`** —— Riverpod Notifier 手工 new 的实例
  /// 没有绑定 element，读写 `state` 会抛 StateError（详见评审文档阶段 4-D）。
  static ReadMangaNotifier? _instance;

  /// 获取全局实例（可空）
  static ReadMangaNotifier? get instance => _instance;

  /// 获取当前书源（对应原项目 ReadManga.bookSource）
  BookSource? get bookSource => _bookSource;

  /// 加载中的章节索引列表
  final Set<int> _loadingChapters = {};

  /// 已下载的章节索引集合（对应原项目 ReadManga.downloadedChapters Line 63）
  final Set<int> _downloadedChapters = {};

  /// 下载失败的章节索引及失败次数（对应原项目 ReadManga.downloadFailChapters Line 64）
  final Map<int, int> _downloadFailChapters = {};

  /// 阅读时间统计 - 阅读开始时间（对应原项目 ReadManga.readStartTime Line 57）
  DateTime? _readStartTime;

  /// 阅读时间统计 - 当前阅读记录（对应原项目 ReadManga.readRecord Line 58）
  ReadRecord? _currentReadRecord;

  /// 预下载「代次」：每次启动/取消都递增
  ///
  /// 退出阅读页时只 complete 了 Completer，正在跑的预下载循环并不知道要停，
  /// 会继续一章一章地下载。那些下载走的是该**书源**的共享 JS 作用域，
  /// 于是退出后再打开同一书源的详情页会被排在后面（加载慢、封面取不到），
  /// 换成别的书源就正常——正是这个原因。循环每轮比对代次即可立刻退出。
  int _preDownloadGeneration = 0;

  /// 预下载任务 Completer（对应原项目 ReadManga.preDownloadTask Line 62）
  Completer<void>? _preDownloadTaskCompleter;

  /// 下载作用域 Completer（对应原项目 ReadManga.downloadScope Line 65）
  Completer<void>? _downloadScopeCompleter;
  bool get _isDownloadScopeActive =>
      _downloadScopeCompleter != null && !_downloadScopeCompleter!.isCompleted;

  /// 预下载信号量（对应原项目 ReadManga.preDownloadSemaphore Line 66）
  ///
  /// 限制并发下载数为 2
  static const int _maxConcurrentDownloads = 2;
  int _activeDownloads = 0;
  final List<Completer<void>> _downloadQueue = [];

  @override
  ReadMangaState build() {
    // 全局实例原本在 provider 的 create 回调里赋值，改到这里（对应原项目 ReadManga 单例）
    ReadMangaNotifier._instance = this;
    // dispose 时清除，兑现上面「只读旁路」注释的承诺，
    // 并与 audio_play / cache_book / read_aloud 三个同类保持一致。
    //
    // 不清除的后果：容器销毁后 instance 仍指向已失效的实例，
    // 而 SourceHelp.getBookSource 会把它持有的 bookSource 当成有效的内存缓存
    // （helpers/source/source_help.dart 的「检查 ReadManga.bookSource 内存缓存」分支），
    // 于是用过期的书源而不是回退查库。
    //
    // `== this` 守卫不可省：新实例已建立时，旧实例的 dispose 不能把新引用清掉。
    ref.onDispose(() {
      if (ReadMangaNotifier._instance == this) {
        ReadMangaNotifier._instance = null;
      }
    });
    return const ReadMangaState();
  }

  /// 加载章节内容（对应原项目 ReadManga.loadContent Line 175-189）
  ///
  /// [index] 章节索引
  Future<void> loadContent(int index) async {
    if (state.book == null) return;

    // 检查是否已经在加载中（对应原项目 Line 143-146）
    if (_loadingChapters.contains(index)) {
      return;
    }

    _loadingChapters.add(index);

    try {
      final book = state.book!;

      // 获取章节信息（对应原项目 Line 178）
      final chapter = await appDb.bookChapterDao.getChapterByIndex(
        book.bookUrl,
        index,
      );

      if (chapter == null) {
        _loadingChapters.remove(index);
        return;
      }

      // 尝试从缓存文件获取内容
      final cacheFile = await _getCacheFile(book, chapter);
      String? content;

      if (cacheFile != null && await cacheFile.exists()) {
        content = await cacheFile.readAsString();
        if (content.isNotEmpty) {
          // 从缓存读取成功
        } else {
          content = null;
        }
      }

      if (content != null) {
        // 缓存命中，直接处理
        await _contentLoadFinish(chapter, content);
      } else {
        // 缓存未命中，下载内容（对应原项目 Line 183）
        await _download(chapter);
      }
    } catch (e) {
      AppLog().put('加载正文出错', error: e);
    } finally {
      _loadingChapters.remove(index);
    }
  }

  /// 内容加载完成处理（对应原项目 ReadManga.contentLoadFinish Line 194-240）
  ///
  /// [chapter] 章节对象
  /// [content] 章节内容
  Future<void> _contentLoadFinish(BookChapter chapter, String? content) async {
    if (content == null || content.isEmpty) {
      return;
    }

    // 构建漫画章节（对应原项目 Line 214）
    final mangaChapter = await _getMangaChapter(chapter, content);

    // 检查是否有图片（对应原项目 Line 215-218）
    if (mangaChapter.pages.isEmpty && !chapter.isVolume) {
      return;
    }

    // 根据章节位置更新状态（对应原项目 Line 204-239）
    final offset = chapter.index - state.durChapterIndex;

    switch (offset) {
      case 0:
        // 当前章节
        state = state.copyWith(currentChapter: mangaChapter);
        break;
      case -1:
        // 前一章节
        state = state.copyWith(prevChapter: mangaChapter);
        break;
      case 1:
        // 下一章节
        state = state.copyWith(nextChapter: mangaChapter);
        break;
      default:
        // 其他章节，不处理
        break;
    }
  }

  /// 构建漫画章节（对应原项目 ReadManga.getMangaChapter Line 598-631）
  ///
  /// [chapter] 章节对象
  /// [content] 章节内容
  Future<MangaChapter> _getMangaChapter(
    BookChapter chapter,
    String content,
  ) async {
    // 提取图片URL（对应原项目 Line 599）
    final imageUrls = BookHelp.extractImageUrls(chapter, content);

    // 构建页面列表（对应原项目 Line 600-608）
    final pages = imageUrls.asMap().entries.map((entry) {
      return MangaPage(
        imageUrl: entry.value,
        index: entry.key,
        chapterIndex: chapter.index,
        chapterName: chapter.title,
      );
    }).toList();

    final imageCount = pages.length;

    // 如果隐藏标题且有多张图片，直接返回页面列表（对应原项目 Line 616-617）
    if (AppConfig().hideMangaTitle && imageCount > 0) {
      return MangaChapter(chapter: chapter, pages: pages, isLoaded: true);
    }

    // 否则添加标题页和结束页（对应原项目 Line 620-628）
    final allPages = <MangaPage>[];

    if (imageCount == 0 && chapter.isVolume) {
      // 卷章节，没有图片
      allPages.add(
        MangaPage(
          imageUrl: '',
          index: -1,
          chapterIndex: chapter.index,
          chapterName: chapter.title,
        ),
      );
    } else {
      // 添加阅读中标题页
      allPages.add(
        MangaPage(
          imageUrl: '',
          index: -1,
          chapterIndex: chapter.index,
          chapterName: I18nFmt.mangaReadingChapterArg(chapter.title,),
        ),
      );

      // 添加所有图片页面
      allPages.addAll(pages);

      // 添加已读完标题页
      allPages.add(
        MangaPage(
          imageUrl: '',
          index: imageCount,
          chapterIndex: chapter.index,
          chapterName: I18nFmt.mangaFinishedChapterArg(chapter.title,),
        ),
      );
    }

    return MangaChapter(chapter: chapter, pages: allPages, isLoaded: true);
  }

  /// 下载章节内容（对应原项目 ReadManga.download Line 438-460）
  ///
  /// [chapter] 章节对象
  /// [isPreDownload] 是否是预下载（预下载时使用信号量控制并发）
  Future<void> _download(
    BookChapter chapter, {
    bool isPreDownload = false,
  }) async {
    if (state.book == null) {
      _loadingChapters.remove(chapter.index);
      return;
    }

    final bookSource = _bookSource;

    if (bookSource != null) {
      try {
        // 调用 WebBook.getContentAwait 获取内容（对应原项目 Line 446）
        final content = await WebBook.getContentAwait(
          bookSource,
          state.book!,
          chapter,
        );

        // 下载成功（对应原项目 Line 447-449）
        _downloadedChapters.add(chapter.index);
        _downloadFailChapters.remove(chapter.index);

        await _contentLoadFinish(chapter, content);
      } catch (e) {
        // 下载失败（对应原项目 Line 451-453）
        _downloadFailChapters[chapter.index] =
            (_downloadFailChapters[chapter.index] ?? 0) + 1;

        await _contentLoadFinish(chapter, null);
        AppLog().put('加载正文出错', error: e);
      }
    } else {
      // 没有书源（对应原项目 Line 458）
      await _contentLoadFinish(chapter, null);
    }
  }

  /// 获取缓存文件路径（内部方法）
  ///
  /// [book] 书籍对象
  /// [chapter] 章节对象
  Future<File?> _getCacheFile(Book book, BookChapter chapter) async {
    try {
      // 与 ReadBook 保持同一套路径：BookHelp 写入的缓存根目录。
      // 早期实现少了品牌目录这一层（直接拼到文档目录），
      // 导致漫画永远读不到已缓存正文、每次都重新走网络。
      final cacheDir = Directory(
        '${await AppPaths.bookCacheDir}/${book.getFolderName()}',
      );

      if (!await cacheDir.exists()) {
        return null;
      }

      final file = File('${cacheDir.path}/${chapter.index}.txt');
      return await file.exists() ? file : null;
    } catch (e) {
      AppLog().put('获取缓存文件错误', error: e);
      return null;
    }
  }

  /// 从 bookUrl 打开漫画书籍（对应原项目 ReadMangaActivity.initData）
  ///
  /// [inBookshelf] 是否从书架打开（对应原项目 ReadManga.inBookshelf）
  Future<Book?> openBookFromUrl(
    String bookUrl, {
    bool inBookshelf = false,
  }) async {
    try {
      final book = await appDb.bookDao.getBook(bookUrl);
      if (book == null) {
        state = state.copyWith(
          isLoading: false,
          error: AppI18n.t('book_not_exist'),
        );
        return null;
      }

      await openBook(
        book,
        chapterIndex: book.durChapterIndex,
        inBookshelf: inBookshelf,
      );
      return book;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: I18nFmt.openMangaFailedArg(e),
      );
      AppLog().put('打开漫画失败', error: e);
      return null;
    }
  }

  /// 设置是否在书架内（对应原项目 ReadManga.inBookshelf = value）
  ///
  /// 在 finish 加入书架提示中，用户选择加入书架时调用
  void setInBookshelf(bool value) {
    state = state.copyWith(inBookshelf: value);
  }

  /// 打开漫画书籍（对应原项目 ReadManga.resetData Line 71-90）
  Future<void> openBook(
    Book book, {
    int chapterIndex = 0,
    bool inBookshelf = false,
  }) async {
    // 换书时整份重置：provider 是 keepAlive 的，state 里还留着上一本的
    // currentChapter/prevChapter/nextChapter，不清就会先渲染上一本的内容
    //（用户看到的就是「进了阅读页还是上一本」，等新章节加载完才刷新）。
    if (state.book?.bookUrl != book.bookUrl) {
      state = ReadMangaState(
        book: book,
        durChapterIndex: chapterIndex,
        durChapterPos: 0,
        isLoading: true,
        inBookshelf: inBookshelf,
      );
    } else {
      state = state.copyWith(
        book: book,
        durChapterIndex: chapterIndex,
        durChapterPos: 0,
        isLoading: true,
        inBookshelf: inBookshelf,
      );
    }

    // 初始化阅读记录（对应原项目 Line 73-74）
    // 注意：readTime 不在此播种——落库走 saveReadRecordDelta 的
    // 「库中当前值 + 本次间隔」语义（对应上游 saveWithCover），
    // 提前读 SUM 会在 resolvedAuthor 归并后重复计数。
    _readStartTime = DateTime.now();
    _currentReadRecord = ReadRecord(
      bookName: book.name,
      author: book.author,
      lastChapterTitle: book.durChapterTitle,
      lastChapterIndex: book.durChapterIndex,
      lastChapterPos: book.durChapterPos,
      coverUrl: _snapshotCover(book),
      lastRead: DateTime.now().millisecondsSinceEpoch,
    );
    // 首次以真实作者阅读：回填旧空作者行的有效作者（对应上游 resolveUnknownAuthor）
    unawaited(appDb.readRecordDao.resolveUnknownAuthor(book.name, book.author));

    // 清除下载状态（对应原项目 Line 85-89）
    _loadingChapters.clear();
    _downloadedChapters.clear();
    _downloadFailChapters.clear();

    try {
      // 1. 获取书源（对应原项目 Line 115-121）
      _bookSource = await appDb.bookSourceDao.getBookSource(book.origin);

      // 2. 获取章节列表（对应原项目 Line 75）
      var chapters = await appDb.bookChapterDao.getChapterList(book.bookUrl);

      // 库里没有目录时联网拉一次并入库。
      //
      // 对应上游 `if (ReadManga.chapterSize == 0) loadChapterListAwait(book)`：
      // 从发现页/搜索直接进阅读（没走过详情页、也没刷新过目录）的书，
      // 库里本来就没有章节，此前直接抛「章节列表为空」，看着像书源坏了。
      if (chapters.isEmpty && _bookSource != null) {
        try {
          // 对应上游 `if (book.tocUrl.isEmpty() && !loadBookInfo(book)) return`：
          // 目录地址还没解析过时先拉一次书籍详情，否则 getChapterListAwait
          // 会拿空 tocUrl 去请求
          if (book.tocUrl.isEmpty) {
            await WebBook.getBookInfoAwait(_bookSource!, book);
          }
          final fetched = await WebBook.getChapterListAwait(_bookSource!, book);
          if (fetched.isNotEmpty) {
            await appDb.bookChapterDao.deleteByBook(book.bookUrl);
            await appDb.bookChapterDao.insertChaptersDirect(fetched);
            // 目录拉取可能补上了 tocUrl / 最新章节，落库
            await appDb.bookDao.updateBook(book: book);
            chapters = await appDb.bookChapterDao.getChapterList(book.bookUrl);
          }
        } catch (e) {
          AppLog().putDebug('打开漫画时拉取目录失败: $e');
        }
      }

      // 3. 更新模拟章节总数（对应原项目 ReadManga.simulatedChapterSize）
      // 无论章节列表是否为空，都从数据库获取实际总数
      final chapterCount = await appDb.bookChapterDao.getChapterCount(
        book.bookUrl,
      );
      state = state.copyWith(
        simulatedChapterSize: chapterCount,
        chapterSize: chapterCount,
        bookSource: _bookSource,
      );

      if (chapters.isEmpty) {
        // 拉过一次还是空：要么书源确实没给目录（未上架 / 需 VIP / 规则失效），
        // 要么解析失败。给一条干净的提示，别把 Exception 前缀糊到界面上。
        state = state.copyWith(
          isLoading: false,
          error: AppI18n.t('chapter_list_empty_manga'),
        );
        AppLog().putDebug('打开漫画失败：目录为空（书源未返回章节）');
        return;
      }

      // 4. 加载当前章节、前一章、后一章（对应原项目 Line 154-159）
      await loadContent(chapterIndex); // 当前章
      await loadContent(chapterIndex + 1); // 下一章
      if (chapterIndex > 0) {
        await loadContent(chapterIndex - 1); // 前一章
      }

      state = state.copyWith(isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: I18nFmt.openMangaFailedArg(e),
      );
      AppLog().put('打开漫画失败', error: e);
    }
  }

  /// 下一页
  void nextPage() {
    if (state.currentChapter == null) return;

    final currentPages = state.currentChapter!.pages;
    if (state.durChapterPos < currentPages.length - 1) {
      state = state.copyWith(durChapterPos: state.durChapterPos + 1);
    } else {
      // 加载下一章
      unawaited(loadNextChapter());
    }
  }

  /// 上一页
  void prevPage() {
    if (state.durChapterPos > 0) {
      state = state.copyWith(durChapterPos: state.durChapterPos - 1);
    } else {
      // 加载上一章
      unawaited(loadPrevChapter());
    }
  }

  /// 加载下一章（对应原项目 ReadManga.moveToNextChapter Line 274-299）
  Future<void> loadNextChapter() async {
    if (state.book == null) return;

    // 检查是否有下一章（对应原项目 Line 275）
    final chapterSize = await appDb.bookChapterDao.getChapterCount(
      state.book!.bookUrl,
    );
    // 同步更新模拟章节总数（对应原项目 ReadManga.simulatedChapterSize）
    if (chapterSize != state.simulatedChapterSize) {
      state = state.copyWith(
        simulatedChapterSize: chapterSize,
        chapterSize: chapterSize,
      );
    }
    if (state.durChapterIndex >= chapterSize - 1) {
      AppLog().putDebug('跳转下一章失败,没有下一章');
      return;
    }

    state = state.copyWith(isLoading: true);

    try {
      // 更新章节索引（对应原项目 Line 280）
      final nextIndex = state.durChapterIndex + 1;

      // 移动章节（对应原项目 Line 281-283）
      state = state.copyWith(
        durChapterIndex: nextIndex,
        durChapterPos: 0,
        prevChapter: state.currentChapter,
        currentChapter: state.nextChapter,
      );

      // 如果当前章节为空，加载它（对应原项目 Line 284-289）
      if (state.currentChapter == null) {
        await loadContent(nextIndex);
      }

      // 预加载下一章（对应原项目 Line 290）
      await loadContent(nextIndex + 1);

      // 保存阅读进度（对应原项目 Line 291）
      await saveProgress();

      state = state.copyWith(isLoading: false);

      AppLog().putDebug('moveToNextChapter-curPageChanged()');
      // 页面变化处理（对应原项目 Line 293: curPageChanged()）
      curPageChanged();
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: I18nFmt.loadNextChapterFailedArg(e),
      );
      AppLog().put('加载下一章失败', error: e);
    }
  }

  /// 加载上一章（对应原项目 ReadManga.moveToPrevChapter Line 301-321）
  Future<void> loadPrevChapter() async {
    if (state.book == null) return;

    // 同步更新模拟章节总数（对应原项目 ReadManga.simulatedChapterSize）
    final chapterSize = await appDb.bookChapterDao.getChapterCount(
      state.book!.bookUrl,
    );
    if (chapterSize != state.simulatedChapterSize) {
      state = state.copyWith(
        simulatedChapterSize: chapterSize,
        chapterSize: chapterSize,
      );
    }

    // 检查是否有上一章（对应原项目 Line 302）
    if (state.durChapterIndex <= 0) {
      return;
    }

    state = state.copyWith(isLoading: true);

    try {
      // 更新章节索引（对应原项目 Line 307）
      final prevIndex = state.durChapterIndex - 1;

      // 移动章节（对应原项目 Line 308-310）
      state = state.copyWith(
        durChapterIndex: prevIndex,
        durChapterPos: 0,
        nextChapter: state.currentChapter,
        currentChapter: state.prevChapter,
      );

      // 如果当前章节为空，加载它（对应原项目 Line 311-315）
      if (state.currentChapter == null) {
        await loadContent(prevIndex);
      }

      // 预加载上一章（对应原项目 Line 316）
      await loadContent(prevIndex - 1);

      // 保存阅读进度（对应原项目 Line 317）
      await saveProgress();

      state = state.copyWith(isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: I18nFmt.loadPrevChapterFailedArg(e),
      );
      AppLog().put('加载上一章失败', error: e);
    }
  }

  /// 跳转到指定章节
  Future<void> jumpToChapter(int chapterIndex) async {
    if (state.book == null) return;
    await openBook(state.book!, chapterIndex: chapterIndex);
  }

  /// 保存阅读进度（对应原项目 ReadManga.saveRead Line 328-350）
  Future<void> saveProgress() async {
    if (state.book == null) return;

    try {
      final book = state.book!;

      // 更新书籍进度（对应原项目 Line 333-336）
      book.durChapterIndex = state.durChapterIndex;
      book.durChapterPos = state.durChapterPos;
      book.durChapterTime = DateTime.now().millisecondsSinceEpoch;

      // 获取章节标题（对应原项目 Line 338-343）
      final chapter = await appDb.bookChapterDao.getChapterByIndex(
        book.bookUrl,
        state.durChapterIndex,
      );

      if (chapter != null) {
        book.durChapterTitle = chapter.title;
      }

      // 保存到数据库（对应原项目 Line 345）
      await appDb.bookDao.updateBook(book: book);
    } catch (e) {
      AppLog().put('保存漫画阅读进度信息出错', error: e);
    }
  }

  /// 跳转到指定页（对应原项目 ReadBook.skipToPage Line 421-428）
  ///
  /// [index] 页面索引
  void skipToPage(int index) {
    if (state.currentChapter == null) {
      return;
    }

    // 设置当前页面位置（对应原项目 Line 422）
    state = state.copyWith(durChapterPos: index);

    // 通知 UI 更新内容（对应原项目 mCallback?.upContent()）
    postEvent(EventBus.upContent);

    // 保存阅读进度（对应原项目 Line 427）
    unawaited(saveProgress());
  }

  /// 加载或更新内容（对应原项目 ReadManga.loadOrUpContent Line 161-173）
  ///
  /// 如果当前章节未加载，则加载；否则通知回调更新内容
  Future<void> loadOrUpContent() async {
    if (state.book == null) return;

    // 如果当前章节未加载，加载当前章节（对应原项目 Line 162-163）
    if (state.currentChapter == null) {
      await loadContent(state.durChapterIndex);
    }

    // 加载下一章（对应原项目 Line 167-169）
    if (state.nextChapter == null &&
        state.durChapterIndex < state.simulatedChapterSize - 1) {
      await loadContent(state.durChapterIndex + 1);
    }

    // 加载上一章（对应原项目 Line 170-172）
    if (state.prevChapter == null && state.durChapterIndex > 0) {
      await loadContent(state.durChapterIndex - 1);
    }
  }

  /// 同步阅读进度 - 旧版无回调（兼容调用）
  ///
  /// 从服务器拉取进度，如果本地进度更快则上传
  Future<void> syncProgressSimple() async {
    if (state.book == null) return;
    if (!AppConfig().syncBookProgress) return;

    try {
      final book = state.book!;

      // 从服务器拉取进度（对应原项目 Line 512）
      final progress = await AppWebDav().getBookProgress(book);

      // 如果服务器没有进度或者进度比服务器快，上传现有进度（对应原项目 Line 516-524）
      if (progress == null ||
          progress.durChapterIndex < book.durChapterIndex ||
          (progress.durChapterIndex == book.durChapterIndex &&
              progress.durChapterPos < book.durChapterPos)) {
        await AppWebDav.uploadBookProgress(book);
        await appDb.bookDao.updateBook(book: book); // 更新同步时间
      } else if (progress.durChapterIndex > book.durChapterIndex ||
          progress.durChapterPos > book.durChapterPos) {
        // 进度比服务器慢，应用服务器进度（对应原项目 Line 525-529）
        await setProgress(progress);
      } else {
        // 进度相同（对应原项目 Line 530-532）
      }
    } catch (e) {
      AppLog().put('拉取阅读进度失败', error: e);
    }
  }

  /// 设置进度（对应原项目 ReadManga.setProgress Line 536-552）
  ///
  /// 应用服务器同步的进度到本地
  ///
  /// [progress] 书籍进度对象
  Future<void> setProgress(BookProgress progress) async {
    if (state.book == null) return;

    // 获取章节总数（对应原项目 Line 537）
    final chapterSize = await appDb.bookChapterDao.getChapterCount(
      state.book!.bookUrl,
    );

    // 检查章节索引是否有效，且进度有变化（对应原项目 Line 537-540）
    if (progress.durChapterIndex < chapterSize &&
        (state.durChapterIndex != progress.durChapterIndex ||
            state.durChapterPos != progress.durChapterPos)) {
      // 显示加载动画（对应原项目 Line 541）
      postEvent(EventBus.showLoading);

      if (progress.durChapterIndex == state.durChapterIndex) {
        // 同一章节，只更新位置（对应原项目 Line 542-544）
        state = state.copyWith(durChapterPos: progress.durChapterPos);

        // 刷新内容（对应原项目 Line 544）
        postEvent(EventBus.upContent);
      } else {
        // 不同章节，更新章节和位置（对应原项目 Line 545-548）
        state = state.copyWith(
          durChapterIndex: progress.durChapterIndex,
          durChapterPos: progress.durChapterPos,
        );

        // 重新加载内容
        await loadContent(progress.durChapterIndex);
      }

      // 保存阅读进度（对应原项目 Line 550）
      await saveProgress();
    }
  }

  /// 关闭漫画（对应原项目 ReadManga.unregister Line 588-596）
  ///
  /// 对齐原项目: 无条件取消所有后台任务, **不清空 state**。
  /// 重开同一本漫画可保留已加载章节, 避免重复加载。
  ///
  /// 注意: 不调用 [cancelPreDownloadTask] (它有"当前章和下一章都已加载"的前置条件,
  /// dispose 时章节可能仍在加载导致条件不满足), 这里无条件取消预下载 completer。
  void close() {
    final completer = _preDownloadTaskCompleter;
    if (completer != null && !completer.isCompleted) {
      _cancelAllDownloads();
      if (!completer.isCompleted) {
        completer.complete();
      }
    }
    _preDownloadTaskCompleter = null;
    // 让正在跑的预下载循环立刻停下（否则退出后还在拿书源的 JS 作用域下载，
    // 同书源的详情页/封面会一直排队）
    _preDownloadGeneration++;
    _loadingChapters.clear();
    _downloadedChapters.clear();
    _downloadFailChapters.clear();
  }

  /// 清除内存中的章节缓存（对应原项目 ReadManga.clearMangaChapter Line 123-127）
  void clearMangaChapter() {
    state = ReadMangaState(
      book: state.book,
      durChapterIndex: state.durChapterIndex,
      durChapterPos: state.durChapterPos,
      simulatedChapterSize: state.simulatedChapterSize,
      chapterSize: state.chapterSize,
      chapterChanged: state.chapterChanged,
      isLoading: state.isLoading,
      error: state.error,
      inBookshelf: state.inBookshelf,
    );
    _loadingChapters.clear();
  }

  // ==================== 阅读时长统计（对应原项目 ReadManga.upReadTime Line 129-139） ====================

  /// 更新阅读时间（对应原项目 ReadManga.upReadTime Line 129-139）
  ///
  /// 每次切换章节和页面变化时调用
  void upReadTime() {
    // 检查是否启用阅读记录（对应原项目 Line 132-134）
    if (!AppConfig().enableReadRecord) {
      return;
    }

    final book = state.book;
    if (book == null) return;

    final now = DateTime.now();

    // 书/作者变化（或首次）时重置记录（对应上游身份不等判断）
    final record = _currentReadRecord;
    if (record == null ||
        record.bookName != book.name ||
        record.author != book.author ||
        _readStartTime == null) {
      _readStartTime = now;
      _currentReadRecord = ReadRecord(
        bookName: book.name,
        author: book.author,
        lastChapterTitle: book.durChapterTitle,
        lastChapterIndex: book.durChapterIndex,
        lastChapterPos: book.durChapterPos,
        coverUrl: _snapshotCover(book),
        lastRead: now.millisecondsSinceEpoch,
      );
      unawaited(
        appDb.readRecordDao.resolveUnknownAuthor(book.name, book.author),
      );
      return;
    }

    // 计算本次间隔并更新快照（对应原项目 Line 135-137）
    final duration = now.difference(_readStartTime!).inMilliseconds;
    _readStartTime = now;
    _currentReadRecord = record.copyWith(
      lastRead: now.millisecondsSinceEpoch,
      lastChapterTitle: book.durChapterTitle,
      lastChapterIndex: book.durChapterIndex,
      lastChapterPos: book.durChapterPos,
      coverUrl: _snapshotCover(book),
    );

    // 异步保存到数据库（增量语义，对应原项目 Line 138）
    unawaited(_saveReadRecord(duration));
  }

  /// 取书籍封面作为阅读记录快照（取不到时保留旧值）
  static String? _snapshotCover(Book book) {
    final url = book.getDisplayCover();
    return (url != null && url.isNotEmpty) ? url : null;
  }

  /// 保存阅读记录到数据库（增量语义，对应原项目 saveWithCover）
  Future<void> _saveReadRecord(int elapsedMs) async {
    final record = _currentReadRecord;
    if (record == null) return;

    try {
      await appDb.readRecordDao.saveReadRecordDelta(record, elapsedMs);
      ReadRecordCoverCache.request(record);
    } catch (e) {
      AppLog().put('保存漫画阅读记录出错', error: e);
    }
  }

  // ==================== 页面变化处理（对应原项目 ReadManga.curPageChanged Line 323-326） ====================

  /// 页面变化处理（对应原项目 ReadManga.curPageChanged Line 323-326）
  ///
  /// 在章节切换和页面切换时调用，更新阅读时间和触发预下载
  void curPageChanged() {
    upReadTime();
    preDownload();
  }

  // ==================== 预下载逻辑（对应原项目 ReadManga.preDownload Line 379-408） ====================

  /// 预下载（对应原项目 ReadManga.preDownload Line 379-408）
  ///
  /// 前后各预下载多章，使用信号量控制并发
  void preDownload() {
    final book = state.book;
    if (book == null) return;

    // 本地书籍不需要预下载（对应原项目 Line 380）
    if (book.isLocal) return;

    // 检查预下载配置（对应原项目 Line 382-385）
    final preDownloadNum = AppConfig().preDownloadNum;
    if (preDownloadNum < 2) {
      // 如果预下载数量小于 2，则更新目录
      unawaited(upToc());
      return;
    }

    // 启动后台预下载任务（对应原项目 Line 386-407）
    unawaited(startPreDownloadTask());
  }

  /// 启动后台预下载任务（对应原项目 ReadManga.preDownload Line 386-407）
  ///
  /// 逻辑：
  /// 1. 取消之前的预下载任务
  /// 2. 启动新的预下载任务：
  ///    - 向前预下载：从 durChapterIndex + 2 到 min(durChapterIndex + preDownloadNum, chapterSize)
  ///    - 向后预下载：从 durChapterIndex - 2 到 max(durChapterIndex - min(5, preDownloadNum), 0)
  Future<void> startPreDownloadTask() async {
    if (state.book == null) return;

    // 1. 取消之前的预下载任务（对应原项目 Line 386）
    await cancelPreDownloadTask();

    // 2. 创建新的预下载任务 Completer
    // 捕获到局部变量: cancelPreDownloadTask 会把字段置 null, finally 必须用局部引用,
    // 避免误完成后续新任务替换进来的 completer。
    final completer = Completer<void>();
    _preDownloadTaskCompleter = completer;
    // 本次任务的代次：取消或重新启动都会让旧循环失效
    final generation = ++_preDownloadGeneration;

    try {
      final preDownloadNum = AppConfig().preDownloadNum;

      // 向前预下载（对应原项目 Line 389-396）
      final forwardTask = _preDownloadForward(preDownloadNum, generation);

      // 向后预下载（对应原项目 Line 397-405）
      final backwardTask = _preDownloadBackward(preDownloadNum, generation);

      // 等待两个任务完成
      await Future.wait([forwardTask, backwardTask]);
    } catch (e) {
      if (e is Exception && e.toString().contains('下载已取消')) {
        // 预下载任务已取消
      } else {
        AppLog().putDebug('漫画预下载任务失败: $e');
      }
    } finally {
      // 标记任务完成（使用局部引用）
      if (!completer.isCompleted) {
        completer.complete();
      }
    }
  }

  /// 向前预下载（对应原项目 Line 389-396）
  ///
  /// 从 durChapterIndex + 2 到 min(durChapterIndex + preDownloadNum, chapterSize)
  Future<void> _preDownloadForward(int preDownloadNum, int generation) async {
    final durChapterIndex = state.durChapterIndex;
    final chapterSize = state.chapterSize;

    // 计算最大章节索引（对应原项目 Line 391-392）
    final maxChapterIndex = (durChapterIndex + preDownloadNum).clamp(
      0,
      chapterSize,
    );

    // 遍历章节（对应原项目 Line 393-396）
    for (int i = durChapterIndex + 2; i <= maxChapterIndex; i++) {
      // 已退出阅读页 / 任务被替换：立刻停止，别再占用书源的 JS 作用域
      if (generation != _preDownloadGeneration) return;

      // 检查是否已下载（对应原项目 Line 394）
      if (_downloadedChapters.contains(i)) continue;

      // 检查失败次数（对应原项目 Line 395）
      if ((_downloadFailChapters[i] ?? 0) >= 3) continue;

      // 预下载章节（对应原项目 Line 396）
      await _downloadIndex(i, generation);
    }
  }

  /// 向后预下载（对应原项目 Line 397-405）
  ///
  /// 从 durChapterIndex - 2 到 max(durChapterIndex - min(5, preDownloadNum), 0)
  Future<void> _preDownloadBackward(int preDownloadNum, int generation) async {
    final durChapterIndex = state.durChapterIndex;

    // 计算最小章节索引（对应原项目 Line 399）
    final minChapterIndex =
        (durChapterIndex - (5 < preDownloadNum ? 5 : preDownloadNum)).clamp(
          0,
          durChapterIndex,
        );

    // 遍历章节（对应原项目 Line 400-404）
    for (int i = durChapterIndex - 2; i >= minChapterIndex; i--) {
      if (generation != _preDownloadGeneration) return;

      // 检查是否已下载（对应原项目 Line 401）
      if (_downloadedChapters.contains(i)) continue;

      // 检查失败次数（对应原项目 Line 402）
      if ((_downloadFailChapters[i] ?? 0) >= 3) continue;

      // 预下载章节（对应原项目 Line 403）
      await _downloadIndex(i, generation);
    }
  }

  /// 预下载章节（对应原项目 ReadManga.downloadIndex Line 417-433）
  ///
  /// [index] 章节索引
  Future<void> _downloadIndex(int index, int generation) async {
    if (index < 0) return;
    if (generation != _preDownloadGeneration) return;

    // 检查是否超出章节范围（对应原项目 Line 419-422）
    if (index > state.chapterSize - 1) {
      unawaited(upToc());
      return;
    }

    final book = state.book;
    if (book == null) return;

    final chapter = await appDb.bookChapterDao.getChapterByIndex(
      book.bookUrl,
      index,
    );
    if (chapter == null) return;

    // 检查是否已有内容（对应原项目 Line 425-426）
    if (await BookHelp.hasContent(book, chapter)) {
      _downloadedChapters.add(chapter.index);
    } else {
      // 延迟 1 秒（对应原项目 Line 428）
      await Future.delayed(const Duration(seconds: 1));

      // 等待期间可能已退出阅读页
      if (generation != _preDownloadGeneration) return;

      // 检查是否已在加载中（对应原项目 Line 429-431）
      if (_loadingChapters.contains(index)) return;

      _loadingChapters.add(index);

      try {
        // 获取信号量槽位（对应原项目 Line 430）
        await _acquireDownloadSlot();

        try {
          // 下载内容（对应原项目 Line 431）
          await _download(chapter, isPreDownload: true);
        } finally {
          // 释放信号量槽位
          _releaseDownloadSlot();
        }
      } catch (e) {
        AppLog().putDebug('漫画预下载章节 $index 失败: $e');
      } finally {
        _loadingChapters.remove(index);
      }
    }
  }

  /// 取消预下载任务（对应原项目 ReadManga.cancelPreDownloadTask Line 410-415）
  ///
  /// 如果当前章节和下一章节都已加载，则取消预下载任务
  Future<void> cancelPreDownloadTask() async {
    // 对应原项目 Line 411-414: 只有当前章节和下一章节都已加载时才取消
    if (state.currentChapter != null && state.nextChapter != null) {
      final completer = _preDownloadTaskCompleter;
      if (completer != null && !completer.isCompleted) {
        // _cancelAllDownloads 以 '下载已取消' 完成 _downloadQueue 中的 completer,
        // 被 _acquireDownloadSlot await, 异常由 startPreDownloadTask 的 catch 捕获。
        _cancelAllDownloads();

        // 必须 complete() 而非 completeError(): 此 completer 无人 await(仅作状态标志),
        // completeError 会产生未捕获异步异常, 被 CrashHandler 误判为"崩溃异常"
        // (控制台报 "Exception: 预下载任务已取消" 并置 LocalConfig.appCrash=true)。
        if (!completer.isCompleted) {
          completer.complete();
        }
      }
      _preDownloadTaskCompleter = null;
    }
    // 无论上游「是否该取消」的判断如何，退出/切换都让正在跑的循环失效
    _preDownloadGeneration++;
  }

  // ==================== 信号量控制（对应原项目 Semaphore） ====================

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

  // ==================== 目录自动更新（对应原项目 ReadManga.upToc Line 462-486） ====================

  /// 刷新目录（对应原项目 ReadManga.upToc Line 462-486）
  ///
  /// 逻辑：
  /// 1. 检查书源是否存在
  /// 2. 检查书籍是否可以更新
  /// 3. 检查距离最新章节数是否 < 3
  /// 4. 检查上次更新时间是否超过 10 分钟
  /// 5. 从书源获取新章节列表
  /// 6. 如果有新章节，更新数据库和缓存
  Future<void> upToc() async {
    final bookSource = _bookSource;
    final book = state.book;

    // 1. 检查书源是否存在（对应原项目 Line 464）
    if (bookSource == null || book == null) return;

    // 2. 检查书籍是否可以更新（对应原项目 Line 467）
    if (!book.canUpdate) return;

    // 3. 检查距离最新章节数（对应原项目 Line 468）
    // chapterSize - durChapterIndex - 1 >= 3 表示还有至少 3 章未读，不需要更新
    final remainingChapters = state.chapterSize - state.durChapterIndex - 1;
    if (remainingChapters >= 3) return;

    // 4. 检查上次更新时间（对应原项目 Line 469）
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - book.lastCheckTime < 600000) {
      // 10 分钟 = 600000 毫秒
      return;
    }

    // 5. 更新最后检查时间（对应原项目 Line 470）
    book.lastCheckTime = now;

    try {
      // 6. 从书源获取章节列表（对应原项目 Line 471）
      final cList = await WebBook.getChapterListAwait(bookSource, book);

      // 7. 如果有新章节，更新数据库和缓存（对应原项目 Line 473-485）
      if (cList.length > state.chapterSize) {
        // 7.1 更新书籍（对应原项目 Line 475-478）
        await appDb.bookDao.updateBook(book: book);

        // 7.2 删除旧的章节列表（对应原项目 Line 480）
        await appDb.bookChapterDao.deleteByBook(book.bookUrl);

        // 7.3 插入新的章节列表（对应原项目 Line 481）
        await appDb.bookChapterDao.insertChapter(chaptersList: cList);

        // 7.4 通知章节列表更新（对应原项目 Line 482）
        onChapterListUpdated(book);

        // 7.5 如果下一章未加载，加载它（对应原项目 Line 483）
        if (state.nextChapter == null) {
          await loadContent(state.durChapterIndex + 1);
        }
      }
    } catch (e) {
      AppLog().put('漫画更新目录失败', error: e);
    }
  }

  /// 章节列表更新后的回调（对应原项目 ReadManga.onChapterListUpdated Line 562-576）
  ///
  /// 当书籍目录更新后，通知阅读器更新状态
  ///
  /// [newBook] 更新后的书籍信息
  /// [loadContent] 是否重新加载内容（默认 true）
  void onChapterListUpdated(Book newBook, {bool loadContent = true}) {
    final currentBook = state.book;

    // 检查新书籍是否与当前书籍同名同作者（对应原项目 Line 563: isSameNameAuthor）
    if (currentBook == null ||
        currentBook.name != newBook.name ||
        currentBook.author != newBook.author) {
      return;
    }

    // 更新书籍信息（对应原项目 Line 564）
    final newChapterSize = newBook.totalChapterNum;
    final newSimulatedChapterSize = newBook.simulatedTotalChapterNum();

    // 如果章节索引超出范围，调整 durChapterIndex（对应原项目 Line 567-569）
    int newChapterIndex = state.durChapterIndex;
    if (newSimulatedChapterSize > 0 &&
        newChapterIndex > newSimulatedChapterSize - 1) {
      newChapterIndex = newSimulatedChapterSize - 1;
    }

    state = state.copyWith(
      book: newBook,
      chapterSize: newChapterSize,
      simulatedChapterSize: newSimulatedChapterSize,
      durChapterIndex: newChapterIndex,
    );

    // 如果没有回调，清除章节缓存；否则加载内容（对应原项目 Line 570-575）
    if (loadContent) {
      // 重新加载当前章节、前一章、后一章
      clearMangaChapter();
      unawaited(this.loadContent(state.durChapterIndex));
      unawaited(this.loadContent(state.durChapterIndex + 1));
      unawaited(this.loadContent(state.durChapterIndex - 1));
    } else {
      clearMangaChapter();
    }
  }

  // ==================== 进度同步（对应原项目 ReadManga.syncProgress Line 504-534） ====================

  /// 同步阅读进度（对应原项目 ReadManga.syncProgress Line 504-540）
  ///
  /// 从服务器拉取进度，如果本地进度更快则上传
  /// [newProgressAction] 服务器进度领先时的回调
  /// [uploadSuccessAction] 上传成功回调
  /// [syncSuccessAction] 进度相同回调
  Future<void> syncProgress({
    void Function(BookProgress progress)? newProgressAction,
    void Function()? uploadSuccessAction,
    void Function()? syncSuccessAction,
  }) async {
    if (state.book == null) return;
    if (!AppConfig().syncBookProgress) return;

    try {
      final book = state.book!;

      // 从服务器拉取进度（对应原项目 Line 512）
      final progress = await AppWebDav().getBookProgress(book);

      // 如果服务器没有进度或者进度比服务器快，上传现有进度（对应原项目 Line 516-524）
      if (progress == null ||
          progress.durChapterIndex < book.durChapterIndex ||
          (progress.durChapterIndex == book.durChapterIndex &&
              progress.durChapterPos < book.durChapterPos)) {
        // 对应原项目: AppWebDav.uploadBookProgress(BookProgress(book), uploadSuccessAction)
        await AppWebDav.uploadBookProgressWithCallback(
          BookProgress.fromBook(book),
          onSuccess: uploadSuccessAction,
        );
        await appDb.bookDao.updateBook(book: book);
      } else if (progress.durChapterIndex > book.durChapterIndex ||
          progress.durChapterPos > book.durChapterPos) {
        // 进度比服务器慢，执行传入动作（对应原项目 Line 525-529）
        newProgressAction?.call(progress);
      } else {
        syncSuccessAction?.call();
      }
    } catch (e) {
      AppLog().put('拉取漫画阅读进度失败', error: e);
    }
  }

  /// 上传阅读进度（对应原项目 ReadManga.uploadProgress Line 488-498）
  Future<void> uploadProgress({void Function()? successAction}) async {
    final book = state.book;
    if (book == null) return;

    try {
      // 对应原项目: AppWebDav.uploadBookProgress(it) { successAction?.invoke() }
      await AppWebDav.uploadBookProgress(book, onSuccess: successAction);
      await appDb.bookDao.updateBook(book: book);
    } catch (e) {
      AppLog().put('上传漫画阅读进度失败', error: e);
    }
  }
}

/// ReadManga Provider
