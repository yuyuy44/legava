import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/models/read_book.dart';
import 'package:legado_flutter/ui/book/manga/read_manga_view_model.dart'
    as manga_vm;
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/data/entities/book_chapter.dart';
import 'package:legado_flutter/data/entities/book_source.dart';
import 'package:legado_flutter/constants/book_type.dart';
import 'package:legado_flutter/data/dao/book_dao.dart';
import 'package:legado_flutter/data/dao/book_chapter_dao.dart';
import 'package:legado_flutter/data/dao/book_source_dao.dart';
import 'package:legado_flutter/models/web_book/web_book.dart';
import 'package:legado_flutter/models/local_book/local_book.dart';
import 'package:legado_flutter/helpers/book/book_help.dart';
import 'package:legado_flutter/constants/app_log.dart'; // AppLog
import 'package:legado_flutter/constants/event_bus.dart'; // postEvent
import 'package:legado_flutter/models/book_cover.dart'; // BookCover

/// 书籍详情状态
class BookInfoState {
  final Book? book;
  final List<BookChapter> chapterList;
  final BookSource? bookSource;
  final bool isLoading;
  final bool inBookshelf;
  final String? error;
  final String? groupName; // 当前分组名称（对应原项目 upGroup 中的 groupNames）

  const BookInfoState({
    this.book,
    this.chapterList = const [],
    this.bookSource,
    this.isLoading = false,
    this.inBookshelf = false,
    this.error,
    this.groupName,
  });

  BookInfoState copyWith({
    Book? book,
    List<BookChapter>? chapterList,
    BookSource? bookSource,
    bool? isLoading,
    bool? inBookshelf,
    String? error,
    String? groupName,
  }) {
    return BookInfoState(
      book: book ?? this.book,
      chapterList: chapterList ?? this.chapterList,
      bookSource: bookSource ?? this.bookSource,
      isLoading: isLoading ?? this.isLoading,
      inBookshelf: inBookshelf ?? this.inBookshelf,
      error: error,
      groupName: groupName ?? this.groupName,
    );
  }
}

/// 书籍详情 Notifier（对应原 Android 项目的 BookInfoViewModel）
class BookInfoViewModel extends StateNotifier<BookInfoState> {
  final Ref _ref;
  late final BookDao _bookDao;
  late final BookChapterDao _chapterDao;
  late final BookSourceDao _sourceDao;

  BookInfoViewModel(this._ref) : super(const BookInfoState()) {
    _bookDao = appDb.bookDao;
    _chapterDao = appDb.bookChapterDao;
    _sourceDao = appDb.bookSourceDao;
  }

  /// 初始化数据（根据 bookUrl、name、author 加载书籍）
  Future<void> initData({String? bookUrl, String? name, String? author}) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      // 1. 尝试通过 name + author 查找
      if (name != null &&
          author != null &&
          name.isNotEmpty &&
          author.isNotEmpty) {
        final book = await _bookDao.getBookByNameAuthor(name, author);
        if (book != null) {
          await _loadBook(book);
          return;
        }
      }

      // 2. 尝试通过 bookUrl 查找
      if (bookUrl != null && bookUrl.isNotEmpty) {
        final book = await _bookDao.getBook(bookUrl);
        if (book != null) {
          await _loadBook(book);
          return;
        }

        // 从 SearchBookDao 查找并转换为 Book（对应原项目 Line 69-73）
        final searchBook = await appDb.searchBookDao.getSearchBook(bookUrl);
        if (searchBook != null) {
          await _loadBook(searchBook.toBook());
          return;
        }
      }

