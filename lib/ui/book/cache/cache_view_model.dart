import 'dart:async';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/book_group.dart';
import 'package:legava/services/export_book_service.dart';
import 'package:legava/helpers/book/book_help.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/view_models/cache_book.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/string_extensions.dart';
import 'package:legava/constants/app_log.dart';
// DAO 类型（阶段 5-A：字段初始化器改 getter 后需要显式类型）
import 'package:legava/data/dao/book_chapter_dao.dart';
import 'package:legava/data/dao/book_dao.dart';
import 'package:legava/data/dao/book_group_dao.dart';

part 'cache_view_model.g.dart';

/// 缓存管理状态
class CacheState {
  final List<Book> bookList;
  final Map<String, Set<String>> cacheChapters; // bookUrl -> 已缓存的章节 URL 集合
  final bool isLoading;
  final String? error;
  final int selectedGroupId; // 当前选中的分组 ID
  final bool isDownloading; // 是否正在缓存下载
  final List<BookGroup> groupList; // 分组列表（对应原项目 groupList）

  const CacheState({
    this.bookList = const [],
    this.cacheChapters = const {},
    this.isLoading = false,
    this.error,
    this.selectedGroupId = -1,
    this.isDownloading = false,
    this.groupList = const [],
  });

  CacheState copyWith({
    List<Book>? bookList,
    Map<String, Set<String>>? cacheChapters,
    bool? isLoading,
    String? error,
    int? selectedGroupId,
    bool? isDownloading,
    List<BookGroup>? groupList,
  }) {
    return CacheState(
      bookList: bookList ?? this.bookList,
      cacheChapters: cacheChapters ?? this.cacheChapters,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
      selectedGroupId: selectedGroupId ?? this.selectedGroupId,
      isDownloading: isDownloading ?? this.isDownloading,
      groupList: groupList ?? this.groupList,
    );
  }
}

/// 缓存管理 Notifier（对应原项目 CacheViewModel）
@Riverpod(keepAlive: true)
class CacheViewModel extends _$CacheViewModel {
  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  BookDao get _bookDao => _appDb.bookDao;
  BookChapterDao get _chapterDao => _appDb.bookChapterDao;
  BookGroupDao get _bookGroupDao => _appDb.bookGroupDao;

  /// 分组数据流订阅（对应原项目 initGroupData 中的 flowAll + collect）
  StreamSubscription<List<BookGroup>>? _groupSubscription;

  @override
  CacheState build() {
    // 原构造函数 body：build() 期间不允许读写 state，延迟到下一个 microtask
    unawaited(
      Future.microtask(() {
        _initGroupStream();
        unawaited(loadBooks());
      }),
    );
    // 原 dispose()：Notifier 无 dispose 可覆写，改为注册销毁回调
    ref.onDispose(() {
      unawaited(_groupSubscription?.cancel());
    });
    return const CacheState();
  }

  /// 监听分组数据变化（对应原项目 initGroupData Line 271-282）
  ///
  /// 订阅 bookGroupDao.flowAll()，当分组数据变化时更新 state.groupList，
  /// UI 据此动态构建分组子菜单（对应原项目 upMenu）
  void _initGroupStream() {
    _groupSubscription = _bookGroupDao.flowAll().listen(
      (groups) {
        if (!ref.mounted) return;
        state = state.copyWith(groupList: groups);
      },
      onError: (e) {
        // 对应原项目 AppLog.put("缓存管理界面获取分组数据失败\n${it.localizedMessage}", it)
        AppLog().put('Cache: 获取分组数据失败', error: e);
      },
    );
  }

