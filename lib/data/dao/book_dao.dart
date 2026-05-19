/// BookDao - 使用 Drift ORM 实现
///
/// 对应原项目的 BookDao.kt
library;

import 'package:drift/drift.dart';
import '../app_database_schema.dart';
import '../../constants/book_type.dart';
import '../entities/book.dart' as entity;

part 'book_dao.g.dart';

/// BookDao 使用 Drift 实现
@DriftAccessor(tables: [Books])
class BookDao extends DatabaseAccessor<AppDatabase> with _$BookDaoMixin {
  BookDao(super.db);

  // ==================== 核心方法（已实现）====================

  /// 获取最后阅读的书籍（对应原项目 lastReadBook）
  Future<entity.Book?> getLastReadBook() async {
    final row =
        await (select(books)
              ..where((t) => t.type.equals(BookType.text))
              ..orderBy([(t) => OrderingTerm.desc(t.durChapterTime)])
              ..limit(1))
            .getSingleOrNull();
    return row != null ? _mapToBook(row) : null;
  }

  /// 获取所有书籍列表（按阅读时间倒序）（对应原项目 all）
  Future<List<entity.Book>> getAll() async {
    final rows = await (select(
      books,
    )..orderBy([(t) => OrderingTerm.desc(t.durChapterTime)])).get();
    return rows.map((row) => _mapToBook(row)).toList();
  }

  /// 根据 URL 获取书籍（对应原项目 getBook）
  Future<entity.Book?> getBook(String bookUrl) async {
    final row =
        await (select(books)
              ..where((t) => t.bookUrl.equals(bookUrl))
              ..limit(1))
            .getSingleOrNull();
    return row != null ? _mapToBook(row) : null;
  }