      // 3. 未找到书籍
      state = state.copyWith(isLoading: false, error: '未找到书籍');
      AppLog().put(
        'BookInfo: 未找到书籍 - bookUrl: $bookUrl, name: $name, author: $author',
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '加载书籍失败: $e');
      AppLog().put('BookInfo: 加载书籍异常', error: e);
    }
  }

  /// 加载书籍信息
  Future<void> _loadBook(Book book) async {
    try {
      // 检查是否在书架上
      final inBookshelf = !book.isNotShelf;

      // 获取书源
      BookSource? bookSource;
      if (!book.isLocal) {
        bookSource = await _sourceDao.getBookSource(book.origin);
      }

      state = state.copyWith(
        book: book,
        bookSource: bookSource,
        inBookshelf: inBookshelf,
        isLoading: false,
      );

      // 加载封面（如果需要）
      await _upCoverByRule(book);

      // 加载章节列表
      if (book.tocUrl.isEmpty && !book.isLocal) {
        // 在线书籍且没有目录 URL，需要加载书籍信息
        await loadBookInfo(book, runPreUpdateJs: inBookshelf);
      } else {
        // 已有目录 URL 或本地书籍，直接加载章节
        final chapterList = await _chapterDao.getChapterList(book.bookUrl);
        if (chapterList.isNotEmpty) {
          state = state.copyWith(chapterList: chapterList);
        } else {
          await loadChapter(book);
        }
      }
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '加载书籍信息失败: $e');
      AppLog().put('BookInfo: 加载书籍信息异常', error: e);
    }
  }

  /// 更新封面（如果为空则搜索封面）
  Future<void> _upCoverByRule(Book book) async {
    // 封面搜索功能（对应原项目 Line 148-162）
    if ((book.coverUrl?.isEmpty ?? true) &&
        (book.customCoverUrl?.isEmpty ?? true)) {
      try {
        // 搜索封面（对应原项目 BookCover.searchCover）
        final coverUrl = await BookCover.searchCover(book);
        if (coverUrl != null && coverUrl.isNotEmpty) {
          book.customCoverUrl = coverUrl;
          state = state.copyWith(book: book);
          if (state.inBookshelf) {
            await saveBook(book);
          }
        }
      } catch (e) {
        AppLog().put('BookInfoViewModel._upCoverByRule - 封面搜索失败', error: e);
      }
    }
  }

  /// 刷新书籍（重新获取书籍信息和目录）
  Future<void> refreshBook(Book book) async {
    state = state.copyWith(isLoading: true);

    try {
      if (book.isLocal) {
        // 本地书籍：重置 tocUrl
        book.tocUrl = '';

        // WebDAV 同步（对应原项目 Line 180-194）
        // 依赖：AppWebDav.defaultBookWebDav（需要在 AppWebDav 中添加此字段）
        // 实现步骤：
        // 1. 在 AppWebDav 中添加 defaultBookWebDav getter
        // 2. 从 AppConfig 读取 WebDAV 配置并初始化
        // 3. 调用 bookWebDav.getRemoteBook() 检查远程版本
        // 4. 如果远程版本更新，下载并更新 bookUrl
        // 当前跳过：WebDAV 功能为可选增强功能
      } else {
        // 在线书籍：更新书源名称
        final bs = state.bookSource;
        if (bs != null && book.originName != bs.bookSourceName) {
          book.originName = bs.bookSourceName;
        }
      }

      // 重新加载书籍信息
      await loadBookInfo(book, canReName: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '刷新书籍失败: $e');
      AppLog().put('BookInfo: 刷新书籍异常', error: e);
    }
  }

  /// 加载书籍详细信息（简介、作者等）
  Future<void> loadBookInfo(
    Book book, {
    bool canReName = true,
    bool runPreUpdateJs = true,
  }) async {
    try {
      if (book.isLocal) {
        // 本地书籍：从文件读取信息（对应原项目 Line 219）
        await LocalBookUtils.upBookInfo(book);
        state = state.copyWith(book: book);
        await loadChapter(book);
      } else {
        // 在线书籍：从书源获取信息
        final bookSource = state.bookSource;
        if (bookSource == null) {
          state = state.copyWith(chapterList: [], error: '没有书源');
          return;
        }

        final updatedBook = await WebBook.getBookInfoAwait(
          bookSource,
          book,
          canReName: canReName,
        );

        // 检查是否有同名书籍在书架上
        if (!state.inBookshelf) {
          final dbBook = await _bookDao.getBookByNameAuthor(
            updatedBook.name,
            updatedBook.author,
          );
          if (dbBook != null &&
              !dbBook.isNotShelf &&
              dbBook.origin == updatedBook.origin) {
            // 合并数据（对应原项目 updateTo）
            dbBook.coverUrl = updatedBook.coverUrl;
            dbBook.intro = updatedBook.intro;
            dbBook.wordCount = updatedBook.wordCount;
            dbBook.latestChapterTitle = updatedBook.latestChapterTitle;
            dbBook.lastCheckTime = updatedBook.lastCheckTime;
            state = state.copyWith(inBookshelf: true);
          }
        }

        state = state.copyWith(book: updatedBook);

        // 如果在书架上，保存更新
        if (state.inBookshelf) {
          await updatedBook.save();
        }

        // 加载章节（对应原项目 Line 253-259）
        if (updatedBook.isWebFile) {
          // WebFile 是在线文件类型，使用与普通在线书籍相同的加载逻辑
          await loadChapter(updatedBook, runPreUpdateJs: runPreUpdateJs);
        } else {
          await loadChapter(updatedBook, runPreUpdateJs: runPreUpdateJs);
        }
      }
    } catch (e) {
      state = state.copyWith(error: '获取书籍信息失败: $e');
      AppLog().put('BookInfo: 获取书籍信息异常', error: e);
    }
  }

  /// 加载章节列表
  Future<void> loadChapter(Book book, {bool runPreUpdateJs = true}) async {
    try {
      if (book.isLocal) {
        // 本地书籍：解析文件获取章节
        final chapterList = await LocalBookUtils.getChapterList(book);
        await _bookDao.updateBook(book: book);
        await _chapterDao.deleteByBook(book.bookUrl);
        // 使用批量插入方法
        await _chapterDao.insertChapter(chaptersList: chapterList);

        // 通知 ReadBook 章节列表已更新（对应原项目 Line 289）
        // 注意：需要在 Activity 层通过 ref.read(readBookProvider.notifier) 调用
        // 实现示例：
        // if (ref.read(readBookProvider).book?.bookUrl == book.bookUrl) {
        //   ref.read(readBookProvider.notifier).upToc();
        // }
        // 当前跳过：ReadBook 集成需要在 UI 层实现

        state = state.copyWith(book: book, chapterList: chapterList);
      } else {
        // 在线书籍：从书源获取章节
        final bookSource = state.bookSource;
        if (bookSource == null) {
          state = state.copyWith(chapterList: [], error: '没有书源');
          return;
        }

        final oldBook = book.copyWith();
        final chapterList = await WebBook.getChapterListAwait(
          bookSource,
          book,
          runPreJs: runPreUpdateJs,
        );

        // 如果在书架上，保存章节
        if (state.inBookshelf) {
          await _bookDao.deleteBook(book: oldBook);
          await _bookDao.insertBook(book: book);

          // 如果 bookUrl 改变，更新缓存文件夹
          if (oldBook.bookUrl != book.bookUrl) {
            await BookHelp.updateCacheFolder(oldBook, book);
          }

          await _chapterDao.deleteByBook(oldBook.bookUrl);
          // 使用批量插入方法
          await _chapterDao.insertChapter(chaptersList: chapterList);

          // 通知 ReadBook 章节列表已更新（对应原项目）
          // 注意：需要在 Activity 层通过 ref.read(readBookProvider.notifier) 调用
          // 当前跳过：ReadBook 集成需要在 UI 层实现
        }

        state = state.copyWith(book: book, chapterList: chapterList);
      }
    } catch (e) {
      state = state.copyWith(chapterList: [], error: '获取目录失败: $e');
      AppLog().put('BookInfo: 获取目录异常', error: e);
    }
  }

  /// 刷新目录（更新章节列表）
  Future<void> refreshToc() async {
    final book = state.book;
    if (book == null) return;

    state = state.copyWith(isLoading: true, error: null);

    try {
      if (book.isLocal) {
        // 本地书籍：重新解析章节（对应原项目 Line 339）
        await LocalBookUtils.upBookInfo(book);
        final chapterList = await LocalBookUtils.getChapterList(book);

        await _bookDao.updateBook(book: book);
        await _chapterDao.deleteByBook(book.bookUrl);
        // 使用批量插入方法
        await _chapterDao.insertChapter(chaptersList: chapterList);

        // 通知 ReadBook 章节列表已更新（对应原项目）
        // 注意：需要在 Activity 层通过 ref.read(readBookProvider.notifier) 调用
        // 当前跳过：ReadBook 集成需要在 UI 层实现

        state = state.copyWith(
          isLoading: false,
          book: book,
          chapterList: chapterList,
        );
      } else {
        // 在线书籍：从书源重新获取章节
        final bookSource = state.bookSource;
        if (bookSource == null) {
          state = state.copyWith(
            isLoading: false,
            chapterList: [],
            error: '没有书源',
          );
          return;
        }

        final oldBook = book.copyWith();
        final chapterList = await WebBook.getChapterListAwait(
          bookSource,
          book,
          runPreJs: true,
        );

        // 如果在书架上，保存更新
        if (state.inBookshelf) {
          await _bookDao.deleteBook(book: oldBook);
          await _bookDao.insertBook(book: book);

          // 如果 bookUrl 改变，更新缓存文件夹
          if (oldBook.bookUrl != book.bookUrl) {
            await BookHelp.updateCacheFolder(oldBook, book);
          }

          await _chapterDao.deleteByBook(oldBook.bookUrl);
          // 使用批量插入方法
          await _chapterDao.insertChapter(chaptersList: chapterList);

          // 通知 ReadBook 章节列表已更新（对应原项目）
          // 注意：需要在 Activity 层通过 ref.read(readBookProvider.notifier) 调用
          // 当前跳过：ReadBook 集成需要在 UI 层实现
        }

        state = state.copyWith(
          isLoading: false,
          book: book,
          chapterList: chapterList,
        );
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        chapterList: [],
        error: '刷新目录失败: $e',
      );
      AppLog().put('BookInfo: 刷新目录异常', error: e);
    }
  }

  /// 保存到书架
  Future<void> addToBookshelf() async {
    final book = state.book;
    if (book == null) return;

    try {
      // 移除"不在书架"标记
      book.removeType([BookType.notShelf]);

      // 设置排序
      if (book.order == 0) {
        final minOrder = await _bookDao.minOrder;
        book.order = minOrder - 1;
      }

      // 合并阅读进度
      final dbBook = await _bookDao.getBookByNameAuthor(book.name, book.author);
      if (dbBook != null) {
        book.durChapterIndex = dbBook.durChapterIndex;
        book.durChapterPos = dbBook.durChapterPos;
        book.durChapterTitle = dbBook.durChapterTitle;
      }

      // 保存书籍和章节
      await book.save();
      if (state.chapterList.isNotEmpty) {
        // 使用批量插入方法
        await _chapterDao.insertChapter(chaptersList: state.chapterList);
      }

      state = state.copyWith(inBookshelf: true);
    } catch (e) {
      state = state.copyWith(error: '添加到书架失败: $e');
      AppLog().put('BookInfo: 添加到书架异常', error: e);
    }
  }

  /// 删除书籍
  Future<void> deleteBook({bool deleteOriginal = false}) async {
    final book = state.book;
    if (book == null) return;

    try {
      await appDb.bookDao.deleteBook(book: book);
      await appDb.bookChapterDao.deleteByBook(book.bookUrl);
      if (book.isLocal) {
        await BookHelp.clearCacheByBook(book);
        await LocalBookUtils.deleteBook(book, deleteFile: true);
      }
      postEvent(EventBus.upBookShelf, book.bookUrl);
      state = state.copyWith(book: null, chapterList: [], inBookshelf: false);
    } catch (e) {
      state = state.copyWith(error: '删除书籍失败: $e');
      AppLog().put('BookInfo: 删除书籍异常', error: e);
    }
  }

  /// 置顶书籍
  Future<void> topBook() async {
    final book = state.book;
    if (book == null) return;

    try {
      final minOrder = await _bookDao.minOrder;
      book.order = minOrder - 1;
      book.durChapterTime = DateTime.now().millisecondsSinceEpoch;
      await _bookDao.updateBook(book: book);
      state = state.copyWith(book: book);
    } catch (e) {
      state = state.copyWith(error: '置顶失败: $e');
      AppLog().put('BookInfo: 置顶异常', error: e);
    }
  }

  /// 清除缓存
  Future<void> clearCache() async {
    final book = state.book;
    if (book == null) return;

    try {
      await BookHelp.clearCache();

      // 清除 ReadBook / ReadManga 内存章节缓存（对应原项目 Line 498-501）
      if (_ref.read(readBookProvider).book?.bookUrl == book.bookUrl) {
        _ref.read(readBookProvider.notifier).clearTextChapter();
      }
      if (_ref.read(manga_vm.readMangaProvider).book?.bookUrl == book.bookUrl) {
        _ref.read(manga_vm.readMangaProvider.notifier).clearMangaChapter();
      }
    } catch (e) {
      state = state.copyWith(error: '清理缓存失败: $e');
      AppLog().put('BookInfo: 清理缓存异常', error: e);
    }
  }

  /// 保存书籍
  Future<void> saveBook(Book book) async {
    try {
      if (book.order == 0) {
        final minOrder = await _bookDao.minOrder;
        book.order = minOrder - 1;
      }

      // 合并阅读进度
      final dbBook = await _bookDao.getBookByNameAuthor(book.name, book.author);
      if (dbBook != null) {
        book.durChapterIndex = dbBook.durChapterIndex;
        book.durChapterPos = dbBook.durChapterPos;
        book.durChapterTitle = dbBook.durChapterTitle;
      }

      await book.save();
      state = state.copyWith(book: book);
    } catch (e) {
      state = state.copyWith(error: '保存书籍失败: $e');
      AppLog().put('BookInfo: 保存书籍异常', error: e);
    }
  }

  /// 换源
  Future<void> changeToSource(
    BookSource newSource,
    Book newBook,
    List<BookChapter> newToc,
  ) async {
    try {
      final book = state.book;
      if (book == null) return;

      // 迁移数据
      book.migrateTo(newBook, newToc);

      if (state.inBookshelf) {
        // 移除更新错误标记
        book.removeType([BookType.updateError]);

        // 删除旧书籍，插入新书籍
        await book.delete();
        await _bookDao.insertBook(book: book);
        // 使用批量插入方法
        await _chapterDao.insertChapter(chaptersList: newToc);
      }

      state = state.copyWith(
        book: book,
        bookSource: newSource,
        chapterList: newToc,
      );

      // 发送事件总线通知（对应原项目 Line 563）
      postEvent(EventBus.sourceChanged, book.bookUrl);
    } catch (e) {
      state = state.copyWith(error: '换源失败: $e');
      AppLog().put('BookInfo: 换源异常', error: e);
    }
  }

  /// 更新编辑后的书籍
  Future<void> upEditBook() async {
    final book = state.book;
    if (book == null) return;

    try {
      final updatedBook = await _bookDao.getBook(book.bookUrl);
      if (updatedBook != null) {
        state = state.copyWith(book: updatedBook);
      }
    } catch (e) {
      state = state.copyWith(error: '更新书籍失败: $e');
      AppLog().put('BookInfo: 更新书籍异常', error: e);
    }
  }

  /// 加载分组名称（对应原项目 BookInfoViewModel.loadGroup Line 265-271）
  Future<void> loadGroup(int groupId) async {
    try {
      final groupNames = await appDb.bookGroupDao.getGroupNames(groupId);
      state = state.copyWith(groupName: groupNames.join(','));
    } catch (e) {
      AppLog().put('BookInfo: 加载分组名称异常', error: e);
    }
  }

  /// 更新封面（对应原项目 Line 147-151）
  Future<void> updateCover(String coverUrl) async {
    final book = state.book;
    if (book == null) return;

    try {
      // 更新书籍封面
      final updatedBook = book.copyWith(customCoverUrl: coverUrl);
      await _bookDao.updateBook(book: updatedBook);

      // 更新状态
      state = state.copyWith(book: updatedBook);
    } catch (e) {
      state = state.copyWith(error: '更新封面失败: $e');
      AppLog().put('BookInfo: 更新封面异常', error: e);
    }
  }
}

/// BookInfo Provider
final bookInfoProvider =
    StateNotifierProvider<BookInfoViewModel, BookInfoState>((ref) {
      return BookInfoViewModel(ref);
    });
