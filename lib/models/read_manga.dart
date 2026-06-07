/// 漫画阅读器 - 对应原 Android 项目的 ReadManga.kt
///
/// 负责漫画阅读的状态管理、页面加载、预加载等功能
library;

import 'dart:io';
import 'package:flutter_riverpod/legacy.dart';
import 'package:path_provider/path_provider.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import '../../data/entities/book_source.dart';
import '../../data/entities/book_progress.dart'; // BookProgress
import '../../data/app_database.dart';
import '../../helpers/book/book_help.dart'; // BookHelp
import '../../helpers/config/app_config.dart'; // AppConfig
import '../../helpers/app_webdav.dart'; // AppWebDav
import '../../constants/event_bus.dart' as event_bus; // EventBus
import '../../utils/event_bus_extensions.dart'; // eventBus
import 'web_book/web_book.dart';

/// 漫画页面（对应原项目 MangaPage）
class MangaPage {
  /// 图片URL
  final String imageUrl;

  /// 页码
  final int pageIndex;

  /// 章节索引
  final int chapterIndex;

  /// 章节名称
  final String chapterName;

  /// 是否已加载
  final bool isLoaded;

  const MangaPage({
    required this.imageUrl,
    required this.pageIndex,
    required this.chapterIndex,
    required this.chapterName,
    this.isLoaded = false,
  });

  MangaPage copyWith({
    String? imageUrl,
    int? pageIndex,
    int? chapterIndex,
    String? chapterName,
    bool? isLoaded,
  }) {
    return MangaPage(
      imageUrl: imageUrl ?? this.imageUrl,
      pageIndex: pageIndex ?? this.pageIndex,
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

  /// 章节是否已跳转（对应原项目 ReadManga.chapterChanged Line 52）
  final bool chapterChanged;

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
    this.chapterChanged = false,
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
    bool? chapterChanged,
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
      chapterChanged: chapterChanged ?? this.chapterChanged,
    );
  }

  /// 是否有上一章节
  bool get hasPrevChapter => durChapterIndex > 0;

  /// 是否有下一章节（对应原项目 ReadManga.hasNextChapter）
  bool get hasNextChapter => simulatedChapterSize > 0 &&
      durChapterIndex < simulatedChapterSize - 1;
}

/// 漫画阅读器Notifier
class ReadMangaNotifier extends StateNotifier<ReadMangaState> {
  /// 当前书源
  BookSource? _bookSource;

  /// 加载中的章节索引列表
  final Set<int> _loadingChapters = {};

  /// 已下载的章节索引集合
  final Set<int> _downloadedChapters = {};

  /// 下载失败的章节索引及失败次数
  final Map<int, int> _downloadFailChapters = {};

  ReadMangaNotifier() : super(const ReadMangaState());

  /// 加载章节内容（对应原项目 ReadManga.loadContent Line 175-189）
  ///
  /// [index] 章节索引
  Future<void> loadContent(int index) async {
    if (state.book == null) return;

    // 检查是否已经在加载中（对应原项目 Line 143-146）
    if (_loadingChapters.contains(index)) {
      print('ReadMangaNotifier.loadContent - 章节 $index 已在加载中');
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
        print('ReadMangaNotifier.loadContent - 章节 $index 不存在');
        _loadingChapters.remove(index);
        return;
      }

      // 尝试从缓存文件获取内容
      final cacheFile = await _getCacheFile(book, chapter);
      String? content;

      if (cacheFile != null && await cacheFile.exists()) {
        content = await cacheFile.readAsString();
        if (content.isNotEmpty) {
          print('ReadMangaNotifier.loadContent - 从缓存读取章节 $index');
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
      print('ReadMangaNotifier.loadContent - 失败: $e');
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
      print('ReadMangaNotifier._contentLoadFinish - 章节 ${chapter.index} 内容为空');
      return;
    }

    // 构建漫画章节（对应原项目 Line 214）
    final mangaChapter = await _getMangaChapter(chapter, content);

    // 检查是否有图片（对应原项目 Line 215-218）
    if (mangaChapter.pages.isEmpty && !chapter.isVolume) {
      print('ReadMangaNotifier._contentLoadFinish - 章节 ${chapter.index} 没有图片');
      return;
    }

    // 根据章节位置更新状态（对应原项目 Line 204-239）
    final offset = chapter.index - state.durChapterIndex;

    switch (offset) {
      case 0:
        // 当前章节
        state = state.copyWith(currentChapter: mangaChapter);
        print('ReadMangaNotifier._contentLoadFinish - 加载当前章节 ${chapter.index}');
        break;
      case -1:
        // 前一章节
        state = state.copyWith(prevChapter: mangaChapter);
        print('ReadMangaNotifier._contentLoadFinish - 加载前一章节 ${chapter.index}');
        break;
      case 1:
        // 下一章节
        state = state.copyWith(nextChapter: mangaChapter);
        print('ReadMangaNotifier._contentLoadFinish - 加载下一章节 ${chapter.index}');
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
        pageIndex: entry.key,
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
          pageIndex: -1,
          chapterIndex: chapter.index,
          chapterName: chapter.title,
        ),
      );
    } else {
      // 添加阅读中标题页
      allPages.add(
        MangaPage(
          imageUrl: '',
          pageIndex: -1,
          chapterIndex: chapter.index,
          chapterName: '阅读 ${chapter.title}',
        ),
      );

      // 添加所有图片页面
      allPages.addAll(pages);

      // 添加已读完标题页
      allPages.add(
        MangaPage(
          imageUrl: '',
          pageIndex: imageCount,
          chapterIndex: chapter.index,
          chapterName: '已读完 ${chapter.title}',
        ),
      );
    }

