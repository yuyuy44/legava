/// BookDao - 使用 Drift ORM 实现
///
/// 对应原项目的 BookDao.kt
library;

import 'package:drift/drift.dart';

import '../app_database_schema.dart';
import '../../constants/book_type.dart';
import '../entities/book.dart' as b;
import '../entities/bookshelf_book.dart';
import 'book_chapter_dao.dart';
import 'book_memo_dao.dart';

part 'book_dao.g.dart';

/// BookDao 使用 Drift 实现
// 声明 BookGroups：书架精简查询用一个子查询读 book_groups 的分组 ID 之和
//（算 hasUserGroup），并需要把它加进 readsFrom 才能在分组变化时刷新书架。
@DriftAccessor(tables: [Books, BookGroups])
class BookDao extends DatabaseAccessor<AppDatabase> with _$BookDaoMixin {
  BookDao(super.db);

  // ==================== 核心方法（已实现）====================

  /// 获取最后阅读的书籍（对应原项目 lastReadBook）
  Future<b.Book?> getLastReadBook() async {
    final row =
        await (select(books)
              ..where((t) => t.type.equals(BookType.text))
              ..orderBy([(t) => OrderingTerm.desc(t.durChapterTime)])
              ..limit(1))
            .getSingleOrNull();
    return row != null ? _mapToBook(row) : null;
  }

  ///对应原项目 BookDao.kt - Line 113 - val all:List< Book >
  Future<List<b.Book>> get all async {
    final rows = await select(books).get();
    return rows.map((row) => _mapToBook(row)).toList();
  }

  ///对应原项目 BookDao.kt - Line 104 - val noGroupSize:Int
  /// 注意：Drift 将驼峰命名转换为下划线命名，所以 groupId -> group_id
  Future<int> get noGroupSize async {
    // select count(bookUrl) from books where (SELECT sum(groupId) FROM book_groups)
    final result = await customSelect(
      'SELECT COUNT(book_url) FROM books WHERE (SELECT SUM(group_id) FROM book_groups) IS NULL OR (SELECT SUM(group_id) FROM book_groups) = 0',
      readsFrom: {books},
    ).getSingleOrNull();
    return result?.data['COUNT(book_url)'] as int? ?? 0;
  }

  /// 获取所有在线书籍（非本地书籍）
  ///对应原项目 BookDao.kt - val webBooks:List< Book >
  Future<List<b.Book>> get webBooks async {
    final rows = await customSelect(
      'SELECT * FROM books WHERE (type & 256) = 0',
      readsFrom: {books},
    ).get();
    return rows.map((row) => _mapRowToBook(row)).toList();
  }

  /// 获取所有可更新的在线书籍
  ///对应原项目 BookDao.kt - val hasUpdateBooks:List< Book >
  Future<List<b.Book>> get hasUpdateBooks async {
    final rows = await customSelect(
      'SELECT * FROM books WHERE (type & 256) = 0 AND can_update = 1',
      readsFrom: {books},
    ).get();
    return rows.map((row) => _mapRowToBook(row)).toList();
  }

  /// 获取最后阅读的文本类型书籍
  ///对应原项目 BookDao.kt - val lastReadBook:Book?
  Future<b.Book?> get lastReadBook async {
    final rows = await customSelect(
      'SELECT * FROM books WHERE (type & 8) > 0 ORDER BY dur_chapter_time DESC LIMIT 1',
      readsFrom: {books},
    ).get();
    if (rows.isEmpty) return null;
    return _mapRowToBook(rows.first);
  }

  ///对应原项目 BookDao.kt - Line 122 - val allBookUrls:List< String >
  Future<List<String>> get allBookUrls async {
    final rows = await (selectOnly(books)..addColumns([books.bookUrl])).get();
    return rows.map((row) => row.read<String>(books.bookUrl)!).toList();
  }

  ///对应原项目 BookDao.kt - Line 125 - val allBookCount:Int
  Future<int> get allBookCount async {
    // SELECT COUNT(*) FROM books
    final result = await customSelect(
      'SELECT COUNT(*) as count FROM books',
      readsFrom: {books},
    ).getSingleOrNull();
    return result?.data['count'] as int? ?? 0;
  }

  /// 书架书籍数量（对应原项目 flowShelfBookCount）
  Future<int> getShelfBookCount() async {
    final result = await customSelect(
      'SELECT COUNT(*) as count FROM books WHERE (type & ${BookType.notShelf}) = 0',
      readsFrom: {books},
    ).getSingleOrNull();
    return result?.data['count'] as int? ?? 0;
  }

  /// 在读书籍数量（对应原项目 readingCount）
  Future<int> getReadingCount() async {
    final result = await customSelect(
      'SELECT COUNT(*) as count FROM books '
      'WHERE (dur_chapter_index > 0 OR dur_chapter_pos > 0) '
      'AND (type & ${BookType.notShelf}) = 0',
      readsFrom: {books},
    ).getSingleOrNull();
    return result?.data['count'] as int? ?? 0;
  }

  /// 书架上最后阅读的书籍（对应原项目 lastReadBookOnShelf）
  Future<b.Book?> getLastReadBookOnShelf() async {
    final rows = await customSelect(
      'SELECT * FROM books WHERE (type & ${BookType.notShelf}) = 0 '
      'ORDER BY dur_chapter_time DESC LIMIT 1',
      readsFrom: {books},
    ).get();
    if (rows.isEmpty) return null;
    return _mapRowToBook(rows.first);
  }

