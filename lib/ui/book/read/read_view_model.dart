import 'package:flutter/foundation.dart'; // debugPrint
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/repository/book_repository.dart';
import 'package:legava/data/repository/book_source_repository.dart';
import 'package:legava/helpers/book/book_help.dart'; // BookHelp
import 'package:legava/helpers/book/content_processor.dart'; // ContentProcessor
import 'package:legava/models/local_book/local_book.dart'; // LocalBookUtils
import 'package:legava/models/web_book/web_book.dart'; // WebBook
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/data/repository/repository_providers.dart';
import 'dart:async';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'read_view_model.g.dart';

/// 阅读状态
class ReadState {
  final Book? book;
  final List<BookChapter> chapters;
  final int currentChapterIndex;
  final String content;
  final bool isLoading;
  final String? error;
  final bool showMenu;

  const ReadState({
    this.book,
    this.chapters = const [],
    this.currentChapterIndex = 0,
    this.content = '',
    this.isLoading = false,
    this.error,
    this.showMenu = false,
  });

  ReadState copyWith({
    Book? book,
    List<BookChapter>? chapters,
    int? currentChapterIndex,
    String? content,
    bool? isLoading,
    String? error,
    bool? showMenu,
  }) {
    return ReadState(
      book: book ?? this.book,
      chapters: chapters ?? this.chapters,
      currentChapterIndex: currentChapterIndex ?? this.currentChapterIndex,
      content: content ?? this.content,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
      showMenu: showMenu ?? this.showMenu,
    );
  }
}

/// 阅读器 Notifier - 对应原 Android 项目的 ReadBookViewModel
///
/// 整合 ReadBook 模型、ContentProcessor、WebBook 等模块，提供完整的阅读功能
@Riverpod(keepAlive: true)
class ReadViewModel extends _$ReadViewModel {
  @override
  ReadState build() {
    return const ReadState();
  }

  /// 书籍仓储
  BookRepository get _books => ref.read(bookRepositoryProvider);

  /// 书源仓储
  BookSourceRepository get _sources => ref.read(bookSourceRepositoryProvider);

  /// 初始化阅读配置（对应原项目 ReadBookViewModel.initReadBookConfig Line 72-79）
  Future<void> initReadConfig(String? bookUrl) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      Book? book;

      if (bookUrl == null || bookUrl.isEmpty) {
        // 获取最后阅读的书籍（对应原项目 Line 75）
        book = await _books.lastRead();
      } else {
        // 根据 URL 获取书籍（对应原项目 Line 76）
        book = await _books.findByUrl(bookUrl);
      }

