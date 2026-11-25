import 'package:legava/generated/i18n_keys.dart';
import 'dart:async';
import 'dart:io';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:legava/constants/app_log.dart'; // AppLog
import 'package:legava/constants/app_pattern.dart';
import 'package:legava/constants/book_type.dart';
import 'package:legava/constants/event_bus.dart'; // postEvent
import 'package:legava/data/app_database.dart';
import 'package:legava/data/dao/book_chapter_dao.dart';
import 'package:legava/data/dao/book_dao.dart';
import 'package:legava/data/dao/book_source_dao.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/exceptions/no_books_dir_exception.dart';
import 'package:legava/helpers/book/book_extensions.dart';
import 'package:legava/helpers/book/book_help.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/models/analyze_rule/analyze_url.dart';
import 'package:legava/models/book_cover.dart'; // BookCover
import 'package:legava/helpers/app_webdav.dart'; // AppWebDav
import 'package:legava/view_models/local_book.dart';
import 'package:legava/view_models/read_book.dart';
import 'package:legava/view_models/read_manga.dart'; // ReadMangaNotifier, readMangaProvider
import 'package:legava/view_models/web_book.dart';
import 'package:legava/utils/app_i18n.dart'; // AppI18n
import 'package:legava/utils/archive_utils.dart';
import 'package:legava/utils/convert_extensions.dart';
import 'package:legava/utils/url_utils.dart';
part 'book_info_view_model.g.dart';

/// 书籍详情状态
class BookInfoState {
  final Book? book;
  final List<BookChapter> chapterList;
  final BookSource? bookSource;
  final bool isLoading;
  final bool isTocLoading; // 目录是否正在加载（对应原项目 chapterListData 加载状态）
  final bool inBookshelf;
  final String? error;
  final String? groupName; // 当前分组名称（对应原项目 upGroup 中的 groupNames）
  final List<WebFile> webFiles; // 可下载的在线文件列表（对应原项目 webFiles）
  final bool isWaiting; // 等待对话框显示状态（对应原项目 waitDialogData）
  final String? action; // 动作事件（对应原项目 actionLive，如 "selectBooksDir"）
  // kind 标签列表（对应原项目 upKinds，字数+类型，本地书籍额外包含文件大小）
  final List<String> kinds;

  const BookInfoState({
    this.book,
    this.chapterList = const [],
    this.bookSource,
    this.isLoading = false,
    this.isTocLoading = false,
    this.inBookshelf = false,
    this.error,
    this.groupName,
    this.webFiles = const [],
    this.isWaiting = false,
    this.action,
    this.kinds = const [],
  });

  BookInfoState copyWith({
    Book? book,
    List<BookChapter>? chapterList,
    BookSource? bookSource,
    bool? isLoading,
    bool? isTocLoading,
    bool? inBookshelf,
    String? error,
    String? groupName,
    List<WebFile>? webFiles,
    bool? isWaiting,
    String? action,
    List<String>? kinds,
    bool clearAction = false,
  }) {
    return BookInfoState(
      book: book ?? this.book,
      chapterList: chapterList ?? this.chapterList,
      bookSource: bookSource ?? this.bookSource,
      isLoading: isLoading ?? this.isLoading,
      isTocLoading: isTocLoading ?? this.isTocLoading,
      inBookshelf: inBookshelf ?? this.inBookshelf,
      error: error,
      groupName: groupName ?? this.groupName,
      webFiles: webFiles ?? this.webFiles,
      isWaiting: isWaiting ?? this.isWaiting,
      action: clearAction ? null : (action ?? this.action),
      kinds: kinds ?? this.kinds,
    );
  }
}

/// 书籍详情 Notifier（对应原 Android 项目的 BookInfoViewModel）
@Riverpod(keepAlive: true)
class BookInfoViewModel extends _$BookInfoViewModel {
  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  BookDao get _bookDao => _appDb.bookDao;
  BookChapterDao get _chapterDao => _appDb.bookChapterDao;
  BookSourceDao get _sourceDao => _appDb.bookSourceDao;

  @override
  BookInfoState build() {
    return const BookInfoState();
  }