  /// 按来源书源统计书架使用数量（对应上游 BookSourceAdapter bookshelfCounts）
  ///
  /// 返回 bookSourceUrl(origin) -> 书籍数量；排除本地书籍与临时阅读。
  Future<Map<String, int>> getBookCountByOrigin() async {
    final rows = await customSelect(
      'SELECT origin, COUNT(*) as count FROM books '
      "WHERE origin IS NOT NULL AND origin != '' AND (type & ${BookType.notShelf}) = 0 "
      'GROUP BY origin',
      readsFrom: {books},
    ).get();
    final result = <String, int>{};
    for (final row in rows) {
      final origin = row.data['origin'] as String?;
      if (origin == null || origin.isEmpty) continue;
      result[origin] = row.data['count'] as int? ?? 0;
    }
    return result;
  }

  /// 根据 URL 获取书籍（对应原项目 getBook）
  Future<b.Book?> getBook(String bookUrl) async {
    final row =
        await (select(books)
              ..where((t) => t.bookUrl.equals(bookUrl))
              ..limit(1))
            .getSingleOrNull();
    return row != null ? _mapToBook(row) : null;
  }

  /// 根据 URL 列表批量获取书籍（Flutter 优化：避免 N+1 查询）
  ///
  /// 原项目使用 Room 在 Dispatchers.IO 后台线程逐条查询，Flutter 单 isolate
  /// 模型下 N 条 await 会阻塞调用方，改用 IN 单查询。
  /// 返回的列表顺序不保证与输入一致，需要保序的调用方请自行构建 Map 查找。
  Future<List<b.Book>> getBooksByBookUrls(List<String> bookUrls) async {
    if (bookUrls.isEmpty) {
      return [];
    }
    final rows = await (select(
      books,
    )..where((t) => t.bookUrl.isIn(bookUrls))).get();
    return rows.map((row) => _mapToBook(row)).toList();
  }

  /// 插入书籍（对应原项目 insert）
  ///
  /// 支持单个插入和批量插入：
  /// - 单个插入：insertBook(book: book1)
  /// - 批量插入：insertBook(booksList: [book1, book2])
  /// - 同时传入：insertBook(book: b1, booksList: [b2, b3]) - 都执行
  Future<void> insertBook({b.Book? book, List<b.Book>? booksList}) async {
    await transaction(() async {
      if (book != null) {
        await into(books)
            .insert(_bookToCompanion(book), mode: InsertMode.insertOrReplace);
      }

      if (booksList != null && booksList.isNotEmpty) {
        await batch((b) {
          b.insertAllOnConflictUpdate(
            books,
            booksList.map((item) => _bookToCompanion(item)).toList(),
          );
        });
      }
    });
  }

  /// 直接插入单本书籍（不使用 transaction 包裹，避免死锁）
  Future<void> insertBookDirect(b.Book book) async {
    await into(books)
        .insert(_bookToCompanion(book), mode: InsertMode.insertOrReplace);
  }

  /// 直接更新单本书籍（不使用 transaction 包裹，避免死锁）
  Future<void> updateBookDirect(b.Book book) async {
    await (update(books)..where((tbl) => tbl.bookUrl.equals(book.bookUrl)))
        .write(_bookToCompanion(book));
  }

  /// 更新书籍（对应原项目 update）
  ///
  /// 支持单个更新和批量更新：
  /// - 单个更新：updateBook(book: book1)
  /// - 批量更新：updateBook(booksList: [book1, book2])
  /// - 同时传入：updateBook(book: b1, booksList: [b2, b3]) - 都执行
  Future<void> updateBook({b.Book? book, List<b.Book>? booksList}) async {
    await transaction(() async {
      if (book != null) {
        await (update(books)..where((tbl) => tbl.bookUrl.equals(book.bookUrl)))
            .write(_bookToCompanion(book));
      }

      if (booksList != null && booksList.isNotEmpty) {
        await batch((b) {
          for (final item in booksList) {
            b.update(
              books,
              _bookToCompanion(item),
              where: (tbl) => tbl.bookUrl.equals(item.bookUrl),
            );
          }
        });
      }
    });
  }

  /// 删除书籍（对应原项目 delete）
  ///
  /// 支持单个删除和批量删除：
  /// - 单个删除：deleteBook(book: book1)
  /// - 批量删除：deleteBook(booksList: [book1, book2])
  /// - 同时传入：deleteBook(book: b1, booksList: [b2, b3]) - 都执行
  ///
  /// 在事务内级联删除章节（对应原项目 Room ForeignKey CASCADE：
  /// BookChapter → Book，onDelete=CASCADE）
  Future<void> deleteBook({b.Book? book, List<b.Book>? booksList}) async {
    await transaction(() async {
      if (book != null) {
        // 级联删除章节（drift 未定义外键约束，需手动级联）
        await BookChapterDao(attachedDatabase).deleteByBook(book.bookUrl);
        // 对应上游 BookDao.delete：deleteMemo(it.bookUrl) 再 deleteRows
        await BookMemoDao(attachedDatabase).deleteByBook(book.bookUrl);
        await (delete(
          books,
        )..where((tbl) => tbl.bookUrl.equals(book.bookUrl))).go();
      }

      if (booksList != null && booksList.isNotEmpty) {
        // 级联删除章节（drift 未定义外键约束，需手动级联）
        // 一次性按 bookUrl IN (...) 删除，避免 N 次独立 SQL
        final urls = booksList
            .map((item) => item.bookUrl)
            .toList(growable: false);
        await BookChapterDao(attachedDatabase).deleteByBooks(urls);
        // 对应上游 BookDao.kt:423 的 `delete from book_memos where bookUrl in (...)`
        await BookMemoDao(attachedDatabase).deleteByBooks(urls);
        await batch((b) {
          for (final item in booksList) {
            b.delete(books, _bookToCompanion(item));
          }
        });
      }
    });
  }

