import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/constants/app_log.dart';
import 'package:legado_flutter/services/export_book_service.dart';
import 'package:legado_flutter/helpers/book/book_help.dart';

/// 缓存管理状态
class CacheState {
  final List<Book> bookList;
  final Map<String, Set<String>> cacheChapters; // bookUrl -> 已缓存的章节 URL 集合
  final bool isLoading;
  final String? error;
  final int selectedGroupId; // 当前选中的分组 ID

  const CacheState({
    this.bookList = const [],
    this.cacheChapters = const {},
    this.isLoading = false,
    this.error,
    this.selectedGroupId = -1,
  });

  CacheState copyWith({
    List<Book>? bookList,
    Map<String, Set<String>>? cacheChapters,
    bool? isLoading,
    String? error,
    int? selectedGroupId,
  }) {
    return CacheState(
      bookList: bookList ?? this.bookList,
      cacheChapters: cacheChapters ?? this.cacheChapters,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
      selectedGroupId: selectedGroupId ?? this.selectedGroupId,
    );
  }
}

/// 缓存管理 Notifier（对应原项目 CacheViewModel）
class CacheViewModel extends StateNotifier<CacheState> {
  final _bookDao = appDb.bookDao;
  final _chapterDao = appDb.bookChapterDao;

  CacheViewModel() : super(const CacheState()) {
    loadBooks();
  }

  /// 加载书籍列表
  Future<void> loadBooks() async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      List<Book> books;

      if (state.selectedGroupId > 0) {
        // 按分组筛选
        books = await _bookDao.getByGroup(state.selectedGroupId);
      } else {
        // 加载所有书籍
        books = await _bookDao.getAll();
      }

      // 过滤掉本地书籍和音频书籍（只显示在线书籍）
      books = books.where((book) => !book.isLocal && !book.isAudio).toList();

      state = state.copyWith(bookList: books, isLoading: false);

      // 加载缓存文件信息
      await loadCacheFiles(books);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '加载失败: $e');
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
    loadBooks();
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

      AppLog().put('Cache: 已删除书籍缓存 - ${book.name}');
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

      AppLog().put('Cache: 已删除所有缓存');
    } catch (e) {
      AppLog().put('Cache: 删除所有缓存失败', error: e);
      rethrow;
    }
  }

  /// 导出书籍（对应原项目 exportBook）
  Future<String?> exportBook(
    Book book,
    String exportPath,
    String exportType,
  ) async {
    try {
      AppLog().put('Cache: 开始导出书籍 - ${book.name} ($exportType)');

      // 确定导出格式
      final format = exportType.toLowerCase() == 'epub'
          ? ExportFormat.epub
          : ExportFormat.txt;

      // 调用 ExportBookService 导出书籍
      final service = ExportBookService();
      final outputPath = await service.exportBook(book, format, exportPath);

      AppLog().put('Cache: 书籍导出成功 - $outputPath');
      return outputPath;
    } catch (e) {
      AppLog().put('Cache: 导出书籍失败 - ${book.name}', error: e);
      return null;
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

/// Cache ViewModel Provider
final cacheViewModelProvider =
    StateNotifierProvider<CacheViewModel, CacheState>(
      (ref) => CacheViewModel(),
    );