  /// 初始化数据（根据 bookUrl、name、author 加载书籍）
  ///
  /// 对齐原项目 BookInfoViewModel.initData:
  /// - 仅当书籍来自 bookDao 时设置 inBookshelf = !book.isNotShelf
  /// - 来自 searchBookDao 的书籍不设置 inBookshelf（保持默认 false）
  Future<void> initData({String? bookUrl, String? name, String? author}) async {
    // 这个 provider 是 keepAlive 的，会把上一本书的 state 一直留着。
    // 换书时必须先清空：否则新页面第一帧渲染的是上一本的详情
    //（书名/封面/简介/章节全是别人的），用户看到的就是「点进去先闪一下上一本」；
    // 上一本的封面也会先被加载一次，新封面反而迟迟不出现。
    if (_isSameBookTarget(bookUrl: bookUrl, name: name, author: author)) {
      state = state.copyWith(isLoading: true, isTocLoading: true);
    } else {
      state = const BookInfoState(isLoading: true, isTocLoading: true);
    }

    try {
      // 1. 尝试通过 name + author 查找
      if (name != null &&
          author != null &&
          name.isNotEmpty &&
          author.isNotEmpty) {
        final book = await _bookDao.getBookByNameAuthor(name, author);
        if (book != null) {
          await _loadBook(book, inBookshelf: !book.isNotShelf);
          return;
        }
      }

      // 2. 尝试通过 bookUrl 查找
      if (bookUrl != null && bookUrl.isNotEmpty) {
        final book = await _bookDao.getBook(bookUrl);
        if (book != null) {
          await _loadBook(book, inBookshelf: !book.isNotShelf);
          return;
        }

        // 从 SearchBookDao 查找并转换为 Book（对应原项目 Line 69-73）
        // 注意：来自 searchBookDao 的书籍不设置 inBookshelf，保持 false
        final searchBook = await _appDb.searchBookDao.getSearchBook(bookUrl);
        if (searchBook != null) {
          await _loadBook(searchBook.toBook(), inBookshelf: false);
          return;
        }
      }

      // 3. fallback: 通过 name + author 从搜索记录中查找（对应原项目 Line 78-82）
      // 当 bookUrl/name/author 任一非空但前述查询均未命中时，按名称作者模糊匹配搜索记录
      // 注意：来自 searchBookDao 的书籍不设置 inBookshelf，保持 false
      if ((bookUrl != null && bookUrl.isNotEmpty) ||
          (name != null && name.isNotEmpty) ||
          (author != null && author.isNotEmpty)) {
        final searchBook = await _appDb.searchBookDao.getFirstByNameAuthor(
          name ?? '',
          author ?? '',
        );
        if (searchBook != null) {
          await _loadBook(searchBook.toBook(), inBookshelf: false);
          return;
        }
      }

      // 4. 未找到书籍
      state = state.copyWith(
        isLoading: false,
        error: AppI18n.t('book_not_found'),
      );
      AppLog().put(
        'BookInfo: 未找到书籍 - bookUrl: $bookUrl, name: $name, author: $author',
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: I18nFmt.loadBookFailed(e),
      );
      AppLog().put('BookInfo: 加载书籍异常', error: e);
    }
  }

  /// 当前 state 里的书是否就是要加载的那一本
  ///
  /// 只有「同一本书」才保留旧 state（例如从阅读页返回详情页）：
  /// - 有 bookUrl 时以它为准
  /// - 否则按书名 + 作者比对
  bool _isSameBookTarget({String? bookUrl, String? name, String? author}) {
    final current = state.book;
    if (current == null) return false;
    if (bookUrl != null && bookUrl.isNotEmpty) {
      return current.bookUrl == bookUrl;
    }
    if (name != null && name.isNotEmpty) {
      if (current.name != name) return false;
      return author == null || author.isEmpty || current.author == author;
    }
    return false;
  }