  /// 替换书籍（对应原项目 replace）
  ///
  /// 上游在事务里先写新书、再迁移备忘录、最后删旧备忘录；
  /// 本端是「删旧 + 插新」，所以必须在删旧之前把备忘录迁到新 bookUrl，
  /// 否则换源会连带把用户写的书籍备忘录删掉。
  Future<void> replaceBook(b.Book oldBook, b.Book newBook) async {
    await transaction(() async {
      if (oldBook.bookUrl != newBook.bookUrl) {
        // 对应上游 copyNewerMemo：只在新记录更旧时才覆盖
        await BookMemoDao(attachedDatabase)
            .copyNewerMemo(oldBook.bookUrl, newBook.bookUrl);
      }
      await deleteBook(book: oldBook);
      await insertBook(book: newBook);
    });
  }

  // ==================== 书架查询 ====================

  /// 根据分组获取书籍流（对应原项目 flowByGroup）
  /// 书架列表专用的精简查询（对应原项目 `flowBookshelfBooks`）
  ///
  /// 只取书架真正用到的 13 个字段。整行 `BOOKS` 有 50+ 字段（含 `info_html`、
  /// `toc_url` 等大文本），书架几百本书时整行查询会带来大量无谓的传输与
  /// 反序列化开销。
  ///
  /// `has_user_group` 用「所有用户分组 ID 之和 & group」计算：分组掩码是
  /// 用 `or` 累积的，求和后做位与仍能正确判断是否命中任一用户分组。
  static const String _bookshelfBooksSelect =
      'SELECT book_url, origin, name, author, cover_url, custom_cover_url, '
      'persisted_cover_url, type, `group`, '
      '((SELECT coalesce(sum(group_id), 0) FROM book_groups WHERE group_id > 0) '
      "& `group`) != 0 AS hasUserGroup, "
      'latest_chapter_time, dur_chapter_time, last_check_count, '
      'total_chapter_num, dur_chapter_title, latest_chapter_title, '
      'dur_chapter_index, dur_chapter_pos, read_config, `order` '
      'FROM books WHERE type & ${BookType.notShelf} = 0';

  BookshelfBook _mapBookshelfBook(QueryRow row) => BookshelfBook(
    bookUrl: row.read<String>('book_url'),
    origin: row.read<String>('origin'),
    name: row.read<String>('name'),
    author: row.read<String>('author'),
    coverUrl: row.read<String?>('cover_url'),
    customCoverUrl: row.read<String?>('custom_cover_url'),
    persistedCoverUrl: row.read<String?>('persisted_cover_url'),
    durChapterTitle: row.read<String?>('dur_chapter_title'),
    latestChapterTitle: row.read<String?>('latest_chapter_title'),
    lastCheckCount: row.read<int>('last_check_count'),
    totalChapterNum: row.read<int>('total_chapter_num'),
    durChapterIndex: row.read<int>('dur_chapter_index'),
    durChapterPos: row.read<int>('dur_chapter_pos'),
    readConfigRaw: row.read<String?>('read_config'),
    type: row.read<int>('type'),
    group: row.read<int>('group'),
    hasUserGroup: row.read<int>('hasUserGroup') != 0,
    latestChapterTime: row.read<int>('latest_chapter_time'),
    durChapterTime: row.read<int>('dur_chapter_time'),
    order: row.read<int>('order'),
  );

  /// 书架列表专用的精简查询（对应原项目 `flowBookshelfBooks`）
  ///
  /// 只取书架真正用到的字段。整行 `BOOKS` 有 50+ 字段（含 `info_html`、
  /// `toc_url` 等大文本），书架几百本书时整行查询会带来大量无谓的传输与
  /// 反序列化开销。
  Stream<List<BookshelfBook>> flowBookshelfBooks() {
    return customSelect(
      _bookshelfBooksSelect,
      readsFrom: {books, bookGroups},
    ).watch().map((rows) => rows.map(_mapBookshelfBook).toList());
  }

  /// 一次性读取书架精简列表（供显式刷新使用）。
  Future<List<BookshelfBook>> getBookshelfBooks() async {
    final rows = await customSelect(
      _bookshelfBooksSelect,
      readsFrom: {books, bookGroups},
    ).get();
    return rows.map(_mapBookshelfBook).toList();
  }

  Stream<List<b.Book>> flowByGroup(int groupId) {
    // 对应原项目 BookDao.kt Line 21-34
    // 根据不同的 groupId 调用不同的流式查询
    // 注意：原项目有 .map { list -> list.filterNot { it.isNotShelf } }
    Stream<List<b.Book>> baseStream;

    switch (groupId) {
      case 0: // BookGroup.IdRoot
        baseStream = flowRoot();
        break;
      case -1: // BookGroup.IdAll
        baseStream = flowAll();
        break;
      case -2: // BookGroup.IdLocal
        baseStream = flowLocal();
        break;
      case -3: // BookGroup.IdAudio
        baseStream = flowAudio();
        break;
      case -4: // BookGroup.IdNetNone
        baseStream = flowNetNoGroup();
        break;
      case -5: // BookGroup.IdLocalNone
        baseStream = flowLocalNoGroup();
        break;
      case -6: // BookGroup.IdError
        baseStream = flowUpdateError();
        break;
      default:
        baseStream = flowByUserGroup(groupId);
    }

    // 过滤掉不在书架的书籍（对应原项目 Line 32: list.filterNot { it.isNotShelf }）
    return baseStream.map(
      (list) => list.where((book) => !book.isNotShelf).toList(),
    );
  }