      if (book != null) {
        // 更新阅读配置（对应原项目 ReadBook.upReadBookConfig）
        // 注意：ReadBook 是一个 Riverpod Notifier，需要通过 provider 访问
        // 这里我们直接设置状态

        state = state.copyWith(
          book: book,
          currentChapterIndex: book.durChapterIndex,
          isLoading: false,
        );

        // 加载章节列表
        await _loadChapters(book);
      } else {
        state = state.copyWith(error: AppI18n.t('book_not_found'), isLoading: false);
      }
    } catch (e) {
      state = state.copyWith(error: AppI18n.tFormat('init_failed_arg', [e]), isLoading: false);
    }
  }

  /// 加载章节列表（对应原项目 ReadBookViewModel.loadChapterListAwait Line 189-235）
  ///
  /// 对齐原项目逻辑：
  /// - 如果数据库中没有章节（chapterSize == 0），则重新解析并保存
  /// - 本地书籍：调用 LocalBookUtils.getChapterList() 解析文件
  /// - 网络书籍：通过书源调用 WebBook.getChapterListAwait 获取目录
  /// - 解析后先删除旧章节，再插入新章节，最后更新书籍信息
  Future<bool> _loadChapterListAwait(Book book) async {
    if (book.isLocal) {
      try {
        final chapters = await LocalBookUtils.getChapterList(book);
        // 先删除旧章节，再插入新章节（对应原项目 delByBook + insert）
        await _books.replaceChapters(bookUrl: book.bookUrl, chapters: chapters);
        await _books.insertDirect(book);
        return true;
      } catch (e) {
        debugPrint('LoadTocError: $e');
        return false;
      }
    }
    // 网络书籍：通过书源加载目录（对应原项目 Line 212-232）
    // 获取书源（对应原项目 ReadBook.bookSource）
    final bookSource = await _sources.findByKey(book.origin);
    if (bookSource == null) {
      // 没有书源，无法加载目录，对应原项目 ReadBook.bookSource?.let 为空时直接 return true
      return true;
    }
    // 保存旧书籍快照（对应原项目 val oldBook = book.copy()）
    // WebBook.getChapterListAwait 会原地修改 book 的字段（如 bookUrl、tocUrl）
    final oldBook = book.copyWith();
    try {
      // 调用书源获取章节列表，runPreJs=true 对应原项目第三个参数
      final chapterList = await WebBook.getChapterListAwait(
        bookSource,
        book,
        runPreJs: true,
      );
      // 根据书籍 URL 是否变化决定更新策略（对应原项目 Line 217-222）
      if (oldBook.bookUrl == book.bookUrl) {
        await _books.insertDirect(book);
      } else {
        // bookUrl 变化：replace 旧书籍并更新缓存文件夹
        await _books.replace(oldBook, book);
        await BookHelp.updateCacheFolder(oldBook, book);
      }
      // 删除旧章节并插入新章节（对应原项目 Line 223-224）
      await _books.replaceChapters(
        bookUrl: oldBook.bookUrl,
        chapters: chapterList,
      );
      return true;
    } catch (e) {
      // 对应原项目 onFailure: ReadBook.upMsg(context.getString(R.string.error_load_toc))
      debugPrint('error_load_toc: $e');
      return false;
    }
  }

  /// 加载章节（从数据库读取，如果为空则重新解析）
  Future<void> _loadChapters(Book book) async {
    try {
      var chapters = await _books.chapterList(book.bookUrl);

      // 对应原项目：if (ReadBook.chapterSize == 0) loadChapterListAwait(book)
      if (chapters.isEmpty) {
        final success = await _loadChapterListAwait(book);
        if (!success) {
          state = state.copyWith(error: AppI18n.t('error_load_toc'));
          return;
        }
        chapters = await _books.chapterList(book.bookUrl);
      }

      state = state.copyWith(chapters: chapters);

      // 加载当前章节内容
      await loadCurrentChapter();
    } catch (e) {
      state = state.copyWith(error: AppI18n.tFormat('load_chapter_failed_arg', [e]));
    }
  }

  /// 加载当前章节内容（对应原项目 ReadBook.loadContent Line 534-565）
  Future<void> loadCurrentChapter() async {
    if (state.book == null || state.chapters.isEmpty) return;

    state = state.copyWith(isLoading: true, error: null);

    try {
      final chapterIndex = state.currentChapterIndex;
      if (chapterIndex < 0 || chapterIndex >= state.chapters.length) {
        state = state.copyWith(error: AppI18n.t('chapter_index_out_of_range'), isLoading: false);
        return;
      }

      final chapter = state.chapters[chapterIndex];

      // 获取章节内容（对应原项目 BookHelp.getContent Line 283-324）
      String? content;

      // 1. 优先从缓存获取
      content = await BookHelp.getContent(state.book!, chapter);

      // 2. 如果缓存不存在且是网络书籍，需要从书源下载
      if (content == null && !state.book!.isLocal) {
        // 注意：网络书籍的内容下载应该由 ReadBook 模型处理
        // ReadBook 模型已经实现了 _getNetworkBookContent 方法（见 read_book.dart Line 289-354）
        // 在实际使用中，应该通过 readProvider 访问 ReadBook 模型来异步加载内容
        // 这里暂时显示提示信息，引导用户刷新或下载
        content = AppI18n.t('chapter_content_not_downloaded');
      }

      // 3. 应用内容处理器（对应原项目 ContentProcessor.get().getContent）
      if (content != null) {
        // 使用 getAsync 确保替换规则已加载完成
        final processor = await ContentProcessor.getAsync(state.book!);
        final bookContent = await processor.getContent(
          state.book!,
          chapter,
          content,
          includeTitle: false,
        );

        // 将 BookContent 的 textList 列表转换为字符串
        content = bookContent.textList.join('\n');
      }

      state = state.copyWith(content: content ?? AppI18n.t('chapter_content_load_failed'), isLoading: false);

      // 保存阅读进度（对应原项目 ReadBook.saveRead Line 107）
      await _saveProgress();
    } catch (e) {
      state = state.copyWith(error: AppI18n.tFormat('load_chapter_failed_arg', [e]), isLoading: false);
    }
  }

  /// 跳转到指定章节（对应原项目 ReadBookViewModel.openChapter Line 337-339）
  Future<void> jumpToChapter(int chapterIndex) async {
    if (chapterIndex < 0 || chapterIndex >= state.chapters.length) return;

    state = state.copyWith(currentChapterIndex: chapterIndex);
    await loadCurrentChapter();

    // 保存阅读进度
    await _saveProgress();
  }

  /// 下一章（对应原项目 ReadBook.nextChapter）
  Future<void> nextChapter() async {
    if (state.currentChapterIndex < state.chapters.length - 1) {
      await jumpToChapter(state.currentChapterIndex + 1);
    }
  }

  /// 上一章（对应原项目 ReadBook.prevChapter）
  Future<void> prevChapter() async {
    if (state.currentChapterIndex > 0) {
      await jumpToChapter(state.currentChapterIndex - 1);
    }
  }

  /// 切换菜单显示
  void toggleMenu() {
    state = state.copyWith(showMenu: !state.showMenu);
  }

  /// 隐藏菜单
  void hideMenu() {
    if (state.showMenu) {
      state = state.copyWith(showMenu: false);
    }
  }

  /// 保存阅读进度（对应原项目 ReadBook.saveRead / saveProgress）
  Future<void> _saveProgress() async {
    if (state.book == null) return;

    try {
      // 更新书籍的阅读进度
      final updatedBook = state.book!.copyWith(
        durChapterIndex: state.currentChapterIndex,
        durChapterTime: DateTime.now().millisecondsSinceEpoch,
      );

      await _books.update(updatedBook);

      // 更新状态中的书籍对象
      state = state.copyWith(book: updatedBook);
    } catch (e) {
      debugPrint('保存阅读进度失败: $e');
    }
  }

  // ==================== 以下功能已在 ReadBook 模型中实现 ====================
  // - 朗读功能（ReadAloud）- 见 read_book.dart 中的 TTS 相关方法
  // - 搜索功能（SearchContent）- 见 search_content_activity.dart
  // - 换源功能（ChangeSource）- 见 change_source_activity.dart
  // - 书签管理（Bookmark）- 见 bookmark_dao.dart
  // - 笔记管理（Note）- 见 note_dao.dart
  // - 进度同步（WebDav）- 见 webdav_service.dart
  // - 本地书籍更新检测 - 见 local_book_utils.dart
  // - 图片加载（ImageProvider）- 见 image_provider.dart
  // - 替换规则应用（ReplaceRule）- 见 replace_rule_dao.dart
}