  /// 加载书籍信息
  ///
  /// 注意：章节列表加载在封面搜索之前执行，避免 searchCover + saveBook 的 drift
  /// 查询与 getChapterList 产生资源争用导致主线程永久阻塞。
  ///
  /// [inBookshelf] 是否在书架中，由调用方根据书籍来源决定:
  /// - 来自 bookDao: inBookshelf = !book.isNotShelf
  /// - 来自 searchBookDao: inBookshelf = false（对应原项目逻辑）
  Future<void> _loadBook(Book book, {required bool inBookshelf}) async {
    try {
      // 获取书源
      BookSource? bookSource;
      if (!book.isLocal) {
        bookSource = await _sourceDao.getBookSource(book.origin);
        // 关键：loadBookInfo() 从 state.bookSource 读取书源。initData 会先重置
        // 整个 state，若这里不同步写回，首轮 loadBookInfo 会因「无书源」直接
        // 返回，简介为空；刷新时 state 已有 bookSource 才正常。
        state = state.copyWith(bookSource: bookSource);
      }

      // 加载章节列表（优先加载，避免 _upCoverByRule 的 drift 查询导致 getChapterList 阻塞）
      List<BookChapter> chapterList = const [];
      var resolvedBook = book;
      // 上游只在 tocUrl 为空时 loadBookInfo；发现页跳进来的 SearchBook 可能
      // 已带 tocUrl 却没有简介，此时首屏会缺简介跳转行，刷新才出现。
      // 补一个「简介为空也要取详情」的条件，避免首屏缺内容。
      final needsBookInfo = !book.isLocal &&
          (book.tocUrl.isEmpty ||
              (book.infoHtml == null || book.infoHtml!.isEmpty) ||
              (book.getDisplayIntro()?.trim().isEmpty ?? true));
      if (needsBookInfo) {
        await loadBookInfo(book, runPreUpdateJs: inBookshelf);
        // loadBookInfo 会把解析后的新 Book 写进 state；此处必须用它覆盖原始
        // SearchBook.toBook()，否则简介/目录刚取回来又被下面的 state.copyWith
        // 写回空简介版本，只有刷新才会显示。
        final loaded = state.book;
        if (loaded != null &&
            (loaded.bookUrl == book.bookUrl ||
                (loaded.name == book.name && loaded.origin == book.origin))) {
          resolvedBook = loaded;
        }
        chapterList = state.chapterList;
      } else {
        // 已有目录 URL 或本地书籍，先从数据库加载章节
        chapterList = await _chapterDao.getChapterList(book.bookUrl);
        if (chapterList.isEmpty) {
          // 数据库无章节记录（新添加未打开的书籍），调用 loadChapter 解析获取
          await loadChapter(book);
          chapterList = state.chapterList;
        }
      }

      // 一次性设置 state（book + chapterList + isLoading:false），避免多次 state 变化触发多次 build
      // 注意: inBookshelf 不能直接用参数值覆盖, loadBookInfo 可能已将 state.inBookshelf
      // 设为 true（当搜索结果加载详情后发现书名更新且书架存在同名同源书籍时）。
      // 对齐原项目 BookInfoViewModel.upBook: 不覆盖 inBookshelf, 保留 loadBookInfo 的检测结果。
      state = state.copyWith(
        book: resolvedBook,
        bookSource: bookSource,
        inBookshelf: state.inBookshelf || inBookshelf,
        isLoading: false,
        isTocLoading: false,
        chapterList: chapterList,
      );

      // 加载 kind 标签（含本地书籍文件大小，对应原项目 upKinds）
      await _upKinds(resolvedBook);

      // 加载封面（如果需要）— 放在章节列表加载之后，避免 drift 查询资源争用
      await _upCoverByRule(resolvedBook);
    } catch (e, s) {
      state = state.copyWith(
        isLoading: false,
        error: I18nFmt.loadBookInfoFailedArg(e),
      );
      AppLog().put('BookInfo: _loadBook 异常\n$s', error: e);
    }
  }

