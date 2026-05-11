import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/data/entities/book_chapter.dart';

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
/// TODO: 需要实现完整的阅读器功能
/// 包括：章节加载、内容处理、进度保存、朗读、搜索等
class ReadViewModel extends StateNotifier<ReadState> {
  ReadViewModel() : super(const ReadState());

  /// 初始化阅读配置
  Future<void> initReadConfig(String? bookUrl) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      Book? book;

      if (bookUrl == null || bookUrl.isEmpty) {
        // TODO: 需要实现 BookDao.lastReadBook
        // book = await appDb.bookDao.lastReadBook;
        state = state.copyWith(error: '请指定书籍URL', isLoading: false);
        return;
      } else {
        // 根据 URL 获取书籍
        book = await appDb.bookDao.getByUrl(bookUrl);
      }

      if (book != null) {
        // TODO: 需要实现 ReadBook.upReadBookConfig
        // ReadBook.upReadBookConfig(book);

        state = state.copyWith(
          book: book,
          currentChapterIndex: book.durChapterIndex,
          isLoading: false,
        );

        // 加载章节列表
        await _loadChapters(book);
      } else {
        state = state.copyWith(error: '未找到书籍', isLoading: false);
      }
    } catch (e) {
      state = state.copyWith(error: '初始化失败: $e', isLoading: false);
    }
  }

  /// 加载章节列表
  Future<void> _loadChapters(Book book) async {
    try {
      final chapters = await appDb.bookChapterDao.getChapterList(book.bookUrl);
      state = state.copyWith(chapters: chapters);
    } catch (e) {
      state = state.copyWith(error: '加载章节失败: $e');
    }
  }

  /// 加载当前章节内容
  Future<void> loadCurrentChapter() async {
    if (state.book == null || state.chapters.isEmpty) return;

    state = state.copyWith(isLoading: true, error: null);

    try {
      // TODO: 需要实现 ContentProcessor 内容处理
      // final content = ContentProcessor.get().getContent(state.book!, chapter);

      // TODO: 需要实现 BookContentDao
      // final bookContent = await appDb.bookContentDao.getByUrl(chapter.url);
      // final content = bookContent?.content ?? '章节内容尚未加载';
      final content = '章节内容加载功能待实现（需要 BookContentDao）';

      state = state.copyWith(content: content, isLoading: false);

      // TODO: 需要实现进度保存
      // await _saveProgress();
    } catch (e) {
      state = state.copyWith(error: '加载章节失败: $e', isLoading: false);
    }
  }

  /// 跳转到指定章节
  Future<void> jumpToChapter(int chapterIndex) async {
    if (chapterIndex < 0 || chapterIndex >= state.chapters.length) return;

    state = state.copyWith(currentChapterIndex: chapterIndex);
    await loadCurrentChapter();

    // TODO: 需要实现进度保存
    // await _saveProgress();
  }

  /// 下一章
  Future<void> nextChapter() async {
    if (state.currentChapterIndex < state.chapters.length - 1) {
      await jumpToChapter(state.currentChapterIndex + 1);
    }
  }

  /// 上一章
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

  // TODO: 需要实现以下功能
  // - 朗读功能（ReadAloud）
  // - 搜索功能（SearchContent）
  // - 换源功能（ChangeSource）
  // - 书签管理（Bookmark）
  // - 笔记管理（Note）
  // - 进度同步（WebDav）
  // - 本地书籍更新检测
  // - 图片加载（ImageProvider）
  // - 替换规则应用（ReplaceRule）
}

/// Provider
final readProvider = StateNotifierProvider<ReadViewModel, ReadState>((ref) {
  return ReadViewModel();
});