  /// 根据分组获取书籍列表（一次性查询，不使用 Stream）
  /// 用于 loadBooks() 等不需要实时监听的场景，避免 Stream.first 可能的卡死问题
  Future<List<b.Book>> getByGroup(int groupId) async {
    List<b.Book> books;

    switch (groupId) {
      case 0: // BookGroup.IdRoot
        books = await _getRootBooks();
        break;
      case -1: // BookGroup.IdAll
        books = await all;
        break;
      case -2: // BookGroup.IdLocal
        books = await _getLocalBooks();
        break;
      case -3: // BookGroup.IdAudio
        books = await _getAudioBooks();
        break;
      case -4: // BookGroup.IdNetNone
        books = await _getNetNoGroupBooks();
        break;
      case -5: // BookGroup.IdLocalNone
        books = await _getLocalNoGroupBooks();
        break;
      case -6: // BookGroup.IdError
        books = await _getUpdateErrorBooks();
        break;
      default:
        books = await getBooksByGroup(groupId);
    }

    // 过滤掉不在书架的书籍
    return books.where((book) => !book.isNotShelf).toList();
  }

  /// 获取根目录书籍（一次性查询）
  Future<List<b.Book>> _getRootBooks() async {
    final rows = await customSelect(
      '''
      SELECT * FROM books 
      WHERE type & ? > 0 
      AND type & ? = 0 
      AND ((SELECT COALESCE(SUM(group_id), 0) FROM book_groups WHERE group_id > 0) & `group`) = 0 
      AND (SELECT show FROM book_groups WHERE group_id = ?) != 1
      ORDER BY dur_chapter_time DESC
      ''',
      variables: [
        Variable.withInt(BookType.text),
        Variable.withInt(BookType.local),
        Variable.withInt(-4), // BookGroup.IdNetNone
      ],
      readsFrom: {books},
    ).get();
    return rows.map((row) => _mapRowToBook(row)).toList();
  }

