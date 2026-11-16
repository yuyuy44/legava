import 'package:legava/generated/i18n_keys.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/constants/book_type.dart';
import 'package:legava/constants/event_bus.dart' as event_bus;
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/view_models/web_book.dart';
import 'package:legava/view_models/audio_play.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
// DAO 类型（阶段 5-A：字段初始化器改 getter 后需要显式类型）
import 'package:legava/data/dao/book_chapter_dao.dart';
import 'package:legava/data/dao/book_dao.dart';
import 'package:legava/models/debug.dart'; // Debug
part 'audio_play_view_model.g.dart';

/// 音频播放状态
class AudioPlayActivityState {
  final String title;
  final String? coverUrl;
  final bool isLoading;
  final String? error;

  /// 换源后需要跳转阅读界面的书籍 URL（对应原项目非音频分支 startActivityForBook + finish）
  /// Activity 监听此字段，非空时跳转阅读界面并关闭音频播放页
  final String? navigateToReaderBookUrl;

  const AudioPlayActivityState({
    this.title = '',
    this.coverUrl,
    this.isLoading = false,
    this.error,
    this.navigateToReaderBookUrl,
  });

  AudioPlayActivityState copyWith({
    String? title,
    String? coverUrl,
    bool? isLoading,
    String? error,
    String? navigateToReaderBookUrl,
    bool clearNavigateToReader = false,
  }) {
    return AudioPlayActivityState(
      title: title ?? this.title,
      coverUrl: coverUrl ?? this.coverUrl,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      navigateToReaderBookUrl: clearNavigateToReader
          ? null
          : (navigateToReaderBookUrl ?? this.navigateToReaderBookUrl),
    );
  }
}

/// 音频播放 Notifier（对应原项目 AudioPlayViewModel）
///
/// 改为 family：以 bookUrl 为 key，每本书一份独立实例与 state，
/// 换一本书打开播放页不会残留上一本的状态。autoDispose 使页面关闭即释放。
@Riverpod()
class AudioPlayViewModel extends _$AudioPlayViewModel {
  /// family 参数：书籍地址
  late final String _bookUrl;

  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  BookDao get _bookDao => _appDb.bookDao;
  BookChapterDao get _bookChapterDao => _appDb.bookChapterDao;

  @override
  AudioPlayActivityState build(String bookUrl) {
    _bookUrl = bookUrl;
    return const AudioPlayActivityState();
  }

  /// 初始化数据（对应原项目 initData）
  Future<void> initData({bool inBookshelf = true}) async {
    final bookUrl = _bookUrl;
    state = state.copyWith(isLoading: true);

    try {
      final book = await _bookDao.getBook(bookUrl);
      if (book == null) {
        state = state.copyWith(
          isLoading: false,
          error: AppI18n.t('book_not_exist'),
        );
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
      state = state.copyWith(
        isLoading: false,
        error: I18nFmt.initFailedArg(e),
      );
    }
  }

  /// 更新书源（对应原项目 upSource）
  Future<void> upSource() async {
    try {
      final book = AudioPlayNotifier.instance.book;
      if (book != null && book.origin.isNotEmpty) {
        final bookSource = await _appDb.bookSourceDao.getBookSource(
          book.origin,
        );
        AudioPlayNotifier.instance.setBookSource(bookSource);
      }
    } catch (e) {
      Debug.log(msg: '加载音频书源失败: $e');
    }
  }

  /// 换源（对应原项目 AudioPlayActivity.changeTo Line 215-231）
  ///
  /// 原项目 AudioPlayActivity.changeTo 中判断 book.isAudio：
  /// - 音频书籍：调用 viewModel.changeTo 进行换源（更新 AudioPlay 状态）
  /// - 非音频书籍：停止播放、迁移数据、跳转阅读界面、finish
  ///
  /// Flutter 实现：在 ViewModel 中处理数据层操作，非音频分支通过 state.navigateToReaderBookUrl
  /// 通知 Activity 跳转阅读界面并关闭音频播放页（对应原项目 startActivityForBook + finish）
  Future<void> changeTo(
    BookSource source,
    Book book,
    List<BookChapter> toc,
  ) async {
    // 对应原项目 AudioPlayActivity.changeTo: if (book.isAudio)
    if (!book.isAudio) {
      // 非音频分支（对应原项目 Line 218-229）
      // 1. 停止音频播放（对应原项目 AudioPlay.stop()）
      await AudioPlayNotifier.instance.stop();

      try {
        final oldBook = AudioPlayNotifier.instance.book;
        // 2. 迁移数据（对应原项目 AudioPlay.book?.migrateTo(book, toc)）
        if (oldBook != null) {
          await oldBook.migrateTo(book, toc);
          // 保留 notShelf 标记：migrateTo 不迁移 type 字段，未加入书架的书籍
          // 换源后仍应保持 notShelf，避免出现在书架中。
          if (oldBook.isNotShelf) {
            book.addType([BookType.notShelf]);
          }
        }
        // 3. 移除更新错误标记（对应原项目 book.removeType(BookType.updateError)）
        book.removeType([BookType.updateError]);
        // 4. 删除旧书籍（对应原项目 AudioPlay.book?.delete()）
        if (oldBook != null) {
          await _bookDao.deleteBook(book: oldBook);
        }
        // 5. 插入新书籍（对应原项目 appDb.bookDao.insert(book)）
        await _bookDao.insertBook(book: book);
        // 6. 插入章节（对应原项目隐含的章节持久化）
        await _bookChapterDao.insertChapter(chaptersList: toc);
        // 7. 通知 Activity 跳转阅读界面并关闭（对应原项目 startActivityForBook(book) + finish()）
        state = state.copyWith(navigateToReaderBookUrl: book.bookUrl);
      } catch (e) {
        state = state.copyWith(
          error: I18nFmt.changeSourceFailedArg(e),
        );
      }
      return;
    }

    // 音频分支（对应原项目 viewModel.changeTo）
    try {
      // 调用 Book.migrateTo（对应原项目 Line 97）
      final oldBook = AudioPlayNotifier.instance.book;
      if (oldBook != null) {
        book = await oldBook.migrateTo(book, toc);
        // 保留 notShelf 标记：migrateTo 不迁移 type 字段，未加入书架的书籍
        // 换源后仍应保持 notShelf，避免出现在书架中。
        if (oldBook.isNotShelf) {
          book.addType([BookType.notShelf]);
        }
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
      await _bookChapterDao.insertChapter(chaptersList: toc);

      // 更新当前章节信息（对应原项目 AudioPlay.upDurChapter()）
      await AudioPlayNotifier.instance.upDurChapter();
    } catch (e) {
      Debug.log(msg: '更新音频章节列表失败: $e');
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
      Debug.log(msg: '从书架移除失败: $e');
    }
  }

  /// 清除跳转阅读界面标记（对应原项目 finish() 后重置状态）
  void clearNavigateToReader() {
    state = state.copyWith(clearNavigateToReader: true);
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

      // 删除旧章节，插入新章节（批量插入）
      await _bookChapterDao.deleteByBook(book.bookUrl);
      await _bookChapterDao.insertChapter(chaptersList: cList);

      // 更新 AudioPlay 的章节数量（对应原项目 Line 78-79）
      final audioNotifier = AudioPlayNotifier.instance;
      final simulatedSize = book.getReadSimulating()
          ? book.simulatedTotalChapterNum()
          : cList.length;
      audioNotifier.updateChapterSize(
        chapterSize: cList.length,
        simulatedChapterSize: simulatedSize,
      );

      return true;
    } catch (e) {
      return false;
    }
  }
}
