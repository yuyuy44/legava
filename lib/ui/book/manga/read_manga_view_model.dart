import 'dart:async';
import 'dart:io'; // File
import 'package:flutter/material.dart';
import 'package:legava/constants/app_log.dart'; // AppLog
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/book_progress.dart';
import 'package:legava/helpers/app_webdav.dart';
import 'package:legava/helpers/book/book_help.dart'; // BookHelp
import 'package:legava/models/web_book/web_book.dart'; // WebBook
import 'package:legava/helpers/config/app_config.dart'; // AppConfig
import 'package:legava/models/read_manga.dart'; // ReadMangaNotifier
import 'package:legava/constants/book_type.dart'; // BookType
import 'package:legava/ui/app_router.dart'; // navigatorKey
import 'package:legava/utils/app_i18n.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'read_manga_view_model.g.dart';

/// 漫画阅读状态
class ReadMangaState {
  final Book? book;
  final List<BookChapter> chapters;
  final bool isLoading; // 初始加载状态
  final bool isContentLoading; // 内容刷新加载状态（对应原项目 loadingViewVisible）
  final String? error;
  final int durChapterIndex;
  final int durChapterPos;
  final bool chapterChanged; // 章节是否已跳转

  const ReadMangaState({
    this.book,
    this.chapters = const [],
    this.isLoading = false,
    this.isContentLoading = false,
    this.error,
    this.durChapterIndex = 0,
    this.durChapterPos = 0,
    this.chapterChanged = false,
  });

  ReadMangaState copyWith({
    Book? book,
    List<BookChapter>? chapters,
    bool? isLoading,
    bool? isContentLoading,
    String? error,
    int? durChapterIndex,
    int? durChapterPos,
    bool? chapterChanged,
  }) {
    return ReadMangaState(
      book: book ?? this.book,
      chapters: chapters ?? this.chapters,
      isLoading: isLoading ?? this.isLoading,
      isContentLoading: isContentLoading ?? this.isContentLoading,
      error: error,
      durChapterIndex: durChapterIndex ?? this.durChapterIndex,
      durChapterPos: durChapterPos ?? this.durChapterPos,
      chapterChanged: chapterChanged ?? this.chapterChanged,
    );
  }
}

/// 漫画阅读 Notifier（对应原项目 ReadMangaViewModel）
@Riverpod(keepAlive: true)
class ReadMangaViewModel extends _$ReadMangaViewModel {
  final _bookDao = appDb.bookDao;
  final _bookChapterDao = appDb.bookChapterDao;

  @override

  ReadMangaState build() => const ReadMangaState();

  /// 初始化数据（对应原项目 initData Line 48-72）
  Future<void> initData(String bookUrl, {bool inBookshelf = true}) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final book = await _bookDao.getBook(bookUrl);
      if (book == null) {
        state = state.copyWith(
          isLoading: false,
          error: AppI18n.t('book_not_exist'),
        );
        AppLog().put('未找到漫画书籍\nbookUrl:$bookUrl');
        return;
      }