  /// 更新 kind 标签列表（对应原项目 upKinds）
  ///
  /// 获取字数+类型列表，对本地书籍额外添加文件大小。
  /// 原项目使用 FileDoc.fromFile(book.bookUrl).size 获取大小，
  /// Flutter 端使用 dart:io File.length() 直接获取本地文件大小。
  Future<void> _upKinds(Book book) async {
    try {
      var kinds = book.getKindList();
      if (book.isLocal) {
        final file = File(book.bookUrl);
        if (await file.exists()) {
          final size = await file.length();
          if (size > 0) {
            kinds = List.of(kinds);
            kinds.add(ConvertUtils.formatFileSize(size));
          }
        }
      }
      state = state.copyWith(kinds: kinds);
    } catch (e) {
      // 文件大小获取失败时回退到基础 kind 列表
      state = state.copyWith(kinds: book.getKindList());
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
  ///
  /// 对齐原项目 BookInfoViewModel.refreshBook:
  /// - executeLazy 中处理 WebDAV/originName 逻辑
  /// - onFinally 中调用 loadBookInfo(book, false)
  /// - 原项目不管理 isLoading（由 Activity 的 upLoading 控制）
  /// Flutter 中通过 finally 确保 isLoading 被重置，避免 loadBookInfo 成功但
  /// loadChapter 内部失败时 isLoading 残留为 true。
  Future<void> refreshBook(Book book) async {
    state = state.copyWith(isLoading: true);

    try {
      if (book.isLocal) {
        // 本地书籍：重置 tocUrl
        book.tocUrl = '';

        final remoteUrl = book.getRemoteUrl();
        if (remoteUrl != null && remoteUrl.isNotEmpty) {
          final webDav = AppWebDav().defaultBookWebDav;
          if (webDav == null) {
            throw StateError(AppI18n.t('webdav_not_configured'));
          }
          final remote = await webDav.getRemoteBook(remoteUrl);
          if (remote == null) {
            book.origin = BookType.localTag;
          } else if (remote.lastModify > book.lastCheckTime &&
              await LocalBookUtils.downloadRemoteBook(book)) {
            book.lastCheckTime = remote.lastModify;
            await book.save();
          }
        }
      } else {
        // 在线书籍：更新书源名称
        final bs = state.bookSource;
        if (bs != null && book.originName != bs.bookSourceName) {
          book.originName = bs.bookSourceName;
        }
      }

      // 重新加载书籍信息（loadBookInfo 内部 catch 所有异常，不会抛出到此处）
      await loadBookInfo(book, canReName: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: I18nFmt.refreshBookFailedArg(e),
      );
      AppLog().put('BookInfo: 刷新书籍异常', error: e);
    } finally {
      // 确保 isLoading 被重置
      // loadBookInfo 成功返回后（即使 loadChapter 内部失败），isLoading 仍为 true
      // 使用条件检查避免覆盖 catch 块已设置的 isLoading: false
      if (state.isLoading) {
        state = state.copyWith(isLoading: false);
      }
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
          state = state.copyWith(
            chapterList: [],
            error: AppI18n.t('error_no_source'),
          );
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
          // WebFile 是在线文件类型，加载下载地址（对应原项目 loadWebFile）
          await loadWebFile(updatedBook);
        } else {
          await loadChapter(updatedBook, runPreUpdateJs: runPreUpdateJs);
        }
      }
    } catch (e) {
      // 对齐原项目: toast 使用 R.string.error_get_book_info (无参数), 错误详情仅记录到 AppLog
      state = state.copyWith(error: AppI18n.t('error_get_book_info'));
      AppLog().put('BookInfo: 获取书籍信息异常', error: e);
    }
  }

  /// 加载章节列表
  Future<void> loadChapter(Book book, {bool runPreUpdateJs = true}) async {
    state = state.copyWith(isTocLoading: true);
    try {
      if (book.isLocal) {
        // 本地书籍：解析文件获取章节
        final chapterList = await LocalBookUtils.getChapterList(book);
        await _bookDao.updateBook(book: book);
        await _chapterDao.deleteByBook(book.bookUrl);
        // 使用批量插入方法
        await _chapterDao.insertChapter(chaptersList: chapterList);

        ReadBookNotifier.instance?.onChapterListUpdated(book, loadContent: false);

        state = state.copyWith(
          book: book,
          chapterList: chapterList,
          isTocLoading: false,
        );
      } else {
        // 在线书籍：从书源获取章节
        final bookSource = state.bookSource;
        if (bookSource == null) {
          state = state.copyWith(
            chapterList: [],
            isTocLoading: false,
            error: AppI18n.t('error_no_source'),
          );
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

          ReadBookNotifier.instance?.onChapterListUpdated(
            book,
            loadContent: false,
          );
        }

        state = state.copyWith(
          book: book,
          chapterList: chapterList,
          isTocLoading: false,
        );
      }
      // 章节加载完成后更新 kind 标签（书籍信息可能已变化）
      await _upKinds(book);
    } catch (e) {
      // 对齐原项目 BookInfoViewModel.loadChapter onError:
      //   chapterListData.postValue(emptyList())
      //   AppLog.put("获取目录失败\n${it.localizedMessage}", it)
      //   context.toastOnUi(R.string.error_get_chapter_list)
      // 原项目不设置 error 状态（error 仅用于书籍加载失败的致命错误），
      // 仅 postValue 空列表 + toast 提示。UI 通过 chapterList.isEmpty 显示"目录加载失败"。
      // Flutter 中不设置 state.error，避免 error 残留导致页面状态异常。
      state = state.copyWith(chapterList: [], isTocLoading: false);
      AppLog().put('获取目录失败\n$e', error: e);
    }
  }