    return MangaChapter(chapter: chapter, pages: allPages, isLoaded: true);
  }

  /// 下载章节内容（对应原项目 ReadManga.download Line 438-460）
  ///
  /// [chapter] 章节对象
  Future<void> _download(BookChapter chapter) async {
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
        print('ReadMangaNotifier._download - 下载失败: $e');
      }
    } else {
      // 没有书源（对应原项目 Line 458）
      await _contentLoadFinish(chapter, null);
      print('ReadMangaNotifier._download - 没有书源');
    }
  }

  /// 获取缓存文件路径（内部方法）
  ///
  /// [book] 书籍对象
  /// [chapter] 章节对象
  Future<File?> _getCacheFile(Book book, BookChapter chapter) async {
    try {
      // 使用与 ReadBook 相同的缓存路径逻辑
      final dir = await getApplicationDocumentsDirectory();
      final cacheDir = Directory(
        '${dir.path}/book_cache/${book.getFolderName()}',
      );

      if (!await cacheDir.exists()) {
        return null;
      }

      final file = File('${cacheDir.path}/${chapter.index}.txt');
      return await file.exists() ? file : null;
    } catch (e) {
      print('ReadMangaNotifier._getCacheFile - 错误: $e');
      return null;
    }
  }

  /// 从 bookUrl 打开漫画书籍（对应原项目 ReadMangaActivity.initData）
  Future<Book?> openBookFromUrl(String bookUrl) async {
    try {
      final book = await appDb.bookDao.getBook(bookUrl);
      if (book == null) {
        state = state.copyWith(isLoading: false, error: '书籍不存在');
        print('ReadMangaNotifier.openBookFromUrl - 未找到书籍: $bookUrl');
        return null;
      }

      await openBook(book, chapterIndex: book.durChapterIndex);
      return book;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '打开漫画失败: $e');
      print('ReadMangaNotifier.openBookFromUrl - 失败: $e');
      return null;
    }
  }

  /// 打开漫画书籍（对应原项目 ReadManga.resetData Line 71-90）
  Future<void> openBook(Book book, {int chapterIndex = 0}) async {
    state = state.copyWith(
      book: book,
      durChapterIndex: chapterIndex,
      durChapterPos: 0,
      isLoading: true,
      error: null,
    );

    try {
      // 1. 获取书源（对应原项目 Line 115-121）
      _bookSource = await appDb.bookSourceDao.getBookSource(book.origin);

      // 2. 获取章节列表（对应原项目 Line 75）
      final chapters = await appDb.bookChapterDao.getChapterList(book.bookUrl);

      // 3. 更新模拟章节总数（对应原项目 ReadManga.simulatedChapterSize）
      // 无论章节列表是否为空，都从数据库获取实际总数
      final chapterCount = await appDb.bookChapterDao.getChapterCount(
        book.bookUrl,
      );
      state = state.copyWith(simulatedChapterSize: chapterCount);

      if (chapters.isEmpty) {
        throw Exception('章节列表为空');
      }

      // 4. 加载当前章节、前一章、后一章（对应原项目 Line 154-159）
      await loadContent(chapterIndex); // 当前章
      await loadContent(chapterIndex + 1); // 下一章
      if (chapterIndex > 0) {
        await loadContent(chapterIndex - 1); // 前一章
      }

      state = state.copyWith(isLoading: false);

      print('ReadMangaNotifier.openBook - 打开漫画成功: ${book.name}');
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '打开漫画失败: $e');
      print('ReadMangaNotifier.openBook - 失败: $e');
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
      loadNextChapter();
    }
  }

  /// 上一页
  void prevPage() {
    if (state.durChapterPos > 0) {
      state = state.copyWith(durChapterPos: state.durChapterPos - 1);
    } else {
      // 加载上一章
      loadPrevChapter();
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
      state = state.copyWith(simulatedChapterSize: chapterSize);
    }
    if (state.durChapterIndex >= chapterSize - 1) {
      print('ReadMangaNotifier.loadNextChapter - 没有下一章');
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
        nextChapter: null,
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

      print('ReadMangaNotifier.loadNextChapter - 加载下一章: $nextIndex');
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '加载下一章失败: $e');
      print('ReadMangaNotifier.loadNextChapter - 失败: $e');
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
      state = state.copyWith(simulatedChapterSize: chapterSize);
    }

    // 检查是否有上一章（对应原项目 Line 302）
    if (state.durChapterIndex <= 0) {
      print('ReadMangaNotifier.loadPrevChapter - 没有上一章');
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
        prevChapter: null,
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

      print('ReadMangaNotifier.loadPrevChapter - 加载上一章: $prevIndex');
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '加载上一章失败: $e');
      print('ReadMangaNotifier.loadPrevChapter - 失败: $e');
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

      print('ReadMangaNotifier.saveProgress - 保存进度成功');
    } catch (e) {
      print('ReadMangaNotifier.saveProgress - 保存失败: $e');
    }
  }

  /// 跳转到指定页（对应原项目 ReadBook.skipToPage Line 421-428）
  ///
  /// [index] 页面索引
  void skipToPage(int index) {
    if (state.currentChapter == null) {
      print('ReadMangaNotifier.skipToPage - 当前章节未加载');
      return;
    }

    // 设置当前页面位置（对应原项目 Line 422）
    state = state.copyWith(durChapterPos: index);

    // 通知 UI 更新内容（对应原项目 mCallback?.upContent()）
    eventBus.emit(event_bus.EventBus.upContent);

    // 保存阅读进度（对应原项目 Line 427）
    saveProgress();

    print('ReadMangaNotifier.skipToPage - 跳转到第 $index 页');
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

    print('ReadMangaNotifier.loadOrUpContent - 完成');
  }

  /// 同步阅读进度（对应原项目 ReadManga.syncProgress Line 504-540）
  ///
  /// 从服务器拉取进度，如果本地进度更快则上传
  Future<void> syncProgress() async {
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
        print('ReadMangaNotifier.syncProgress - 进度已同步');
      }

      print('ReadMangaNotifier.syncProgress - 同步进度完成');
    } catch (e) {
      print('ReadMangaNotifier.syncProgress - 同步失败: $e');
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
      eventBus.emit(event_bus.EventBus.showLoading);

      if (progress.durChapterIndex == state.durChapterIndex) {
        // 同一章节，只更新位置（对应原项目 Line 542-544）
        state = state.copyWith(durChapterPos: progress.durChapterPos);

        // 刷新内容（对应原项目 Line 544）
        eventBus.emit(event_bus.EventBus.upContent);
        print(
          'ReadMangaNotifier.setProgress - 更新位置: ${progress.durChapterPos}',
        );
      } else {
        // 不同章节，更新章节和位置（对应原项目 Line 545-548）
        state = state.copyWith(
          durChapterIndex: progress.durChapterIndex,
          durChapterPos: progress.durChapterPos,
        );

        // 重新加载内容
        await loadContent(progress.durChapterIndex);
        print(
          'ReadMangaNotifier.setProgress - 跳转章节: ${progress.durChapterIndex}',
        );
      }

      // 保存阅读进度（对应原项目 Line 550）
      await saveProgress();

      print('ReadMangaNotifier.setProgress - 应用服务器进度完成');
    }
  }

  /// 关闭漫画
  void close() {
    state = const ReadMangaState();
  }

  /// 清除内存中的章节缓存（对应原项目 ReadManga.clearMangaChapter Line 123-127）
  void clearMangaChapter() {
    state = ReadMangaState(
      book: state.book,
      durChapterIndex: state.durChapterIndex,
      durChapterPos: state.durChapterPos,
      simulatedChapterSize: state.simulatedChapterSize,
      chapterChanged: state.chapterChanged,
      isLoading: state.isLoading,
      error: state.error,
    );
    _loadingChapters.clear();
    print('ReadMangaNotifier.clearMangaChapter - 已清除章节缓存');
  }
}

/// ReadManga Provider
final readMangaProvider =
    StateNotifierProvider<ReadMangaNotifier, ReadMangaState>((ref) {
      return ReadMangaNotifier();
    });
