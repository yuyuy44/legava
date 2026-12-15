/// 书籍仓储 - 封装 Book 聚合（书籍 + 章节）的数据访问与领域行为
///
/// ## 为什么需要这一层（而非 UI 直接用 DAO）
///
/// 书架相关 UI 中存在大量**重复的组合写操作**，例如：
///
/// ```dart
/// await appDb.bookDao.insertBook(book: book);
/// await appDb.bookChapterDao.insertChapter(chaptersList: toc);
/// ```
///
/// 以及 `:
/// ```dart
/// await appDb.bookDao.deleteBook(book: book);
/// await appDb.bookChapterDao.deleteByBook(book.bookUrl);
/// ```
///
/// 这类「跨表、必须一起成功」的序列在 bookshelf / main / import 多处各写一遍，
/// 一旦漏掉第二步（级联删章节）就会留下孤儿章节数据。本 Repository 将其收敛为
/// [addToShelf] / [removeFromShelf] 等原子方法。
///
/// 异常约定：不吞异常，交由调用方（ViewModel）转成用户可见文案。
library;

import '../entities/bookshelf_book.dart';

import 'dart:async';

import 'package:legava/data/app_database.dart';
import 'package:legava/data/dao/book_chapter_dao.dart';
import 'package:legava/data/dao/book_dao.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/helpers/source/source_call_back.dart';

/// 书籍仓储
class BookRepository {
  BookRepository({BookDao? bookDao, BookChapterDao? chapterDao})
    : _books = bookDao ?? appDb.bookDao,
      _chapters = chapterDao ?? appDb.bookChapterDao;

  final BookDao _books;
  final BookChapterDao _chapters;

  // ==================== 书籍查询 ====================

  /// 监听全部书籍
  Stream<List<Book>> watchAll() => _books.flowAll();

  /// 监听书架精简列表（UI 只展示封面/进度等字段）
  Stream<List<BookshelfBook>> watchBookshelfBooks() =>
      _books.flowBookshelfBooks();

  /// 一次性读取书架精简列表
  Future<List<BookshelfBook>> getBookshelfBooks() => _books.getBookshelfBooks();

  /// 监听指定分组的书籍（完整实体，供需要复杂字段的业务使用）
  Stream<List<Book>> watchByGroup(int groupId) => _books.flowByGroup(groupId);

  /// 监听关键字搜索结果
  Stream<List<Book>> watchSearch(String keyword) => _books.flowSearch(keyword);

  /// 监听网络书（不含本地书）
  Stream<List<Book>> watchRoot() => _books.flowRoot();

  /// 监听本地书籍
  Stream<List<Book>> watchLocal() => _books.flowLocal();

  /// 监听有声书
  Stream<List<Book>> watchAudio() => _books.flowAudio();

  /// 监听更新失败的书
  Stream<List<Book>> watchUpdateError() => _books.flowUpdateError();

  /// 全部书籍（一次性）
  Future<List<Book>> all() => _books.all;

  /// 按 bookUrl 查询
  Future<Book?> findByUrl(String bookUrl) => _books.getBook(bookUrl);

  /// 按 书名 + 作者 查询
  Future<Book?> findByNameAuthor(String name, String author) =>
      _books.getBookByNameAuthor(name, author);

  /// 是否已存在同名同作者的书籍
  Future<bool> existsByNameAuthor(String name, String author) =>
      _books.hasByNameAuthor(name, author);

  /// bookUrl 是否已存在
  Future<bool> existsByUrl(String bookUrl) => _books.has(bookUrl);

  /// 是否已有同名文件（本地书去重）
  Future<bool> existsByFileName(String fileName) => _books.hasFile(fileName);

  /// 批量按 bookUrl 查询
  Future<List<Book>> findByUrls(List<String> bookUrls) =>
      _books.getBooksByBookUrls(bookUrls);

  /// 按分组查询（一次性）
  Future<List<Book>> getByGroup(int group) => _books.getByGroup(group);

  /// 批量按书名查询
  Future<List<Book>> findByNames(List<String> names) =>
      _books.findByName(names);

  /// 按文件名查询本地书
  Future<Book?> findByFileName(String fileName) =>
      _books.getBookByFileName(fileName);

  /// 按 书名 + 书源 查询
  Future<Book?> findByNameAndOrigin(String name, String origin) =>
      _books.getBookByOrigin(name, origin);

  /// 最近阅读的书
  Future<Book?> lastRead() => _books.getLastReadBook();

  /// 有更新的书籍列表
  Future<List<Book>> hasUpdateBooks() => _books.getHasUpdateBooks();

  /// 全部 bookUrl
  Future<List<String>> allBookUrls() => _books.getAllBookUrls();

  /// 书籍总数
  Future<int> count() => _books.getAllBookCount();

  /// 未分组书籍数
  Future<int> noGroupCount() => _books.getNoGroupSize();

  /// 当前最小排序值
  Future<int> get minOrder => _books.minOrder;

  /// 当前最大排序值
  Future<int> get maxOrder => _books.maxOrder;

  // ==================== 章节查询 ====================

  /// 某书的全部章节
  Future<List<BookChapter>> chapterList(String bookUrl) =>
      _chapters.getChapterList(bookUrl);

  /// 按序号取章节
  Future<BookChapter?> chapterByIndex(String bookUrl, int index) =>
      _chapters.getChapterByIndex(bookUrl, index);

  /// 按标题取章节
  Future<BookChapter?> chapterByTitle(String bookUrl, String title) =>
      _chapters.getChapterByTitle(bookUrl, title);

  /// 章节总数
  Future<int> chapterCount(String bookUrl) =>
      _chapters.getChapterCount(bookUrl);