  /// 插入书籍（对应原项目 insert）
  ///
  /// 支持单个插入和批量插入：
  /// - 单个插入：insertBook(book: book1)
  /// - 批量插入：insertBook(booksList: [book1, book2])
  /// - 同时传入：insertBook(book: b1, booksList: [b2, b3]) - 都执行
  Future<void> insertBook({
    entity.Book? book,
    List<entity.Book>? booksList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Insert + vararg）
    await transaction(() async {
      if (book != null) {
        await into(
          books,
        ).insert(_bookToCompanion(book), mode: InsertMode.insertOrReplace);
      }

      if (booksList != null && booksList.isNotEmpty) {
        for (final b in booksList) {
          await into(
            books,
          ).insert(_bookToCompanion(b), mode: InsertMode.insertOrReplace);
        }
      }
    });
  }

  /// 更新书籍（对应原项目 update）
  ///
  /// 支持单个更新和批量更新：
  /// - 单个更新：updateBook(book: book1)
  /// - 批量更新：updateBook(booksList: [book1, book2])
  /// - 同时传入：updateBook(book: b1, booksList: [b2, b3]) - 都执行
  Future<void> updateBook({
    entity.Book? book,
    List<entity.Book>? booksList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Update + vararg）
    await transaction(() async {
      if (book != null) {
        await (update(books)..where((tbl) => tbl.bookUrl.equals(book.bookUrl)))
            .write(_bookToCompanion(book));
      }

      if (booksList != null && booksList.isNotEmpty) {
        for (final b in booksList) {
          await (update(books)..where((tbl) => tbl.bookUrl.equals(b.bookUrl)))
              .write(_bookToCompanion(b));
        }
      }
    });
  }

  /// 删除书籍（对应原项目 delete）
  ///
  /// 支持单个删除和批量删除：
  /// - 单个删除：deleteBook(book: book1)
  /// - 批量删除：deleteBook(booksList: [book1, book2])
  /// - 同时传入：deleteBook(book: b1, booksList: [b2, b3]) - 都执行
  Future<void> deleteBook({
    entity.Book? book,
    List<entity.Book>? booksList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Delete + vararg）
    await transaction(() async {
      if (book != null) {
        await (delete(
          books,
        )..where((tbl) => tbl.bookUrl.equals(book.bookUrl))).go();
      }

      if (booksList != null && booksList.isNotEmpty) {
        for (final b in booksList) {
          await (delete(
            books,
          )..where((tbl) => tbl.bookUrl.equals(b.bookUrl))).go();
        }
      }
    });
  }

  /// 替换书籍（对应原项目 replace）
  Future<void> replaceBook(entity.Book oldBook, entity.Book newBook) async {
    await deleteBook(book: oldBook);
    await insertBook(book: newBook);
  }

  // ==================== 待实现方法（需要位运算支持）====================

  /// 根据分组获取书籍流（对应原项目 flowByGroup）
  Stream<List<entity.Book>> flowByGroup(int groupId) {
    // 对应原项目 BookDao.kt Line 21-34
    // 根据不同的 groupId 调用不同的流式查询
    // 注意：原项目有 .map { list -> list.filterNot { it.isNotShelf } }
    Stream<List<entity.Book>> baseStream;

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

  /// 获取根目录书籍流（对应原项目 flowRoot）
  ///
  /// 使用自定义 SQL 实现位运算和子查询
  Stream<List<entity.Book>> flowRoot() {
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
      AND ((SELECT COALESCE(SUM(groupId), 0) FROM book_groups WHERE groupId > 0) & `group`) = 0 
      AND (SELECT show FROM book_groups WHERE groupId = ?) != 1
      ORDER BY durChapterTime DESC
      ''',
      variables: [
        Variable.withInt(BookType.text),
        Variable.withInt(BookType.local),
        Variable.withInt(-4), // BookGroup.IdNetNone
      ],
      readsFrom: {books},
    );

    return query.watch().map(
      (rows) => rows.map((row) => _mapToBook(row)).toList(),
    );
  }

  /// 获取所有书籍流（按阅读时间倒序）（对应原项目 flowAll）
  Stream<List<entity.Book>> flowAll() {
    // 对应原项目 BookDao.kt Line 46-47
    // SELECT * FROM books order by durChapterTime desc
    return (select(books)
          ..orderBy([(t) => OrderingTerm.desc(t.durChapterTime)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToBook(row)).toList());
  }

  /// 获取音频书籍流（对应原项目 flowAudio）
  Stream<List<entity.Book>> flowAudio() {
    // 对应原项目 BookDao.kt Line 49-50
    // SELECT * FROM books WHERE type & ${BookType.audio} > 0
    // 使用 Drift 原生 API: bitwiseAnd()
    return (select(books)
          ..where(
            (t) => t.type
                .bitwiseAnd(Constant(BookType.audio))
                .isBiggerThanValue(0),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.durChapterTime)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToBook(row)).toList());
  }

  /// 获取本地书籍流（对应原项目 flowLocal）
  Stream<List<entity.Book>> flowLocal() {
    // 对应原项目 BookDao.kt Line 52-53
    // SELECT * FROM books WHERE type & ${BookType.local} > 0
    // 使用 Drift 原生 API: bitwiseAnd()
    return (select(books)
          ..where(
            (t) => t.type
                .bitwiseAnd(Constant(BookType.local))
                .isBiggerThanValue(0),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.durChapterTime)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToBook(row)).toList());
  }

  /// 获取未分组网络书籍流（对应原项目 flowNetNoGroup）
  Stream<List<entity.Book>> flowNetNoGroup() {
    // 对应原项目 BookDao.kt Line 55-61
    // select * from books where type & ${BookType.audio} = 0 and type & ${BookType.local} = 0
    // and ((SELECT sum(groupId) FROM book_groups where groupId > 0) & `group`) = 0
    final query = customSelect(
      '''
      SELECT * FROM books 
      WHERE type & ? = 0 
      AND type & ? = 0 
      AND ((SELECT COALESCE(SUM(groupId), 0) FROM book_groups WHERE groupId > 0) & `group`) = 0
      ORDER BY durChapterTime DESC
      ''',
      variables: [
        Variable.withInt(BookType.audio),
        Variable.withInt(BookType.local),
      ],
      readsFrom: {books},
    );

    return query.watch().map(
      (rows) => rows.map((row) => _mapToBook(row)).toList(),
    );
  }

  /// 获取未分组本地书籍流（对应原项目 flowLocalNoGroup）
  Stream<List<entity.Book>> flowLocalNoGroup() {
    // 对应原项目 BookDao.kt Line 63-69
    // select * from books where type & ${BookType.local} > 0
    // and ((SELECT sum(groupId) FROM book_groups where groupId > 0) & `group`) = 0
    final query = customSelect(
      '''
      SELECT * FROM books 
      WHERE type & ? > 0 
      AND ((SELECT COALESCE(SUM(groupId), 0) FROM book_groups WHERE groupId > 0) & `group`) = 0
      ORDER BY durChapterTime DESC
      ''',
      variables: [Variable.withInt(BookType.local)],
      readsFrom: {books},
    );

    return query.watch().map(
      (rows) => rows.map((row) => _mapToBook(row)).toList(),
    );
  }

  /// 根据用户分组获取书籍流（对应原项目 flowByUserGroup）
  Stream<List<entity.Book>> flowByUserGroup(int group) {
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

  /// 搜索书籍流（对应原项目 flowSearch）
  Stream<List<entity.Book>> flowSearch(String key) {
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
  Stream<List<entity.Book>> flowUpdateError() {
    // 对应原项目 BookDao.kt Line 77-78
    // SELECT * FROM books where type & ${BookType.updateError} > 0 order by durChapterTime desc
    // 使用 Drift 原生 API: bitwiseAnd()
    return (select(books)
          ..where(
            (t) => t.type
                .bitwiseAnd(Constant(BookType.updateError))
                .isBiggerThanValue(0),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.durChapterTime)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToBook(row)).toList());
  }

  /// 根据分组获取书籍列表（对应原项目 getBooksByGroup）
  Future<List<entity.Book>> getBooksByGroup(int group) async {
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

  /// 根据名称查找书籍（对应原项目 findByName）
  Future<List<entity.Book>> findByName(List<String> names) async {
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
  Future<entity.Book?> getBookByFileName(String fileName) async {
    final row =
        await (select(books)
              ..where((t) => t.originName.equals(fileName))
              ..limit(1))
            .getSingleOrNull();
    return row != null ? _mapToBook(row) : null;
  }

  /// 根据名称和作者获取书籍（对应原项目 getBook(name, author)）
  Future<entity.Book?> getBookByNameAndAuthor(
    String name,
    String author,
  ) async {
    final row =
        await (select(books)
              ..where((t) => t.name.equals(name) & t.author.equals(author))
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
      WHERE origin = bs.bookSourceUrl 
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
  Future<entity.Book?> getBookByOrigin(String name, String origin) async {
    final row =
        await (select(books)
              ..where((t) => t.name.equals(name) & t.origin.equals(origin))
              ..limit(1))
            .getSingleOrNull();
    return row != null ? _mapToBook(row) : null;
  }

  /// 获取无分组书籍数量（对应原项目 noGroupSize）
  Future<int> getNoGroupSize() async {
    // 对应原项目 BookDao.kt Line 103-104
    // select count(bookUrl) from books where (SELECT sum(groupId) FROM book_groups)
    final query = customSelect(
      'SELECT COUNT(bookUrl) as count FROM books WHERE (SELECT COALESCE(SUM(groupId), 0) FROM book_groups) = 0',
      variables: [],
      readsFrom: {books},
    );

    final result = await query.getSingleOrNull();
    return result?.read<int>('count') ?? 0;
  }

  /// 获取网络书籍列表（对应原项目 webBooks）
  Future<List<entity.Book>> getWebBooks() async {
    // 对应原项目 BookDao.kt Line 106-107
    // SELECT * FROM books where type & ${BookType.local} = 0
    // 使用 Drift 原生 API: bitwiseAnd()
    final rows =
        await (select(books)
              ..where(
                (t) => t.type.bitwiseAnd(Constant(BookType.local)).equals(0),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.durChapterTime)]))
            .get();
    return rows.map((row) => _mapToBook(row)).toList();
  }

  /// 获取可更新书籍列表（对应原项目 hasUpdateBooks）
  Future<List<entity.Book>> getHasUpdateBooks() async {
    // 对应原项目 BookDao.kt Line 109-110
    // SELECT * FROM books where type & ${BookType.local} = 0 and canUpdate = 1
    // 使用 Drift 原生 API: bitwiseAnd()
    final rows =
        await (select(books)
              ..where(
                (t) =>
                    t.type.bitwiseAnd(Constant(BookType.local)).equals(0) &
                    t.canUpdate.equals(1),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.durChapterTime)]))
            .get();
    return rows.map((row) => _mapToBook(row)).toList();
  }

  /// 根据类型获取在线书籍（对应原项目 getByTypeOnLine）
  Future<List<entity.Book>> getByTypeOnLine(int type) async {
    // 对应原项目 BookDao.kt Line 115-116
    // SELECT * FROM books where type & :type > 0 and type & ${BookType.local} = 0
    // 使用 Drift 原生 API: bitwiseAnd()
    final rows =
        await (select(books)
              ..where(
                (t) =>
                    t.type.bitwiseAnd(Constant(type)).isBiggerThanValue(0) &
                    t.type.bitwiseAnd(Constant(BookType.local)).equals(0),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.durChapterTime)]))
            .get();
    return rows.map((row) => _mapToBook(row)).toList();
  }

  /// 获取所有书籍 URL（对应原项目 allBookUrls）
  Future<List<String>> getAllBookUrls() async {
    final rows = await select(books).get();
    return rows.map((r) => r.bookUrl).toList();
  }

  /// 获取所有书籍数量（对应原项目 allBookCount）
  Future<int> getAllBookCount() async {
    return await (select(books)).get().then((list) => list.length);
  }

  /// 获取最小排序号（对应原项目 minOrder）
  Future<int?> getMinOrder() async {
    final result = await (selectOnly(
      books,
    )..addColumns([books.order.min()])).getSingleOrNull();
    return result?.read(books.order.min());
  }

  /// 获取最大排序号（对应原项目 maxOrder）
  Future<int?> getMaxOrder() async {
    final result = await (selectOnly(
      books,
    )..addColumns([books.order.max()])).getSingleOrNull();
    return result?.read(books.order.max());
  }

  /// 检查书籍是否存在（对应原项目 has(bookUrl)）
  Future<bool> has(String bookUrl) async {
    final count =
        await (selectOnly(books)
              ..addColumns([const Constant(1)])
              ..where(books.bookUrl.equals(bookUrl)))
            .getSingleOrNull();
    return count != null;
  }

  /// 检查书籍是否存在（对应原项目 has(name, author)）
  Future<bool> hasByNameAndAuthor(String name, String author) async {
    final count =
        await (selectOnly(books)
              ..addColumns([const Constant(1)])
              ..where(books.name.equals(name) & books.author.equals(author)))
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
        AND (originName = ? OR (origin != ? AND origin LIKE ?))
      ) as exists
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
    return (result?.read<int>('exists') ?? 0) == 1;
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
  Future<void> deleteNotShelfBook() async {
    // 对应原项目 BookDao.kt Line 169-170
    // delete from books where type & ${BookType.notShelf} > 0
    // 使用 Drift 原生 API: bitwiseAnd()
    await (delete(books)..where(
          (t) => t.type
              .bitwiseAnd(Constant(BookType.notShelf))
              .isBiggerThanValue(0),
        ))
        .go();
  }

  // ==================== 私有方法 ====================

  /// 将 Drift 行数据映射到 Book 实体
  entity.Book _mapToBook(dynamic row) {
    return entity.Book(
      bookUrl: row.bookUrl as String,
      tocUrl: row.tocUrl as String,
      origin: row.origin as String,
      originName: row.originName as String,
      name: row.name as String,
      author: row.author as String,
      kind: row.kind as String?,
      customTag: row.customTag as String?,
      coverUrl: row.coverUrl as String?,
      customCoverUrl: row.customCoverUrl as String?,
      intro: row.intro as String?,
      customIntro: row.customIntro as String?,
      charset: row.charset as String?,
      type: row.type as int,
      group: row.group as int,
      latestChapterTitle: row.latestChapterTitle as String?,
      latestChapterTime: row.latestChapterTime as int,
      lastCheckTime: row.lastCheckTime as int,
      lastCheckCount: row.lastCheckCount as int,
      totalChapterNum: row.totalChapterNum as int,
      durChapterTitle: row.durChapterTitle as String?,
      durChapterIndex: row.durChapterIndex as int,
      durChapterPos: row.durChapterPos as int,
      durChapterTime: row.durChapterTime as int,
      wordCount: row.wordCount as String?,
      canUpdate: (row.canUpdate as int) == 1,
      order: row.order as int,
      originOrder: row.originOrder as int,
      variable: row.variable as String?,
      readConfig: entity.Book.stringToReadConfig(row.readConfig as String?),
      syncTime: row.syncTime as int,
    );
  }

  /// 将 Book 实体转换为 Drift Companion
  BooksCompanion _bookToCompanion(entity.Book book) {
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
      readConfig: Value(entity.Book.readConfigToString(book.readConfig)),
      syncTime: Value(book.syncTime),
    );
  }
}