      // 初始化漫画数据（对应原项目 initManga(book) Line 74-117）
      await _initManga(book, inBookshelf: inBookshelf);
    } catch (e) {
      state = state.copyWith(
          isLoading: false,
          error: AppI18n.tFormat('init_failed_arg', [e]),
        );
      AppLog().put('初始化数据失败\n${e.toString()}', error: e);
    }
  }

  /// 初始化漫画数据（对应原项目 initManga Line 74-117）
  Future<void> _initManga(Book book, {required bool inBookshelf}) async {
    final isSameBook = state.book?.bookUrl == book.bookUrl;

    // 1. 更新书籍数据（对应原项目 Line 76-80）
    if (isSameBook) {
      // 同一本书，更新数据
      state = state.copyWith(
        book: book,
        durChapterIndex: book.durChapterIndex,
        durChapterPos: book.durChapterPos,
      );
    } else {
      // 新书，重置数据
      state = state.copyWith(
        book: book,
        chapters: [],
        durChapterIndex: book.durChapterIndex,
        durChapterPos: book.durChapterPos,
      );
    }

    // 2. 如果是本地书籍且 tocUrl 为空，加载书籍信息（对应原项目 Line 81-83）
    if (!book.isLocal && book.tocUrl.isEmpty) {
      final success = await loadBookInfo(book);
      if (!success) return;
    }

    // 3. 检查本地书籍文件是否存在（对应原项目 Line 85-87）
    if (book.isLocal) {
      final fileExists = await _checkLocalBookFileExist(book);
      if (!fileExists) return;
    }

    // 4. 加载章节列表（对应原项目 Line 89-91）
    final chapterCount = await _bookChapterDao.getChapterCount(book.bookUrl);
    final isModified = await book.isLocalModified();
    if (chapterCount == 0 || isModified) {
      final success = await loadChapterListAwait(book);
      if (!success) return;
    }

    // 5. 开始加载内容（对应原项目 Line 94-98）
    if (!isSameBook) {
      // 调用 ReadMangaNotifier.loadContent（对应原项目 Line 95）
      final mangaNotifier = ReadMangaNotifier();
      await mangaNotifier.loadContent(state.durChapterIndex);
    } else {
      // 调用 ReadMangaNotifier.loadOrUpContent（对应原项目 Line 97）
      final mangaNotifier = ReadMangaNotifier();
      await mangaNotifier.loadOrUpContent();
    }

    // 6. 同步阅读进度（对应原项目 Line 100-110）
    if (!state.chapterChanged && inBookshelf) {
      // 调用 ReadMangaNotifier.syncProgress（对应原项目 Line 104-109）
      final mangaNotifier = ReadMangaNotifier();
      await mangaNotifier.syncProgress();
    }

    // 7. 自动换源（如果书源为空）（对应原项目 Line 113-116）
    if (!book.isLocal) {
      // 检查书源是否为空
      final bookSource = await appDb.bookSourceDao.getBookSource(book.origin);
      if (bookSource == null && AppConfig().autoChangeSource) {
        await autoChangeSource(book.name, book.author);
        return;
      }
    }

    state = state.copyWith(isLoading: false);
  }

  /// 加载章节列表（对应原项目 loadChapterListAwait Line 119-140）
  Future<bool> loadChapterListAwait(Book book) async {
    try {
      // 获取书源（对应原项目 Line 120）
      final bookSource = await appDb.bookSourceDao.getBookSource(book.origin);
      if (bookSource == null) return true;

      final oldBook = book.copyWith();

      // 调用 WebBook.getChapterListAwait（对应原项目 Line 122）
      final chapterList = await WebBook.getChapterListAwait(
        bookSource,
        book,
        runPreJs: true,
      );

      // 更新书籍和章节（对应原项目 Line 123-131）
      if (oldBook.bookUrl == book.bookUrl) {
        await _bookDao.updateBook(book: book);
      } else {
        await _bookDao.replaceBook(oldBook, book);
        // 更新缓存文件夹名称
        await BookHelp.updateCacheFolder(oldBook, book);
      }

      await _bookChapterDao.deleteByBook(oldBook.bookUrl);
      await _bookChapterDao.insertChapter(chaptersList: chapterList);

      // 更新状态
      state = state.copyWith(chapters: chapterList);

      return true;
    } catch (e) {
      return false;
    }
  }

  /// 加载详情页（对应原项目 loadBookInfo Line 145-155）
  Future<bool> loadBookInfo(Book book) async {
    try {
      // 获取书源（对应原项目 Line 146）
      final bookSource = await appDb.bookSourceDao.getBookSource(book.origin);
      if (bookSource == null) return true;

      // 调用 WebBook.getBookInfoAwait（对应原项目 Line 148）
      await WebBook.getBookInfoAwait(bookSource, book, canReName: false);

      return true;
    } catch (e) {
      AppLog().put('详情页出错: ${e.toString()}', error: e);
      return false;
    }
  }

  /// 自动换源（对应原项目 autoChangeSource Line 160-203）
  Future<void> autoChangeSource(String name, String author) async {
    // 检查是否启用自动换源（对应原项目 Line 161）
    if (!AppConfig().autoChangeSource) return;

    try {
      // 1. 获取所有启用的书源（对应原项目 Line 163）
      final sources = await appDb.bookSourceDao.allTextEnabledPart;
      if (sources.isEmpty) {
        throw Exception('没有启用的书源');
      }

      // 2. 并发搜索书籍（对应原项目 Line 164-191）
      // 使用简单的循环代替 Flow + mapParallelSafe
      for (final sourcePart in sources) {
        try {
          final source = await appDb.bookSourceDao.getBookSource(
            sourcePart.bookSourceUrl,
          );
          if (source == null) continue;

          // 2.1 精确搜索书籍（对应原项目 Line 174）
          final book = await WebBook.preciseSearchAwait(source, name, author);
          if (book == null) {
            continue;
          }

          // 2.2 如果 tocUrl 为空，加载书籍详情（对应原项目 Line 175-177）
          if (book.tocUrl.isEmpty) {
            await WebBook.getBookInfoAwait(source, book);
          }

          // 2.3 获取章节列表（对应原项目 Line 178）
          final toc = await WebBook.getChapterListAwait(source, book);
          if (toc.isEmpty) {
            continue;
          }

          // 2.4 获取当前章节和下一章节（对应原项目 Line 179-184）
          final chapterIndex = book.durChapterIndex.clamp(0, toc.length - 1);
          final chapter = toc[chapterIndex];
          final nextChapterIndex = (chapterIndex + 1).clamp(0, toc.length - 1);
          final nextChapter = toc[nextChapterIndex];

          // 2.5 测试加载内容（对应原项目 Line 185-190）
          final content = await WebBook.getContentAwait(
            source,
            book,
            chapter,
            nextChapterUrl: nextChapter.url,
          );

          if (content.isEmpty) {
            continue;
          }

          // 3. 换源成功，调用 changeTo（对应原项目 Line 192-193）
          await changeTo(book, toc);
          return; // 找到第一个成功的书源就返回
        } catch (e) {
          continue;
        }
      }

      // 4. 没有找到合适的书源（对应原项目 Line 194-195）
      throw Exception('没有合适书源');
    } catch (e) {
      AppLog().put('自动换源失败\n${e.toString()}', error: e);
      rethrow;
    }
  }

  /// 换源（对应原项目 changeTo Line 238-254）
  Future<void> changeTo(Book book, List<BookChapter> toc) async {
    try {
      // 1. 迁移书籍数据（对应原项目 Line 239: ReadManga.book?.migrateTo(book, toc)）
      // 注意：migrateTo 语义为「将 this 的数据迁移到 newBook」，所以是 oldBook.migrateTo(book, toc)
      final oldBook = state.book;
      if (oldBook != null) {
        await oldBook.migrateTo(book, toc);
        // 保留 notShelf 标记：migrateTo 不迁移 type 字段，未加入书架的书籍
        // 换源后仍应保持 notShelf，避免出现在书架中。
        if (oldBook.isNotShelf) {
          book.addType([BookType.notShelf]);
        }
      }

      // 2. 移除更新错误标记（对应原项目 Line 240）
      book.removeType([BookType.updateError]);

      // 3. 删除旧书籍（对应原项目 Line 241）
      if (oldBook != null) {
        await _bookDao.deleteBook(book: oldBook);
      }

      // 4. 插入新书籍和章节（对应原项目 Line 242-243）
      await _bookDao.insertBook(book: book);
      await _bookChapterDao.deleteByBook(book.bookUrl);
      for (final chapter in toc) {
        await _bookChapterDao.insertChapter(chapter: chapter);
      }

      // 5. 重置数据（对应原项目 Line 244-247）
      state = state.copyWith(
        book: book,
        chapters: toc,
        durChapterIndex: book.durChapterIndex,
        durChapterPos: book.durChapterPos,
        chapterChanged: true, // 标记章节已跳转
      );

      // 6. 加载内容（对应原项目 Line 248-250）
      final mangaNotifier = ReadMangaNotifier();
      await mangaNotifier.loadContent(book.durChapterIndex);
    } catch (e) {
      AppLog().put('换源失败\n$e', error: e, toast: true);
      rethrow;
    }
  }

  /// 打开章节（对应原项目 openChapter Line 265-273）
  void openChapter(int index, {int durChapterPos = 0}) {
    if (index < state.chapters.length) {
      state = state.copyWith(
        durChapterIndex: index,
        durChapterPos: durChapterPos,
      );
      // 保存阅读进度并加载内容
      unawaited(_saveReadAndLoadContent());
    }
  }

  /// 保存阅读进度并加载内容（辅助方法）
  Future<void> _saveReadAndLoadContent() async {
    final book = state.book;
    if (book == null) return;

    try {
      // 1. 保存阅读进度
      final mangaNotifier = ReadMangaNotifier();
      await mangaNotifier.saveProgress();

      // 2. 加载内容
      await mangaNotifier.loadContent(state.durChapterIndex);
    } catch (e) {
      // 保存进度并加载内容失败
    }
  }

  /// 从书架移除（对应原项目 removeFromBookshelf Line 275-282）
  Future<void> removeFromBookshelf() async {
    final book = state.book;
    if (book != null) {
      try {
        await book.delete();
        state = state.copyWith(book: null, chapters: []);
      } catch (e) {
        // 从书架移除失败
      }
    }
  }

  /// 刷新当前章节内容（对应原项目 refreshContentDur Line 289-297）
  Future<void> refreshContentDur() async {
    final book = state.book;
    if (book != null) {
      try {
        final chapter = await _bookChapterDao.getChapterByIndex(
          book.bookUrl,
          state.durChapterIndex,
        );
        if (chapter != null) {
          // 删除章节缓存并重新加载（对应原项目 Line 189）
          await BookHelp.delContent(book, chapter);
          openChapter(
            state.durChapterIndex,
            durChapterPos: state.durChapterPos,
          );
        }
      } catch (e) {
        // 刷新章节内容失败
      }
    }
  }

  /// 检查本地书籍文件是否存在（对应原项目 ReadMangaViewModel.checkLocalBookFileExist）
  Future<bool> _checkLocalBookFileExist(Book book) async {
    try {
      final file = File(book.bookUrl);
      final exists = await file.exists();
      return exists;
    } catch (e) {
      return false;
    }
  }

  /// 同步进度（对应原项目 syncBookProgress Line 207-233）
  ///
  /// 从 WebDav 拉取阅读进度，与本地进度比较：
  /// - 进度相同：不处理
  /// - 本地进度领先：调用 [alertSync] 回调提醒用户
  /// - 服务器进度领先：自动同步进度到本地
  ///
  /// [book] 书籍对象
  /// [alertSync] 服务器进度落后于本地时的回调（用于提醒用户是否同步）
  Future<void> syncBookProgress(
    Book book, {
    void Function(BookProgress progress)? alertSync,
  }) async {
    // 对应原项目 Line 212: if (!AppConfig.syncBookProgress) return
    if (!AppConfig().syncBookProgress) return;

    try {
      // 对应原项目 Line 214: AppWebDav.getBookProgress(book)
      final progress = await AppWebDav().getBookProgress(book);

      // 对应原项目 Line 218: progress ?: return@onSuccess
      if (progress == null) return;

      // 对应原项目 Line 219-221: 进度相同则不处理
      if (progress.durChapterIndex == book.durChapterIndex &&
          progress.durChapterPos == book.durChapterPos) {
        return;
      }

      // 对应原项目 Line 222-226: 本地进度领先，调用 alertSync 回调
      if (progress.durChapterIndex < book.durChapterIndex ||
          (progress.durChapterIndex == book.durChapterIndex &&
              progress.durChapterPos < book.durChapterPos)) {
        alertSync?.call(progress);
      } else if (progress.durChapterIndex <
          book.simulatedTotalChapterNum()) {
        // 对应原项目 Line 227-231: 服务器进度领先，自动同步
        final mangaNotifier = ReadMangaNotifier();
        await mangaNotifier.setProgress(progress);
        AppLog().put(
          '自动同步阅读进度成功《${book.name}》 ${progress.durChapterTitle}',
        );
        _toastOnUi(AppI18n.t('manga_progress_synced'));
      }
    } catch (e) {
      // 对应原项目 Line 215-216: onError
      AppLog().put('拉取阅读进度失败《${book.name}》\n${e.toString()}', error: e);
    }
  }

  /// 在 UI 上显示 Toast 提示（对应原项目 context.toastOnUi）
  void _toastOnUi(String message) {
    final context = navigatorKey.currentContext;
    if (context != null) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  /// 显示加载动画（对应原项目 Callback.showLoading Line 418-422）
  void showLoading() {
    state = state.copyWith(isContentLoading: true);
  }

  /// 隐藏加载动画并刷新内容（对应原项目 Callback.upContent Line 254-290）
  void upContent() {
    state = state.copyWith(isContentLoading: false);
  }

  /// 清除漫画章节内存缓存（对应原项目 ReadManga.clearMangaChapter）
  void clearMangaChapter() {
    ReadMangaNotifier().clearMangaChapter();
    state = state.copyWith(isContentLoading: false, chapterChanged: true);
  }
}


