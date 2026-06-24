import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/constants/app_log.dart';
import 'package:legado_flutter/constants/book_type.dart';
import 'package:legado_flutter/constants/event_bus.dart' as event_bus;
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/data/entities/book_chapter.dart';
import 'package:legado_flutter/data/entities/book_source.dart';
import 'package:legado_flutter/models/web_book/web_book.dart';
import 'package:legado_flutter/models/audio_play.dart';

/// 音频播放状态
class AudioPlayActivityState {
  final String title;
  final String? coverUrl;
  final bool isLoading;
  final String? error;

  const AudioPlayActivityState({
    this.title = '',
    this.coverUrl,
    this.isLoading = false,
    this.error,
  });

  AudioPlayActivityState copyWith({
    String? title,
    String? coverUrl,
    bool? isLoading,
    String? error,
  }) {
    return AudioPlayActivityState(
      title: title ?? this.title,
      coverUrl: coverUrl ?? this.coverUrl,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

/// 音频播放 Notifier（对应原项目 AudioPlayViewModel）
class AudioPlayViewModel extends StateNotifier<AudioPlayActivityState> {
  final _bookDao = appDb.bookDao;
  final _bookChapterDao = appDb.bookChapterDao;

  AudioPlayViewModel() : super(const AudioPlayActivityState());

  /// 初始化数据（对应原项目 initData）
  Future<void> initData(String bookUrl, {bool inBookshelf = true}) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final book = await _bookDao.getBook(bookUrl);
      if (book == null) {
        state = state.copyWith(isLoading: false, error: '书籍不存在');
        return;
      }

      // 调用 AudioPlay.initBook（对应原项目 Line 32）
      await AudioPlayNotifier.instance.initBook(book);

      state = state.copyWith(
        isLoading: false,
        title: book.name,
        coverUrl: book.coverUrl,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '初始化失败: $e');
    }
  }

  /// 更新书源（对应原项目 upSource）
  Future<void> upSource() async {
    try {
      final book = AudioPlayNotifier.instance.book;
      if (book != null && book.origin.isNotEmpty) {
        final bookSource = await appDb.bookSourceDao.getBookSource(book.origin);
        AudioPlayNotifier.instance.setBookSource(bookSource);
      }
    } catch (e) {
      // ignore
    }
  }

  /// 换源（对应原项目 AudioPlayViewModel.changeTo + AudioPlayActivity.changeTo）
  ///
  /// 原项目 AudioPlayActivity.changeTo 中判断 book.isAudio：
  /// - 音频书籍：调用 viewModel.changeTo 进行换源
  /// - 非音频书籍：停止播放、迁移数据、跳转阅读界面、finish
  ///
  /// Flutter 实现：非音频书籍时设置错误提示并返回（对应原项目非音频分支的简化处理）
  Future<void> changeTo(
    BookSource source,
    Book book,
    List<BookChapter> toc,
  ) async {
    // 对应原项目 AudioPlayActivity.changeTo: if (book.isAudio)
    if (!book.isAudio) {
      state = state.copyWith(error: '所选择的源不是音频源');
      return;
    }

    try {
      // 调用 Book.migrateTo（对应原项目 Line 97）
      final oldBook = AudioPlayNotifier.instance.book;
      if (oldBook != null) {
        book = await oldBook.migrateTo(book, toc);
      }

      // 移除更新错误标记（对应原项目 book.removeType(BookType.updateError)）
      book.removeType([BookType.updateError]);

      // 删除旧书籍
      if (oldBook != null) {
        await _bookDao.deleteBook(book: oldBook);
      }

      // 插入新书籍
      await _bookDao.insertBook(book: book);

      // 更新 AudioPlay
      AudioPlayNotifier.instance.setBook(book, toc);
      AudioPlayNotifier.instance.setBookSource(source);

      // 插入章节（使用批量插入）
      for (final chapter in toc) {
        await _bookChapterDao.insertChapter(chapter: chapter);
      }

      // 更新当前章节信息（对应原项目 AudioPlay.upDurChapter()）
      await AudioPlayNotifier.instance.upDurChapter();
    } catch (e) {
      // ignore
    } finally {
      // 对应原项目 onFinally { postEvent(EventBus.SOURCE_CHANGED, book.bookUrl) }
      event_bus.postEvent(event_bus.EventBus.sourceChanged, book.bookUrl);
    }
  }

  /// 从书架移除（对应原项目 removeFromBookshelf）
  Future<void> removeFromBookshelf() async {
    try {
      final book = AudioPlayNotifier.instance.book;
      if (book != null) {
        await _bookDao.deleteBook(book: book);
      }
    } catch (e) {
      // ignore
    }
  }

  /// 加载书籍信息（对应原项目 loadBookInfo）
  Future<bool> loadBookInfo(Book book) async {
    try {
      final bookSource = AudioPlayNotifier.instance.bookSource;
      if (bookSource == null) return true;

      await WebBook.getBookInfoAwait(bookSource, book);
      return true;
    } catch (e) {
      AppLog().put('详情页出错', error: e, toast: true);
      return false;
    }
  }

  /// 加载章节列表（对应原项目 loadChapterList）
  Future<bool> loadChapterList(Book book) async {
    try {
      final bookSource = AudioPlayNotifier.instance.bookSource;
      if (bookSource == null) return true;

      final oldBook = book.copyWith();
      final cList = await WebBook.getChapterListAwait(bookSource, book);

      if (cList.isEmpty) {
        return false;
      }

      // 更新书籍
      if (oldBook.bookUrl == book.bookUrl) {
        await _bookDao.updateBook(book: book);
      } else {
        // 替换书籍（先删除旧的，再插入新的）
        await _bookDao.deleteBook(book: oldBook);
        await _bookDao.insertBook(book: book);
      }

      // 删除旧章节，插入新章节
      await _bookChapterDao.deleteByBook(book.bookUrl);
      for (final chapter in cList) {
        await _bookChapterDao.insertChapter(chapter: chapter);
      }

      // 更新 AudioPlay 的章节数量（对应原项目 Line 78-79）
      final audioNotifier = AudioPlayNotifier.instance;
      final simulatedSize = book.getReadSimulating()
          ? book.simulatedTotalChapterNum()
          : cList.length;
      audioNotifier.state = audioNotifier.state.copyWith(
        chapterSize: cList.length,
        simulatedChapterSize: simulatedSize,
      );

      return true;
    } catch (e) {
      return false;
    }
  }
}

/// Provider
final audioPlayViewModelProvider =
    StateNotifierProvider<AudioPlayViewModel, AudioPlayActivityState>(
      (ref) => AudioPlayViewModel(),
    );