  /// 刷新目录（更新章节列表）
  Future<void> refreshToc() async {
    final book = state.book;
    if (book == null) return;

    state = state.copyWith(isLoading: true);

    try {
      if (book.isLocal) {
        // 本地书籍：重新解析章节（对应原项目 Line 339）
        await LocalBookUtils.upBookInfo(book);
        final chapterList = await LocalBookUtils.getChapterList(book);

        await _bookDao.updateBook(book: book);
        await _chapterDao.deleteByBook(book.bookUrl);
        // 使用批量插入方法
        await _chapterDao.insertChapter(chaptersList: chapterList);

        ReadBookNotifier.instance?.onChapterListUpdated(book, loadContent: false);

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
            error: AppI18n.t('error_no_source'),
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

          ReadBookNotifier.instance?.onChapterListUpdated(
            book,
            loadContent: false,
          );
        }

        state = state.copyWith(
          isLoading: false,
          book: book,
          chapterList: chapterList,
        );
      }
      // 刷新目录后更新 kind 标签（书籍信息可能已变化）
      await _upKinds(book);
    } catch (e) {
      // 对齐原项目 loadChapter onError: 不设置 error 状态，仅记录日志 + 空列表
      state = state.copyWith(isLoading: false, chapterList: []);
      AppLog().put('刷新目录失败\n$e', error: e);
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
      state = state.copyWith(
        error: I18nFmt.addToBookshelfFailedArg(e),
      );
      AppLog().put('BookInfo: 添加到书架异常', error: e);
    }
  }

  /// 删除书籍
  Future<void> deleteBook({
    bool deleteOriginal = false,
    bool deleteRemote = false,
  }) async {
    final book = state.book;
    if (book == null) return;

    try {
      await _appDb.bookDao.deleteBook(book: book);
      await _appDb.bookChapterDao.deleteByBook(book.bookUrl);
      if (book.isLocal) {
        await BookHelp.clearCacheByBook(book);
        await LocalBookUtils.deleteBook(book, deleteFile: deleteOriginal);
        if (deleteRemote) {
          final remoteUrl = book.getRemoteUrl();
          if (remoteUrl != null && remoteUrl.isNotEmpty) {
            try {
              await AppWebDav().deleteFile(remoteUrl);
            } catch (e) {
              AppLog().put(
                '${AppI18n.t('delete_webdav_book_file_fail')}: $e',
                error: e,
                toast: true,
              );
            }
          }
        }
      }
      postEvent(EventBus.upBookShelf, book.bookUrl);
      // 对齐原项目 delBook: 只设置 inBookshelf = false, 不清空 book
      // 原项目 delBook 调用 it.delete() 删除数据库记录, 但不清空 bookData
      // 这样在 _viewToc 取消选择后, 详情页仍能正常显示书籍信息
      state = state.copyWith(chapterList: [], inBookshelf: false);
    } catch (e) {
      state = state.copyWith(
        error: I18nFmt.deleteBookFailedArg(e),
      );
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
      state = state.copyWith(
        error: I18nFmt.topBookFailedArg(e),
      );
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
      if (ref.read(readBookProvider).book?.bookUrl == book.bookUrl) {
        ref.read(readBookProvider.notifier).clearTextChapter();
      }
      // 必须用 readMangaProvider：漫画页走自己的 _initData -> openBookFromUrl，
      // 只有这个实例上的 book 才是有效值（原先读的是另一份并行状态的 VM，
      // 其 book 恒为 null，判断永远不成立、clearMangaChapter 从不执行）。
      if (ref.read(readMangaProvider).book?.bookUrl == book.bookUrl) {
        ref.read(readMangaProvider.notifier).clearMangaChapter();
      }
    } catch (e) {
      state = state.copyWith(
        error: I18nFmt.clearCacheFailedArg(e),
      );
      AppLog().put('BookInfo: 清理缓存异常', error: e);
    }
  }

  /// 保存书籍
  ///
  /// 未加入书架的书籍（发现/搜索进来的临时书籍）保存时补上 `notShelf`，
  /// 否则一旦落库就会出现在书架里——上游 `readBook` 也是先
  /// `book.addType(BookType.notShelf)` 再 `save()`。
  Future<void> saveBook(Book book) async {
    try {
      if (!state.inBookshelf && !book.isNotShelf) {
        book.addType([BookType.notShelf]);
      }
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
      // 对齐原项目 save_book_error 格式: "保存书籍错误\n%s"
      state = state.copyWith(error: I18nFmt.saveBookError(e));
      AppLog().put('BookInfo: 保存书籍异常', error: e);
    }
  }

  /// 保存章节列表到数据库（对应原项目 BookInfoViewModel.saveChapterList Line 99-103）
  ///
  /// 在不在书架的书籍打开目录前调用，确保章节列表已落库
  Future<void> saveChapterList() async {
    final book = state.book;
    if (book == null) return;
    if (state.chapterList.isNotEmpty) {
      await _chapterDao.insertChapter(chaptersList: state.chapterList);
    }
  }

  /// 从数据库重新加载书籍信息（对应原项目 BookInfoViewModel.upBook Line 89-97）
  ///
  /// 调用场景：从阅读界面返回后，按 name+author 重新查询数据库以同步阅读进度等更新
  Future<void> upBook({String? name, String? author}) async {
    if (name == null || name.isEmpty) return;
    final book = await _bookDao.getBookByNameAuthor(name, author ?? '');
    if (book != null) {
      state = state.copyWith(book: book, inBookshelf: !book.isNotShelf);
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

      // 迁移数据（对应原项目 bookData.value?.migrateTo(book, toc)）
      // book 是旧书籍，newBook 是新书籍，migrateTo 将旧书籍数据迁移到 newBook
      await book.migrateTo(newBook, newToc);

      if (state.inBookshelf) {
        // 移除更新错误标记（对应原项目 book.removeType(BookType.updateError)）
        // 注意：原项目中 book 是新书籍参数，对应 Flutter 的 newBook
        newBook.removeType([BookType.updateError]);

        // 删除旧书籍，插入新书籍（对应原项目 bookData.value?.delete(); appDb.bookDao.insert(book)）
        await book.delete();
        await _bookDao.insertBook(book: newBook);
        // 使用批量插入方法
        await _chapterDao.insertChapter(chaptersList: newToc);
      }

      state = state.copyWith(
        book: newBook,
        bookSource: newSource,
        chapterList: newToc,
      );
      if (newBook.isWebFile) {
        await loadWebFile(newBook);
      }

      // 发送事件总线通知（对应原项目 Line 563）
      postEvent(EventBus.sourceChanged, newBook.bookUrl);
    } catch (e) {
      state = state.copyWith(
        error: I18nFmt.changeSourceFailedArg(e),
      );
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
      // 对齐原项目 update_book_fail (无参数): "更新失败"
      state = state.copyWith(error: AppI18n.t('update_book_fail'));
      AppLog().put('BookInfo: 更新书籍异常', error: e);
    }
  }

  /// 加载分组名称（对应原项目 BookInfoViewModel.loadGroup Line 265-271）
  Future<void> loadGroup(int groupId) async {
    try {
      final groupNames = await _appDb.bookGroupDao.getGroupNames(groupId);
      state = state.copyWith(groupName: groupNames.join(','));
    } catch (e) {
      AppLog().put('BookInfo: 加载分组名称异常', error: e);
    }
  }

  /// 加载 WebFile 下载地址（对应原项目 loadWebFile Line 273-292）
  ///
  /// 根据 book.downloadUrls 解析每个下载地址，生成 WebFile 列表
  Future<void> loadWebFile(Book book) async {
    try {
      final downloadUrls = book.downloadUrls;
      if (downloadUrls == null || downloadUrls.isEmpty) {
        state = state.copyWith(webFiles: []);
        return;
      }

      // 对应原项目: val fileNameNoExtension = if (book.author.isBlank()) book.name
      //   else "${book.name} 作者：${book.author}"
      final fileNameNoExtension = book.author.isEmpty
          ? book.name
          : I18nFmt.fileNameWithAuthor(book.name, book.author);

      final List<WebFile> files = [];
      for (final url in downloadUrls) {
        // 对应原项目: val analyzeUrl = AnalyzeUrl(it, source = bookSource, ...)
        final analyzeUrl = AnalyzeUrl(mUrl: url, source: state.bookSource);
        // 对应原项目: val mFileName = UrlUtil.getFileName(analyzeUrl)
        //   ?: "${fileNameNoExtension}.${analyzeUrl.type}"
        final mFileName =
            await UrlUtils.getFileName(analyzeUrl.url) ??
            '$fileNameNoExtension.${analyzeUrl.type ?? 'ext'}';
        files.add(WebFile(url: url, name: mFileName));
      }
      state = state.copyWith(webFiles: files);
    } catch (e) {
      AppLog().put('LoadWebFileError\n$e', error: e);
      state = state.copyWith(error: 'LoadWebFileError\n$e');
    }
  }

  /// 导入或下载在线文件（对应原项目 importOrDownloadWebFile Line 295-328）
  ///
  /// [webFile] 要导入/下载的在线文件
  /// [success] 成功回调（对应原项目 success: ((T) -> Unit)?）
  ///
  /// - 若文件受支持（txt epub umd pdf 等），导入为本地书籍，回调参数为 Book
  /// - 否则仅下载保存，回调参数为保存的文件路径 String
  Future<void> importOrDownloadWebFile<T>(
    WebFile webFile, {
    void Function(T)? success,
  }) async {
    final bookSource = state.bookSource;
    if (bookSource == null) return;
    final book = state.book;
    if (book == null) return;

    state = state.copyWith(isWaiting: true);
    try {
      T result;
      if (webFile.isSupported) {
        // 对应原项目: LocalBook.importFileOnLine(webFile.url, ..., bookSource)
        final localBook = await LocalBookUtils.importFileOnLine(
          webFile.url,
          book.getExportFileName(webFile.suffix),
          source: bookSource,
        );
        await _changeToLocalBook(localBook);
        result = localBook as T;
      } else {
        // 对应原项目: LocalBook.saveBookFile(webFile.url, ..., bookSource)
        final filePath = await LocalBookUtils.saveBookFileOnLine(
          webFile.url,
          book.getExportFileName(webFile.suffix),
          source: bookSource,
        );
        result = filePath as T;
      }
      if (success != null) {
        success.call(result);
      }
    } catch (e) {
      // 对应原项目: is NoBooksDirException -> actionLive.postValue("selectBooksDir")
      if (e is NoBooksDirException || e.toString().contains('没有设置书籍保存位置')) {
        state = state.copyWith(action: 'selectBooksDir');
      } else {
        AppLog().put('ImportWebFileError\n$e', error: e);
        state = state.copyWith(error: 'ImportWebFileError\n$e');
        // 对应原项目: webFiles.remove(webFile)
        final newFiles = List<WebFile>.from(state.webFiles)..remove(webFile);
        state = state.copyWith(webFiles: newFiles);
      }
    } finally {
      state = state.copyWith(isWaiting: false);
    }
  }

  /// 获取压缩包内受支持的书籍文件名列表（对应原项目 getArchiveFilesName Line 330-341）
  ///
  /// [archiveFilePath] 压缩文件本地路径
  ///
  /// 使用 [ArchiveUtils.getZipFileList] 读取压缩包内文件名，过滤出
  /// 受支持的书籍文件（[AppPattern.bookFileRegex]：txt/epub/umd/pdf/mobi/azw3/azw）。
  ///
  /// 注意：原项目通过 LibArchiveUtils 支持 zip/rar/7z 全部格式；
  /// Flutter 端 [ArchiveUtils] 当前仅支持 zip/tar/tar.gz，rar/7z 会返回空列表。
  Future<List<String>> getArchiveFilesName(String archiveFilePath) async {
    try {
      final allNames = await ArchiveUtils.getZipFileList(archiveFilePath);
      // 对应原项目: filter { AppPattern.bookFileRegex.matches(it) }
      return allNames
          .where((name) => AppPattern.bookFileRegex.hasMatch(name))
          .toList();
    } catch (e) {
      AppLog().put('getArchiveFilesName Error:\n$e', error: e);
      return [];
    }
  }

  /// 从压缩包导入指定文件名的书籍（对应原项目 importArchiveBook Line 343-363）
  ///
  /// [archiveFilePath] 压缩文件本地路径
  /// [archiveEntryName] 压缩包内目标条目名（含后缀）
  /// [success] 成功回调（参数为合并后的 [Book]）
  ///
  /// 原项目逻辑：
  /// 1. 计算 suffix = archiveEntryName.substringAfterLast(".")
  /// 2. LocalBook.importArchiveFile(archiveFileUri, getExportFileName(suffix)) { it.contains(archiveEntryName) }.first()
  /// 3. changeToLocalBook(it) -> success?.invoke(book)
  Future<void> importArchiveBook(
    String archiveFilePath,
    String archiveEntryName, {
    void Function(Book)? success,
  }) async {
    final book = state.book;
    if (book == null) return;

    state = state.copyWith(isWaiting: true);
    try {
      // 对应原项目: val suffix = archiveEntryName.substringAfterLast(".")
      final suffix = archiveEntryName.split('.').last;
      // 对应原项目: LocalBook.importArchiveFile(...) { it.contains(archiveEntryName) }.first()
      final books = await LocalBookUtils.importArchiveFile(
        archiveFilePath,
        book.getExportFileName(suffix),
        (name) => name.contains(archiveEntryName),
      );
      if (books.isEmpty) {
        throw Exception('压缩包内未找到条目: $archiveEntryName');
      }
      // 对应原项目: changeToLocalBook(it)
      final merged = await _changeToLocalBook(books.first);
      if (success != null) {
        success.call(merged);
      }
    } catch (e) {
      AppLog().put('importArchiveBook Error:\n$e', error: e);
      state = state.copyWith(error: 'importArchiveBook Error:\n$e');
    } finally {
      state = state.copyWith(isWaiting: false);
    }
  }

  /// 转换为本地书籍（对应原项目 changeToLocalBook Line 500-507）
  ///
  /// 合并在线书籍信息并加载章节
  Future<Book> _changeToLocalBook(Book localBook) async {
    // 对应原项目: LocalBook.mergeBook(localBook, bookData.value)
    final merged = await LocalBookUtils.mergeBook(localBook, state.book);
    state = state.copyWith(book: merged, inBookshelf: true);
    await loadChapter(merged);
    return merged;
  }

  /// 判断应跳转的阅读界面类型（对应原项目 BookInfoActivity.startReadActivity Line 707-725）
  ///
  /// 返回值:
  /// - "audio" → 音频播放界面（对应原项目 AudioPlayActivity）
  /// - "manga" → 漫画阅读界面（对应原项目 ReadMangaActivity）
  /// - "read"  → 文本阅读界面（对应原项目 ReadBookActivity）
  ///
  /// 注意: 原项目 startReadActivity 在 BookInfoActivity 中实现，
  /// Flutter 中实际跳转逻辑在 open_read_book.dart 的 openReadBook() 中。
  /// 此方法供 UI 层判断跳转目标使用。
  String startReadActivity(Book book) {
    if (book.isAudio) {
      return 'audio';
    }
    if (!book.isLocal && book.isImage && AppConfig.instance.showMangaUi) {
      return 'manga';
    }
    return 'read';
  }

  /// 更新封面（对应原项目 BookInfoActivity.coverChangeTo Line 735-743）
  ///
  /// 原项目逻辑：
  /// - 直接修改内存 book 对象的 customCoverUrl
  /// - 调用 showCover(book) 立即刷新封面显示
  /// - **仅在 inBookshelf 时才 saveBook 落库**，未加入书架的书籍不写入数据库
  Future<void> updateCover(String coverUrl) async {
    final book = state.book;
    if (book == null) return;

    try {
      // 直接修改原 book 对象（对应原项目 book.customCoverUrl = coverUrl）
      book.customCoverUrl = coverUrl;
      // 触发 UI 刷新（对应原项目 showCover(book)）
      state = state.copyWith(book: book);
      // 仅在书架时才落库（对应原项目 if (viewModel.inBookshelf) { viewModel.saveBook(book) }）
      if (state.inBookshelf) {
        await saveBook(book);
      }
    } catch (e) {
      state = state.copyWith(
        error: I18nFmt.updateCoverFailedArg(e),
      );
      AppLog().put('BookInfo: 更新封面异常', error: e);
    }
  }
}

/// 可下载的在线文件（对应原项目 BookInfoViewModel.WebFile Line 509-527）
///
/// 表示一个可下载的在线文件（如 EPUB、PDF 等）
class WebFile {
  /// 下载 URL
  final String url;

  /// 文件名
  final String name;

  WebFile({required this.url, required this.name});

  @override
  String toString() => name;

  /// 后缀（对应原项目 val suffix: String = UrlUtil.getSuffix(name)）
  String get suffix => UrlUtils.getSuffix(name);

  /// 是否为受支持的书籍文件 txt epub umd pdf 等
  /// （对应原项目 val isSupported: Boolean = AppPattern.bookFileRegex.matches(name)）
  bool get isSupported => AppPattern.bookFileRegex.hasMatch(name);

  /// 是否为压缩包形式的书籍文件
  /// （对应原项目 val isSupportDecompress: Boolean = AppPattern.archiveFileRegex.matches(name)）
  bool get isSupportDecompress => AppPattern.archiveFileRegex.hasMatch(name);
}