  /// 章节内搜索
  Future<List<BookChapter>> searchChapters(String bookUrl, String key) =>
      _chapters.search(bookUrl, key);

  /// 章节内搜索（限定范围）
  Future<List<BookChapter>> searchChaptersWithRange(
    String bookUrl,
    String key,
    int start,
    int end,
  ) => _chapters.searchWithRange(bookUrl, key, start, end);

  /// 取指定范围的章节列表
  Future<List<BookChapter>> chapterListWithRange(
    String bookUrl,
    int start,
    int end,
  ) => _chapters.getChapterListWithRange(bookUrl, start, end);

  /// 直接批量写入章节（不走 upsert 校验）
  Future<void> saveChaptersDirect(List<BookChapter> chapters) =>
      _chapters.insertChaptersDirect(chapters);

  /// 更新单个章节
  Future<int> updateChapter(BookChapter chapter) =>
      _chapters.updateChapter(chapter);

  /// 更新章节字数
  Future<void> updateChapterWordCount(
    String bookUrl,
    String url,
    String wordCount,
  ) => _chapters.upWordCount(bookUrl, url, wordCount);

  // ==================== 基础写入 ====================

  /// 新增书籍
  Future<void> insert(Book book) => _books.insertBook(book: book);

  /// 新增书籍（不走 upsert 校验，直接写）
  Future<void> insertDirect(Book book) => _books.insertBookDirect(book);

  /// 更新书籍
  Future<void> update(Book book) => _books.updateBook(book: book);

  /// 批量更新书籍
  Future<void> updateAll(List<Book> books) =>
      _books.updateBook(booksList: books);

  /// 替换书籍（换源场景：保留书架中的元数据）
  Future<void> replace(Book oldBook, Book newBook) =>
      _books.replaceBook(oldBook, newBook);

  /// 更新阅读进度
  Future<void> updateProgress(String bookUrl, int pos) =>
      _books.upProgress(bookUrl, pos);

  /// 迁移书籍分组
  Future<void> moveGroup(int oldGroupId, int newGroupId) =>
      _books.upGroup(oldGroupId, newGroupId);

  /// 移除分组标记（书籍本身保留）
  Future<void> removeGroup(int group) => _books.removeGroup(group);

  /// 清理不在书架上的残留书籍
  Future<void> deleteNotOnShelf() => _books.deleteNotShelfBook();

  /// 批量写入章节
  Future<void> saveChapters(List<BookChapter> chapters) =>
      _chapters.insertChapter(chaptersList: chapters);

  // ==================== 领域行为（原子组合操作）====================
  // 以下方法对应原先散落各 ViewModel 的「多步写」序列，统一在此保证完整性。

  /// 加入书架：写入书籍（可选同时写入章节）
  ///
  /// 原先 bookshelf / import 等多处各自重复 `insertBook` + `insertChapter` 两步。
  /// 章节为空时只写书籍行为，与原逻辑一致。
  Future<void> addToShelf(Book book, {List<BookChapter>? chapters}) async {
    await insert(book);
    if (chapters != null && chapters.isNotEmpty) {
      await saveChapters(chapters);
    }
    // 书源事件监听（对应上游 ExploreShowViewModel ADD_BOOK_SHELF）
    // 放在仓储层，书籍详情/发现页/导入等所有加入书架入口都能覆盖。
    unawaited(_notifyShelfEvent(SourceCallBack.addBookShelf, book));
  }

  /// 移出书架：删除书籍并级联删除其章节
  ///
  /// drift 未定义外键约束，级联必须手动完成。此前调用方需自己记得第二步，
  /// 漏写会留下无法被 UI 访问到的孤儿章节。
  Future<void> removeFromShelf(Book book) async {
    await _books.deleteBook(book: book);
    await _chapters.deleteByBook(book.bookUrl);
    unawaited(_notifyShelfEvent(SourceCallBack.delBookShelf, book));
  }

  /// 批量移出书架：级联删除书籍与章节（均为单条 SQL，避免 N+1）
  Future<void> removeFromShelfBatch(List<Book> books) async {
    if (books.isEmpty) return;
    await _books.deleteBook(booksList: books);
    await _chapters.deleteByBooks(
      books.map((b) => b.bookUrl).toList(growable: false),
    );
    unawaited(_notifyShelfEvents(SourceCallBack.delBookShelf, books));
  }

  /// 按 book.origin 取书源后发通知（对应上游 callBackBook / callBackBooks）
  ///
  /// 事件本身是 fire-and-forget，这里不阻塞书架写操作；未启用回调的书源
  /// 由 [SourceCallBack.isEnabled] 挡掉，不会执行任何 JS。
  Future<void> _notifyShelfEvent(String event, Book book) async {
    await _notifyShelfEvents(event, [book]);
  }

  Future<void> _notifyShelfEvents(String event, List<Book> books) async {
    for (final book in books) {
      try {
        final source = await appDb.bookSourceDao.getBookSource(book.origin);
        if (!SourceCallBack.isEnabled(source)) continue;
        SourceCallBack.callBackBook(event: event, source: source, book: book);
      } catch (_) {
        // 书源不存在或查询失败：事件通知失败不影响书架操作
      }
    }
  }

  /// 整书替换：先级联清掉旧书章节，再写入新书与新章节
  ///
  /// 对应 main_view_model 中「换源后 refreshBook」的序列。
  Future<void> replaceChapters({
    required String bookUrl,
    required List<BookChapter> chapters,
  }) async {
    await _chapters.deleteByBook(bookUrl);
    if (chapters.isNotEmpty) {
      await saveChapters(chapters);
    }
  }
}