  /// 获取本地书籍（一次性查询）
  Future<List<b.Book>> _getLocalBooks() async {
    final rows =
        await (select(books)
              ..where(
                (t) => t.type
                    .bitwiseAnd(const Constant(BookType.local))
                    .isBiggerThanValue(0),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.durChapterTime)]))
            .get();
    return rows.map((row) => _mapToBook(row)).toList();
  }

  /// 获取音频书籍（一次性查询）
  Future<List<b.Book>> _getAudioBooks() async {
    final rows =
        await (select(books)
              ..where(
                (t) => t.type
                    .bitwiseAnd(const Constant(BookType.audio))
                    .isBiggerThanValue(0),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.durChapterTime)]))
            .get();
    return rows.map((row) => _mapToBook(row)).toList();
  }

  /// 获取未分组网络书籍（一次性查询）
  Future<List<b.Book>> _getNetNoGroupBooks() async {
    final rows = await customSelect(
      '''
      SELECT * FROM books 
      WHERE type & ? = 0 
      AND type & ? = 0 
      AND ((SELECT COALESCE(SUM(group_id), 0) FROM book_groups WHERE group_id > 0) & `group`) = 0
      ORDER BY dur_chapter_time DESC
      ''',
      variables: [
        Variable.withInt(BookType.audio),
        Variable.withInt(BookType.local),
      ],
      readsFrom: {books},
    ).get();
    return rows.map((row) => _mapRowToBook(row)).toList();
  }

  /// 获取未分组本地书籍（一次性查询）
  Future<List<b.Book>> _getLocalNoGroupBooks() async {
    final rows = await customSelect(
      '''
      SELECT * FROM books 
      WHERE type & ? > 0 
      AND ((SELECT COALESCE(SUM(group_id), 0) FROM book_groups WHERE group_id > 0) & `group`) = 0
      ORDER BY dur_chapter_time DESC
      ''',
      variables: [Variable.withInt(BookType.local)],
      readsFrom: {books},
    ).get();
    return rows.map((row) => _mapRowToBook(row)).toList();
  }

  /// 获取更新错误书籍（一次性查询）
  Future<List<b.Book>> _getUpdateErrorBooks() async {
    final rows =
        await (select(books)
              ..where(
                (t) => t.type
                    .bitwiseAnd(const Constant(BookType.updateError))
                    .isBiggerThanValue(0),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.durChapterTime)]))
            .get();
    return rows.map((row) => _mapToBook(row)).toList();
  }

  /// 获取根目录书籍流（对应原项目 flowRoot）
  ///
  /// 使用自定义 SQL 实现位运算和子查询
  /// 注意：Drift 将驼峰命名转换为下划线命名，所以 groupId -> group_id
  Stream<List<b.Book>> flowRoot() {
    // 对应原项目 BookDao.kt Line 36-44
    // select * from books where type & ${BookType.text} > 0
    // and type & ${BookType.local} = 0
    // and ((SELECT sum(groupId) FROM book_groups where groupId > 0) & `group`) = 0
    // and (select show from book_groups where groupId = ${BookGroup.IdNetNone}) != 1
    final query = customSelect(
      '''
      SELECT * FROM books 
      WHERE type & ? > 0 
      AND type & ? = 0 
      AND ((SELECT COALESCE(SUM(group_id), 0) FROM book_groups WHERE group_id > 0) & `group`) = 0 
      AND (SELECT show FROM book_groups WHERE group_id = ?) != 1
      ORDER BY dur_chapter_time DESC
      ''',
      variables: [
        Variable.withInt(BookType.text),
        Variable.withInt(BookType.local),
        Variable.withInt(-4), // BookGroup.IdNetNone
      ],
      readsFrom: {books},
    );

    return query.watch().map(
      (rows) => rows.map((row) => _mapRowToBook(row)).toList(),
    );
  }

  /// 获取所有书籍流（按阅读时间倒序）（对应原项目 flowAll）
  Stream<List<b.Book>> flowAll() {
    // 对应原项目 BookDao.kt Line 46-47
    // SELECT * FROM books order by durChapterTime desc
    return (select(books)
          ..orderBy([(t) => OrderingTerm.desc(t.durChapterTime)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToBook(row)).toList());
  }

  /// 获取音频书籍流（对应原项目 flowAudio）
  Stream<List<b.Book>> flowAudio() {
    // 对应原项目 BookDao.kt Line 49-50
    // SELECT * FROM books WHERE type & ${BookType.audio} > 0
    // 使用 Drift 原生 API: bitwiseAnd()
    return (select(books)
          ..where(
            (t) => t.type
                .bitwiseAnd(const Constant(BookType.audio))
                .isBiggerThanValue(0),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.durChapterTime)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToBook(row)).toList());
  }

  /// 获取本地书籍流（对应原项目 flowLocal）
  Stream<List<b.Book>> flowLocal() {
    // 对应原项目 BookDao.kt Line 52-53
    // SELECT * FROM books WHERE type & ${BookType.local} > 0
    // 使用 Drift 原生 API: bitwiseAnd()
    return (select(books)
          ..where(
            (t) => t.type
                .bitwiseAnd(const Constant(BookType.local))
                .isBiggerThanValue(0),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.durChapterTime)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToBook(row)).toList());
  }

  /// 获取未分组网络书籍流（对应原项目 flowNetNoGroup）
  /// 注意：Drift 将驼峰命名转换为下划线命名，所以 groupId -> group_id
  Stream<List<b.Book>> flowNetNoGroup() {
    // 对应原项目 BookDao.kt Line 55-61
    // select * from books where type & ${BookType.audio} = 0 and type & ${BookType.local} = 0
    // and ((SELECT sum(groupId) FROM book_groups where groupId > 0) & `group`) = 0
    final query = customSelect(
      '''
      SELECT * FROM books 
      WHERE type & ? = 0 
      AND type & ? = 0 
      AND ((SELECT COALESCE(SUM(group_id), 0) FROM book_groups WHERE group_id > 0) & `group`) = 0
      ORDER BY dur_chapter_time DESC
      ''',
      variables: [
        Variable.withInt(BookType.audio),
        Variable.withInt(BookType.local),
      ],
      readsFrom: {books},
    );

    return query.watch().map(
      (rows) => rows.map((row) => _mapRowToBook(row)).toList(),
    );
  }

  /// 获取未分组本地书籍流（对应原项目 flowLocalNoGroup）
  /// 注意：Drift 将驼峰命名转换为下划线命名，所以 groupId -> group_id
  Stream<List<b.Book>> flowLocalNoGroup() {
    // 对应原项目 BookDao.kt Line 63-69
    // select * from books where type & ${BookType.local} > 0
    // and ((SELECT sum(groupId) FROM book_groups where groupId > 0) & `group`) = 0
    final query = customSelect(
      '''
      SELECT * FROM books 
      WHERE type & ? > 0 
      AND ((SELECT COALESCE(SUM(group_id), 0) FROM book_groups WHERE group_id > 0) & `group`) = 0
      ORDER BY dur_chapter_time DESC
      ''',
      variables: [Variable.withInt(BookType.local)],
      readsFrom: {books},
    );

    return query.watch().map(
      (rows) => rows.map((row) => _mapRowToBook(row)).toList(),
    );
  }

  /// 根据用户分组获取书籍流（对应原项目 flowByUserGroup）
  Stream<List<b.Book>> flowByUserGroup(int group) {
    // 对应原项目 BookDao.kt Line 71-72
    // SELECT * FROM books WHERE (`group` & :group) > 0
    // 使用 Drift 原生 API: bitwiseAnd()
    return (select(books)
          ..where(
            (t) => t.group.bitwiseAnd(Constant(group)).isBiggerThanValue(0),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.durChapterTime)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToBook(row)).toList());
  }

  /// 根据名称和作者查找书籍（对应原项目 getBook(name, author)）
  ///
  /// 对应原项目 BookDao.kt Line 92-93:
  /// @Query("SELECT * FROM books WHERE name = :name and author = :author")
  /// fun getBook(name: String, author: String): Book?
  Future<b.Book?> getBookByNameAuthor(String name, String author) async {
    final row =
        await (select(books)
              ..where((t) => t.name.equals(name) & t.author.equals(author)))
            .getSingleOrNull();
    return row != null ? _mapToBook(row) : null;
  }

  /// 检查书籍是否存在（对应原项目 has(name, author)）
  ///
  /// 对应原项目 BookDao.kt Line 136-137:
  /// @Query("select exists(select 1 from books where name = :name and author = :author)")
  /// fun has(name: String, author: String): Boolean
  Future<bool> hasByNameAuthor(String name, String author) async {
    final query = customSelect(
      'SELECT EXISTS(SELECT 1 FROM books WHERE name = ? AND author = ?) as has_result',
      variables: [Variable.withString(name), Variable.withString(author)],
      readsFrom: {books},
    );
    final result = await query.getSingleOrNull();
    return result?.data['has_result'] == 1;
  }

  ///对应原项目 BookDao.kt - Line 128 - val minOrder:Int
  Future<int> get minOrder async {
    final result = await (selectOnly(
      books,
    )..addColumns([books.order.min()])).getSingleOrNull();
    return result?.read(books.order.min()) ?? 0;
  }

  ///对应原项目 BookDao.kt - Line 131 - val maxOrder:Int
  Future<int> get maxOrder async {
    final result = await (selectOnly(
      books,
    )..addColumns([books.order.max()])).getSingleOrNull();
    return result?.read(books.order.max()) ?? 0;
  }

  /// 搜索书籍流（对应原项目 flowSearch）
  Stream<List<b.Book>> flowSearch(String key) {
    // 对应原项目 BookDao.kt Line 74-75
    // SELECT * FROM books WHERE name like '%'||:key||'%' or author like '%'||:key||'%'
    // 使用 Drift 原生 API: like()
    return (select(books)
          ..where((t) => t.name.like('%$key%') | t.author.like('%$key%'))
          ..orderBy([(t) => OrderingTerm.desc(t.durChapterTime)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToBook(row)).toList());
  }

  /// 获取更新错误书籍流（对应原项目 flowUpdateError）
  Stream<List<b.Book>> flowUpdateError() {
    // 对应原项目 BookDao.kt Line 77-78
    // SELECT * FROM books where type & ${BookType.updateError} > 0 order by durChapterTime desc
    // 使用 Drift 原生 API: bitwiseAnd()
    return (select(books)
          ..where(
            (t) => t.type
                .bitwiseAnd(const Constant(BookType.updateError))
                .isBiggerThanValue(0),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.durChapterTime)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToBook(row)).toList());
  }

  /// 根据分组获取书籍列表（对应原项目 getBooksByGroup）
  Future<List<b.Book>> getBooksByGroup(int group) async {
    // 对应原项目 BookDao.kt Line 80-81
    // SELECT * FROM books WHERE (`group` & :group) > 0
    // 使用 Drift 原生 API: bitwiseAnd()
    final rows =
        await (select(books)
              ..where(
                (t) => t.group.bitwiseAnd(Constant(group)).isBiggerThanValue(0),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.durChapterTime)]))
            .get();
    return rows.map((row) => _mapToBook(row)).toList();
  }

  /// 取分组内最近阅读的前 [limit] 本书（供分组封面用）
  ///
  /// 分组未设自定义封面时展示分组内前几本书的封面，只需要前几本，
  /// 因此加 limit，避免为了取 4 本而把整个分组的书都查出来。
  Future<List<b.Book>> getBooksByGroupLimit(int group, int limit) async {
    final rows =
        await (select(books)
              ..where(
                (t) => t.group.bitwiseAnd(Constant(group)).isBiggerThanValue(0),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.durChapterTime)])
              ..limit(limit))
            .get();
    return rows.map((row) => _mapToBook(row)).toList();
  }

  /// 根据名称查找书籍（对应原项目 findByName）
  Future<List<b.Book>> findByName(List<String> names) async {
    // 对应原项目 BookDao.kt Line 83-84
    // SELECT * FROM books WHERE `name` in (:names)
    if (names.isEmpty) {
      return [];
    }

    // 使用 Drift 原生 API: isIn()
    final rows = await (select(books)..where((t) => t.name.isIn(names))).get();
    return rows.map((row) => _mapToBook(row)).toList();
  }

  /// 根据文件名获取书籍（对应原项目 getBookByFileName）
  Future<b.Book?> getBookByFileName(String fileName) async {
    final row =
        await (select(books)
              ..where((t) => t.originName.equals(fileName))
              ..limit(1))
            .getSingleOrNull();
    return row != null ? _mapToBook(row) : null;
  }

  /// 获取所有使用的书源（对应原项目 getAllUseBookSource）
  Future<List<Map<String, dynamic>>> getAllUseBookSource() async {
    // 对应原项目 BookDao.kt Line 95-98
    // select distinct bs.* from books, book_sources bs
    // where origin == bookSourceUrl and origin not like '${BookType.localTag}%'
    // and origin not like '${BookType.webDavTag}%'
    final query = customSelect(
      '''
      SELECT DISTINCT bs.* 
      FROM books, book_sources bs 
      WHERE origin = bs.book_source_url 
      AND origin NOT LIKE ? 
      AND origin NOT LIKE ?
      ''',
      variables: [
        Variable.withString('${BookType.localTag}%'),
        Variable.withString('${BookType.webDavTag}%'),
      ],
      readsFrom: {books},
    );

    final rows = await query.get();
    return rows.map((row) => row.data).toList();
  }

  /// 根据来源获取书籍（对应原项目 getBookByOrigin）
  Future<b.Book?> getBookByOrigin(String name, String origin) async {
    final row =
        await (select(books)
              ..where((t) => t.name.equals(name) & t.origin.equals(origin))
              ..limit(1))
            .getSingleOrNull();
    return row != null ? _mapToBook(row) : null;
  }

  /// 获取无分组书籍数量（对应原项目 noGroupSize）
  /// 注意：Drift 将驼峰命名转换为下划线命名，所以 groupId -> group_id
  Future<int> getNoGroupSize() async {
    // 对应原项目 BookDao.kt Line 103-104
    // select count(bookUrl) from books where (SELECT sum(groupId) FROM book_groups)
    final query = customSelect(
      'SELECT COUNT(book_url) as count FROM books WHERE (SELECT COALESCE(SUM(group_id), 0) FROM book_groups) = 0',
      variables: [],
      readsFrom: {books},
    );

    final result = await query.getSingleOrNull();
    return result?.read<int>('count') ?? 0;
  }

  /// 获取网络书籍列表（对应原项目 webBooks）
  Future<List<b.Book>> getWebBooks() async {
    // 对应原项目 BookDao.kt Line 106-107
    // SELECT * FROM books where type & ${BookType.local} = 0
    // 使用 Drift 原生 API: bitwiseAnd()
    final rows =
        await (select(books)
              ..where(
                (t) =>
                    t.type.bitwiseAnd(const Constant(BookType.local)).equals(0),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.durChapterTime)]))
            .get();
    return rows.map((row) => _mapToBook(row)).toList();
  }

  /// 获取可更新书籍列表（对应原项目 hasUpdateBooks）
  Future<List<b.Book>> getHasUpdateBooks() async {
    // 对应原项目 BookDao.kt Line 109-110
    // SELECT * FROM books where type & ${BookType.local} = 0 and canUpdate = 1
    // 使用 Drift 原生 API: bitwiseAnd()
    final rows =
        await (select(books)
              ..where(
                (t) =>
                    t.type
                        .bitwiseAnd(const Constant(BookType.local))
                        .equals(0) &
                    t.canUpdate.equals(1),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.durChapterTime)]))
            .get();
    return rows.map((row) => _mapToBook(row)).toList();
  }

  /// 根据类型获取在线书籍（对应原项目 getByTypeOnLine）
  Future<List<b.Book>> getByTypeOnLine(int type) async {
    // 对应原项目 BookDao.kt Line 115-116
    // SELECT * FROM books where type & :type > 0 and type & ${BookType.local} = 0
    // 使用 Drift 原生 API: bitwiseAnd()
    final rows =
        await (select(books)
              ..where(
                (t) =>
                    t.type.bitwiseAnd(Constant(type)).isBiggerThanValue(0) &
                    t.type.bitwiseAnd(const Constant(BookType.local)).equals(0),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.durChapterTime)]))
            .get();
    return rows.map((row) => _mapToBook(row)).toList();
  }

  /// 获取所有书籍 URL（对应原项目 allBookUrls）
  Future<List<String>> getAllBookUrls() => allBookUrls;

  /// 获取所有书籍数量（对应原项目 allBookCount）
  Future<int> getAllBookCount() => allBookCount;

  /// 检查书籍是否存在（对应原项目 has(bookUrl)）
  Future<bool> has(String bookUrl) async {
    final count =
        await (selectOnly(books)
              ..addColumns([const Constant(1)])
              ..where(books.bookUrl.equals(bookUrl)))
            .getSingleOrNull();
    return count != null;
  }

  /// 检查文件是否存在（对应原项目 hasFile）
  Future<bool> hasFile(String fileName) async {
    // 对应原项目 BookDao.kt Line 139-143
    // select exists(select 1 from books where type & ${BookType.local} > 0
    // and (originName = :fileName or (origin != '${BookType.localTag}' and origin like '%' || :fileName)))
    final query = customSelect(
      '''
      SELECT EXISTS(
        SELECT 1 FROM books 
        WHERE type & ? > 0 
        AND (origin_name = ? OR (origin != ? AND origin LIKE ?))
      ) as has_result
      ''',
      variables: [
        Variable.withInt(BookType.local),
        Variable.withString(fileName),
        Variable.withString(BookType.localTag),
        Variable.withString('%$fileName'),
      ],
      readsFrom: {books},
    );

    final result = await query.getSingleOrNull();
    return (result?.read<int>('has_result') ?? 0) == 1;
  }

  /// 更新阅读进度（对应原项目 upProgress）
  Future<void> upProgress(String bookUrl, int pos) async {
    await (update(books)..where((tbl) => tbl.bookUrl.equals(bookUrl))).write(
      BooksCompanion(durChapterPos: Value(pos)),
    );
  }

  /// 更新分组（对应原项目 upGroup）
  Future<void> upGroup(int oldGroupId, int newGroupId) async {
    await (update(books)..where((tbl) => tbl.group.equals(oldGroupId))).write(
      BooksCompanion(group: Value(newGroupId)),
    );
  }

  /// 移除分组（对应原项目 removeGroup）
  Future<void> removeGroup(int group) async {
    // 对应原项目 BookDao.kt Line 166-167
    // update books set `group` = `group` - :group where `group` & :group > 0
    // 使用 Drift 原生 API: bitwiseAnd() + customUpdate
    await (update(books)..where(
          (t) => t.group.bitwiseAnd(Constant(group)).isBiggerThanValue(0),
        ))
        .write(BooksCompanion.custom(group: books.group - Constant(group)));
  }

  /// 删除不在书架的书籍（对应原项目 deleteNotShelfBook）
  ///
  /// 原项目依赖 Room ForeignKey CASCADE（BookChapter → Book）自动删除章节，
  /// Flutter drift 未定义外键约束，需手动级联删除章节（同 deleteBook 的处理方式）。
  /// 在事务内执行，确保章节和书籍删除的原子性。
  Future<void> deleteNotShelfBook() async {
    await transaction(() async {
      // 对应原项目 BookDao.kt Line 169-170
      // delete from books where type & ${BookType.notShelf} > 0
      final notShelfQuery = selectOnly(books)
        ..addColumns([books.bookUrl])
        ..where(
          books.type
              .bitwiseAnd(const Constant(BookType.notShelf))
              .isBiggerThanValue(0),
        );
      final notShelfBookUrls = await notShelfQuery.map((row) {
        final val = row.read(books.bookUrl);
        return val is String ? val : '';
      }).get();

      // 级联删除章节（drift 未定义外键约束，需手动级联）
      await BookChapterDao(attachedDatabase).deleteByBooks(notShelfBookUrls);

      // 删除书籍
      await (delete(books)..where(
            (t) => t.type
                .bitwiseAnd(const Constant(BookType.notShelf))
                .isBiggerThanValue(0),
          ))
          .go();
    });
  }

  // ==================== 私有方法 ====================

  /// 将 Drift Book 数据类映射到 b.Book 实体
  b.Book _mapToBook(Book book) {
    return b.Book(
      bookUrl: book.bookUrl,
      tocUrl: book.tocUrl,
      origin: book.origin,
      originName: book.originName,
      name: book.name,
      author: book.author,
      kind: book.kind,
      customTag: book.customTag,
      coverUrl: book.coverUrl,
      customCoverUrl: book.customCoverUrl,
      intro: book.intro,
      customIntro: book.customIntro,
      charset: book.charset,
      type: book.type,
      group: book.group,
      latestChapterTitle: book.latestChapterTitle,
      latestChapterTime: book.latestChapterTime,
      lastCheckTime: book.lastCheckTime,
      lastCheckCount: book.lastCheckCount,
      totalChapterNum: book.totalChapterNum,
      durChapterTitle: book.durChapterTitle,
      durChapterIndex: book.durChapterIndex,
      durChapterPos: book.durChapterPos,
      durChapterTime: book.durChapterTime,
      wordCount: book.wordCount,
      canUpdate: book.canUpdate == 1,
      order: book.order,
      originOrder: book.originOrder,
      variable: book.variable,
      readConfig: b.Book.stringToReadConfig(book.readConfig),
      syncTime: book.syncTime,
      persistedCoverUrl: book.persistedCoverUrl,
      durVolumeIndex: book.durVolumeIndex,
      chapterInVolumeIndex: book.chapterInVolumeIndex,
    );
  }

  /// 将 QueryRow（customSelect 查询结果）映射到 b.Book 实体
  b.Book _mapRowToBook(QueryRow row) {
    return b.Book(
      bookUrl: row.read<String>('book_url'),
      tocUrl: row.read<String>('toc_url'),
      origin: row.read<String>('origin'),
      originName: row.read<String>('origin_name'),
      name: row.read<String>('name'),
      author: row.read<String>('author'),
      kind: row.read<String?>('kind'),
      customTag: row.read<String?>('custom_tag'),
      coverUrl: row.read<String?>('cover_url'),
      customCoverUrl: row.read<String?>('custom_cover_url'),
      intro: row.read<String?>('intro'),
      customIntro: row.read<String?>('custom_intro'),
      charset: row.read<String?>('charset'),
      type: row.read<int>('type'),
      group: row.read<int>('group'),
      latestChapterTitle: row.read<String?>('latest_chapter_title'),
      latestChapterTime: row.read<int>('latest_chapter_time'),
      lastCheckTime: row.read<int>('last_check_time'),
      lastCheckCount: row.read<int>('last_check_count'),
      totalChapterNum: row.read<int>('total_chapter_num'),
      durChapterTitle: row.read<String?>('dur_chapter_title'),
      durChapterIndex: row.read<int>('dur_chapter_index'),
      durChapterPos: row.read<int>('dur_chapter_pos'),
      durChapterTime: row.read<int>('dur_chapter_time'),
      wordCount: row.read<String?>('word_count'),
      canUpdate: row.read<int>('can_update') == 1,
      order: row.read<int>('order'),
      originOrder: row.read<int>('origin_order'),
      variable: row.read<String?>('variable'),
      readConfig: b.Book.stringToReadConfig(row.read<String?>('read_config')),
      syncTime: row.read<int>('sync_time'),
      persistedCoverUrl: _readStringOr(row, 'persisted_cover_url'),
      // 老库可能还没有这两列（D-P1-1 之前的版本），用 try 兜底
      durVolumeIndex: _readIntOr(row, 'dur_volume_index'),
      chapterInVolumeIndex: _readIntOr(row, 'chapter_in_volume_index'),
    );
  }

  /// 读 int 列，列不存在时返回 0
  ///
  /// 自定义 SQL 的调用方可能来自老库（缺列），直接 row.read 会抛异常。
  int _readIntOr(QueryRow row, String column) {
    try {
      return row.read<int>(column);
    } catch (_) {
      return 0;
    }
  }

  /// 读 String 列，列不存在时返回 null（同上）
  String? _readStringOr(QueryRow row, String column) {
    try {
      return row.read<String?>(column);
    } catch (_) {
      return null;
    }
  }

  /// 将 b.Book 实体转换为 Drift Companion
  BooksCompanion _bookToCompanion(b.Book book) {
    return BooksCompanion(
      bookUrl: Value(book.bookUrl),
      tocUrl: Value(book.tocUrl),
      origin: Value(book.origin),
      originName: Value(book.originName),
      name: Value(book.name),
      author: Value(book.author),
      kind: Value(book.kind),
      customTag: Value(book.customTag),
      coverUrl: Value(book.coverUrl),
      customCoverUrl: Value(book.customCoverUrl),
      intro: Value(book.intro),
      customIntro: Value(book.customIntro),
      charset: Value(book.charset),
      type: Value(book.type),
      group: Value(book.group),
      latestChapterTitle: Value(book.latestChapterTitle),
      latestChapterTime: Value(book.latestChapterTime),
      lastCheckTime: Value(book.lastCheckTime),
      lastCheckCount: Value(book.lastCheckCount),
      totalChapterNum: Value(book.totalChapterNum),
      durChapterTitle: Value(book.durChapterTitle),
      durChapterIndex: Value(book.durChapterIndex),
      durChapterPos: Value(book.durChapterPos),
      durChapterTime: Value(book.durChapterTime),
      wordCount: Value(book.wordCount),
      canUpdate: Value(book.canUpdate ? 1 : 0),
      order: Value(book.order),
      originOrder: Value(book.originOrder),
      variable: Value(book.variable),
      readConfig: Value(b.Book.readConfigToString(book.readConfig)),
      syncTime: Value(book.syncTime),
      // 以下三列是 D-P1-1 补的持久化字段，此前只加了表列、漏了映射，
      // 导致永远写不进库（读出来总是默认值）：
      //   persistedCoverUrl  → 封面持久化失效，网络封面过期后变空白
      //   durVolumeIndex / chapterInVolumeIndex → 分卷阅读进度丢失
      persistedCoverUrl: Value(book.persistedCoverUrl),
      durVolumeIndex: Value(book.durVolumeIndex),
      chapterInVolumeIndex: Value(book.chapterInVolumeIndex),
    );
  }
}