  /// 加载书籍列表
  Future<void> loadBooks() async {
    state = state.copyWith(isLoading: true);

    try {
      List<Book> books;

      if (state.selectedGroupId > 0) {
        // 按分组筛选
        books = await _bookDao.getBooksByGroup(state.selectedGroupId);
      } else {
        // 加载所有书籍
        books = await _bookDao.all;
      }

      // 过滤掉本地书籍和音频书籍（只显示在线书籍）
      books = books.where((book) => !book.isLocal && !book.isAudio).toList();

      // 排序（对应原项目 getBookSortByGroupId）
      final sortBy = await AppConfig.instance.getBookSortByGroupId(
        state.selectedGroupId,
      );
      switch (sortBy) {
        case 0: // 按 durChapterTime 降序（默认）
          books.sort((a, b) => b.durChapterTime.compareTo(a.durChapterTime));
          break;
        case 1: // 按 latestChapterTime 降序
          books.sort(
            (a, b) => (b.latestChapterTime).compareTo(a.latestChapterTime),
          );
          break;
        case 2: // 按书名中文排序
          books.sort((a, b) => a.name.cnCompare(b.name));
          break;
        case 3: // 按 order 排序
          books.sort((a, b) => a.order.compareTo(b.order));
          break;
        case 4: // 按 max(latestChapterTime, durChapterTime) 降序
          books.sort((a, b) {
            final aLatest = a.latestChapterTime;
            final bLatest = b.latestChapterTime;
            final aTime = aLatest > a.durChapterTime
                ? aLatest
                : a.durChapterTime;
            final bTime = bLatest > b.durChapterTime
                ? bLatest
                : b.durChapterTime;
            return bTime.compareTo(aTime);
          });
          break;
      }

      state = state.copyWith(bookList: books, isLoading: false);

      // 加载缓存文件信息
      await loadCacheFiles(books);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: AppI18n.tFormat('load_failed_arg', [e]),
      );
      AppLog().put('Cache: 加载书籍异常', error: e);
    }
  }

  /// 加载缓存文件信息（对应原项目 loadCacheFiles）
  Future<void> loadCacheFiles(List<Book> books) async {
    final cacheChapters = Map<String, Set<String>>.from(state.cacheChapters);

    for (final book in books) {
      // 如果已经加载过，跳过
      if (cacheChapters.containsKey(book.bookUrl)) {
        continue;
      }

      try {
        // 获取缓存文件名列表（对应原项目 BookHelp.getChapterFiles）
        final cacheNames = await BookHelp.getChapterFiles(book);

        if (cacheNames.isNotEmpty) {
          final chapterCaches = <String>{};

          // 获取章节列表
          final chapters = await _chapterDao.getChapterList(book.bookUrl);

          // 更新书籍的总章节数
          book.totalChapterNum = chapters.length;

          // 检查每个章节是否已缓存
          for (final chapter in chapters) {
            final fileName = chapter.getFileName();
            if (cacheNames.contains(fileName) || chapter.isVolume) {
              chapterCaches.add(chapter.url);
            }
          }

          cacheChapters[book.bookUrl] = chapterCaches;
        } else {
          cacheChapters[book.bookUrl] = {};
        }
      } catch (e) {
        AppLog().put('Cache: 加载缓存文件失败 - ${book.name}', error: e);
        cacheChapters[book.bookUrl] = {};
      }
    }

    state = state.copyWith(cacheChapters: cacheChapters);
  }

  /// 设置分组筛选
  void setGroupFilter(int groupId) {
    state = state.copyWith(selectedGroupId: groupId);
    unawaited(loadBooks());
  }

  /// 开始缓存下载（对应原项目 CacheBook.start）
  ///
  /// [cacheAll] 是否缓存全部章节（true: 从0到lastChapterIndex, false: 从durChapterIndex到lastChapterIndex）
  Future<void> startCacheDownload({bool cacheAll = false}) async {
    final cacheBookNotifier = ref.read(cacheBookProvider.notifier);

    // 确认对话框后执行（对应原项目 sureCacheBook）
    for (final book in state.bookList) {
      final start = cacheAll ? 0 : book.durChapterIndex;
      final end = book.lastChapterIndex;

      if (start >= end) continue;

      // 创建缓存任务
      final task = await cacheBookNotifier.getOrCreateByBookUrl(book.bookUrl);
      if (task != null) {
        // 添加下载范围
        await cacheBookNotifier.addDownload(book.bookUrl, start, end);
      }
    }

    // 启动缓存处理
    state = state.copyWith(isDownloading: true);
    await cacheBookNotifier.startProcessJob();
    state = state.copyWith(isDownloading: false);
  }

  /// 停止缓存下载（对应原项目 CacheBook.stop）
  void stopCacheDownload() {
    final cacheBookNotifier = ref.read(cacheBookProvider.notifier);
    cacheBookNotifier.close();
    state = state.copyWith(isDownloading: false);
  }

  /// 处理 SAVE_CONTENT 事件（对应原项目 observeLiveBus SAVE_CONTENT）
  void onSaveContent(Book book, BookChapter chapter) {
    final cacheChapters = Map<String, Set<String>>.from(state.cacheChapters);
    final chapters = cacheChapters[book.bookUrl];
    if (chapters != null) {
      chapters.add(chapter.url);
      cacheChapters[book.bookUrl] = chapters;
      state = state.copyWith(cacheChapters: cacheChapters);
    }
  }

  /// 处理 UP_DOWNLOAD 事件（对应原项目 observeLiveBus UP_DOWNLOAD）
  void onUpDownload(String bookUrl) {
    // 触发 UI 刷新，更新该书籍的缓存进度
    // 通过重新加载缓存文件来更新进度
    final book = state.bookList.where((b) => b.bookUrl == bookUrl).firstOrNull;
    if (book != null) {
      // 清除该书籍的缓存信息，强制重新加载
      final cacheChapters = Map<String, Set<String>>.from(state.cacheChapters);
      cacheChapters.remove(bookUrl);
      state = state.copyWith(cacheChapters: cacheChapters);
      unawaited(loadCacheFiles([book]));
    }
  }

  /// 处理 UP_DOWNLOAD_STATE 事件（对应原项目 observeLiveBus UP_DOWNLOAD_STATE）
  void onUpDownloadState() {
    // 检查 CacheBook 是否正在运行
    final cacheBookState = ref.read(cacheBookProvider);
    final isRunning = cacheBookState.isAnyRunning;
    state = state.copyWith(isDownloading: isRunning);
  }

  /// 删除书籍缓存（对应原项目 deleteBookCache）
  Future<void> deleteBookCache(Book book) async {
    try {
      // 删除书籍缓存文件（对应原项目 BookHelp.clearCache(book)）
      await BookHelp.clearCacheByBook(book);

      // 从缓存映射中移除
      final cacheChapters = Map<String, Set<String>>.from(state.cacheChapters);
      cacheChapters.remove(book.bookUrl);

      state = state.copyWith(cacheChapters: cacheChapters);
    } catch (e) {
      AppLog().put('Cache: 删除缓存失败 - ${book.name}', error: e);
      rethrow;
    }
  }

  /// 删除所有章节缓存（对应原项目 deleteAllCache）
  Future<void> deleteAllCache() async {
    try {
      for (final book in state.bookList) {
        // 删除每本书的缓存文件（对应原项目 BookHelp.clearCache(book)）
        await BookHelp.clearCacheByBook(book);
      }

      // 清空缓存映射
      state = state.copyWith(cacheChapters: {});
    } catch (e) {
      AppLog().put('Cache: 删除所有缓存失败', error: e);
      rethrow;
    }
  }

  /// 导出书籍（对应原项目 exportBook / ExportBookService）
  ///
  /// [epubSize] 分割导出时每个 EPUB 包含的最大章节数（对应原项目 ExportConfig.epubSize）
  /// [epubScope] 自定义导出章节范围，如 "1-5,8,10-18"（对应原项目 ExportConfig.epubScope）
  Future<String?> exportBook(
    Book book,
    String exportPath,
    String exportType, {
    int epubSize = 1,
    String? epubScope,
  }) async {
    try {
      // 确定导出格式
      final format = exportType.toLowerCase() == 'epub'
          ? ExportFormat.epub
          : ExportFormat.txt;

      // 调用 ExportBookService 导出书籍
      final service = ExportBookService();
      final outputPath = await service.exportBook(
        book,
        format,
        exportPath,
        epubSize: epubSize,
        epubScope: epubScope,
      );

      return outputPath;
    } catch (e) {
      AppLog().put('Cache: 导出书籍失败 - ${book.name}', error: e);
      return null;
    }
  }

  /// 导出全部书籍（对应原项目 exportAll）
  Future<void> exportAll(String exportPath, String exportType) async {
    for (final book in state.bookList) {
      await exportBook(book, exportPath, exportType);
    }
  }

  /// 获取书籍的缓存章节数
  int getCachedChapterCount(Book book) {
    return state.cacheChapters[book.bookUrl]?.length ?? 0;
  }

  /// 获取书籍的总章节数
  int getTotalChapterCount(Book book) {
    return book.totalChapterNum;
  }

  /// 计算缓存进度百分比
  double getCacheProgress(Book book) {
    final total = getTotalChapterCount(book);
    if (total == 0) return 0.0;

    final cached = getCachedChapterCount(book);
    return cached / total;
  }
}
