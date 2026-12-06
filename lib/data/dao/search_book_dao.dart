/// SearchBookDao - 使用 Drift ORM 实现
///
/// 对应原项目的 SearchBookDao.kt
library;

import 'dart:async';

import 'package:drift/drift.dart';

import '../app_database_schema.dart';
import '../entities/search_book.dart' as sb;

part 'search_book_dao.g.dart';

/// SearchBookDao 使用 Drift 实现
@DriftAccessor(tables: [SearchBooks, BookSources])
class SearchBookDao extends DatabaseAccessor<AppDatabase>
    with _$SearchBookDaoMixin {
  SearchBookDao(super.db);

  // ==================== 查询方法 ====================

  /// 根据 bookUrl 获取搜索书籍（对应原项目 getSearchBook）
  Future<sb.SearchBook?> getSearchBook(String bookUrl) async {
    // 对应原项目 SearchBookDao.kt Line 9-10
    // select * from searchBooks where bookUrl = :bookUrl
    final row = await (select(
      searchBooks,
    )..where((t) => t.bookUrl.equals(bookUrl))).getSingleOrNull();

    if (row == null) {
      return null;
    }

    return _mapToSearchBook(row);
  }

  /// 根据书名和作者获取第一个搜索结果（对应原项目 getFirstByNameAuthor）
  Future<sb.SearchBook?> getFirstByNameAuthor(
    String name,
    String author,
  ) async {
    // 对应原项目 SearchBookDao.kt Line 12-13
    // select * from searchBooks where name = :name and author = :author
    // and origin in (select bookSourceUrl from book_sources)
    // order by originOrder limit 1
    final result = await customSelect(
      '''
      SELECT * FROM search_books
      WHERE name = ? AND author = ?
      AND origin IN (SELECT book_source_url FROM book_sources)
      ORDER BY origin_order LIMIT 1
      ''',
      variables: [Variable.withString(name), Variable.withString(author)],
      readsFrom: {searchBooks, bookSources},
    ).getSingleOrNull();

    if (result == null) {
      return null;
    }

    return _mapToSearchBookFromRaw(result);
  }

  /// 根据分组换源（对应原项目 changeSourceByGroup）
  Future<List<sb.SearchBook>> changeSourceByGroup(
    String name,
    String author,
    String sourceGroup,
  ) async {
    // 对应原项目 SearchBookDao.kt Line 15-25
    // 复杂的 JOIN 查询，关联 searchBooks 和 book_sources
    final results = await customSelect(
      '''
      SELECT t1.name, t1.author, t1.origin, t1.origin_name, t1.cover_url, t1.book_url,
             t1.type, t1.time, t1.intro, t1.kind, t1.latest_chapter_title, t1.toc_url, t1.variable,
             t1.word_count, t2.custom_order as origin_order, t1.chapter_word_count_text, t1.respond_time, t1.chapter_word_count
      FROM search_books as t1
      INNER JOIN book_sources as t2 ON t1.origin = t2.book_source_url
      WHERE t1.name = ? AND t1.author LIKE '%'||?||'%'
      AND t2.enabled = 1 AND t2.book_source_group LIKE '%'||?||'%'
      ORDER BY t2.custom_order
      ''',
      variables: [
        Variable.withString(name),
        Variable.withString(author),
        Variable.withString(sourceGroup),
      ],
      readsFrom: {searchBooks, bookSources},
    ).get();

    return results.map((result) => _mapToSearchBookFromRaw(result)).toList();
  }

  /// 搜索换源（对应原项目 changeSourceSearch）
  Future<List<sb.SearchBook>> changeSourceSearch(
    String name,
    String author,
    String key,
    String sourceGroup,
  ) async {
    // 对应原项目 SearchBookDao.kt Line 27-44
    // 复杂的 JOIN 查询，支持关键词搜索
    final results = await customSelect(
      '''
      SELECT t1.name, t1.author, t1.origin, t1.origin_name, t1.cover_url, t1.book_url,
             t1.type, t1.time, t1.intro, t1.kind, t1.latest_chapter_title, t1.toc_url, t1.variable,
             t1.word_count, t2.custom_order as origin_order, t1.chapter_word_count_text, t1.respond_time, t1.chapter_word_count
      FROM search_books as t1
      INNER JOIN book_sources as t2 ON t1.origin = t2.book_source_url
      WHERE t1.name = ? AND t1.author LIKE '%'||?||'%'
      AND t2.book_source_group LIKE '%'||?||'%'
      AND (origin_name LIKE '%'||?||'%' OR t1.latest_chapter_title LIKE '%'||?||'%')
      AND t2.enabled = 1
      ORDER BY t2.custom_order
      ''',
      variables: [
        Variable.withString(name),
        Variable.withString(author),
        Variable.withString(sourceGroup),
        Variable.withString(key),
        Variable.withString(key),
      ],
      readsFrom: {searchBooks, bookSources},
    ).get();

    return results.map((result) => _mapToSearchBookFromRaw(result)).toList();
  }

  /// 获取启用且有封面的搜索结果（对应原项目 getEnableHasCover）
  Future<List<sb.SearchBook>> getEnableHasCover(
    String name,
    String author,
  ) async {
    // 对应原项目 SearchBookDao.kt Line 46-57
    // 复杂的 JOIN 查询，筛选有封面且启用的书源
    final results = await customSelect(
      '''
      SELECT t1.name, t1.author, t1.origin, t1.origin_name, t1.cover_url, t1.book_url,
             t1.type, t1.time, t1.intro, t1.kind, t1.latest_chapter_title, t1.toc_url, t1.variable,
             t1.word_count, t2.custom_order as origin_order, t1.chapter_word_count_text, t1.respond_time, t1.chapter_word_count
      FROM search_books as t1
      INNER JOIN book_sources as t2 ON t1.origin = t2.book_source_url
      WHERE t1.name = ? AND t1.author = ?
      AND t1.cover_url IS NOT NULL AND t1.cover_url <> ''
      AND t2.enabled = 1
      ORDER BY t2.custom_order
      ''',
      variables: [Variable.withString(name), Variable.withString(author)],
      readsFrom: {searchBooks, bookSources},
    ).get();

    return results.map((result) => _mapToSearchBookFromRaw(result)).toList();
  }

  // ==================== 插入/更新/删除方法 ====================

  /// 插入搜索书籍（对应原项目 insert）
  ///
  /// 支持单个插入和批量插入，冲突时替换：
  /// - 单个插入：insertSearchBook(searchBook: book1)
  /// - 批量插入：insertSearchBook(searchBookList: [book1, book2])
  /// - 同时传入：insertSearchBook(searchBook: b1, searchBookList: [b2, b3]) - 都执行
  Future<void> insertSearchBook({
    sb.SearchBook? searchBook,
    List<sb.SearchBook>? searchBookList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Insert + vararg + REPLACE）
    await transaction(() async {
      if (searchBook != null) {
        await into(
          searchBooks,
        ).insert(_searchBookToCompanion(searchBook), mode: InsertMode.replace);
      }

      if (searchBookList != null && searchBookList.isNotEmpty) {
        await batch((b) {
          b.insertAll(
            searchBooks,
            searchBookList.map((item) => _searchBookToCompanion(item)).toList(),
            mode: InsertMode.replace,
          );
        });
      }
    });
  }

  /// 清除指定书名和作者的搜索结果（对应原项目 clear）
  Future<void> clear(String name, String author) async {
    // 对应原项目 SearchBookDao.kt Line 62-63
    // delete from searchBooks where name = :name and author = :author
    await (delete(
      searchBooks,
    )..where((t) => t.name.equals(name) & t.author.equals(author))).go();
  }

  /// 根据书源URL删除搜索结果（对应原项目 Room ForeignKey CASCADE 删除）
  ///
  /// 原项目 SearchBook 实体定义了 ForeignKey(bookSource, parentColumns=["bookSourceUrl"],
  /// childColumns=["origin"], onDelete=CASCADE)，删除书源时自动级联删除。
  /// drift 未定义外键约束，需手动级联删除。
  Future<void> deleteByOrigin(String origin) async {
    await (delete(searchBooks)..where((t) => t.origin.equals(origin))).go();
  }

  /// 批量按书源URL删除搜索结果
  ///
  /// 供批量删书源场景使用：此前调用方在事务内循环逐条调用 [deleteByOrigin]，
  /// N 个书源就是 N 条独立 SQL。改为单条 `origin IN (...)` 后降为 1 条。
  Future<void> deleteByOrigins(List<String> origins) async {
    final values = origins.where((e) => e.isNotEmpty).toList(growable: false);
    if (values.isEmpty) return;
    const chunkSize = 900;
    for (var i = 0; i < values.length; i += chunkSize) {
      final chunk = values.sublist(i, (i + chunkSize).clamp(0, values.length));
      await (delete(searchBooks)..where((t) => t.origin.isIn(chunk))).go();
    }
  }

  /// 清除过期的搜索结果（对应原项目 clearExpired）
  Future<void> clearExpired(int time) async {
    // 对应原项目 SearchBookDao.kt Line 65-66
    // delete from searchBooks where time < :time
    await (delete(
      searchBooks,
    )..where((t) => t.time.isSmallerThanValue(time))).go();
  }

  /// 更新搜索书籍（对应原项目 update）
  ///
  /// 支持单个更新和批量更新：
  /// - 单个更新：updateSearchBook(searchBook: book1)
  /// - 批量更新：updateSearchBook(searchBookList: [book1, book2])
  /// - 同时传入：updateSearchBook(searchBook: b1, searchBookList: [b2, b3]) - 都执行
  Future<void> updateSearchBook({
    sb.SearchBook? searchBook,
    List<sb.SearchBook>? searchBookList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Update + vararg）
    await transaction(() async {
      if (searchBook != null) {
        await update(searchBooks).replace(_searchBookToCompanion(searchBook));
      }

      if (searchBookList != null && searchBookList.isNotEmpty) {
        await batch((b) {
          for (final item in searchBookList) {
            b.replace(searchBooks, _searchBookToCompanion(item));
          }
        });
      }
    });
  }

  /// 删除搜索书籍（对应原项目 delete）
  ///
  /// 支持单个删除和批量删除：
  /// - 单个删除：deleteSearchBook(searchBook: book1)
  /// - 批量删除：deleteSearchBook(searchBookList: [book1, book2])
  /// - 同时传入：deleteSearchBook(searchBook: b1, searchBookList: [b2, b3]) - 都执行
  Future<void> deleteSearchBook({
    sb.SearchBook? searchBook,
    List<sb.SearchBook>? searchBookList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Delete + vararg）
    await transaction(() async {
      if (searchBook != null) {
        await (delete(
          searchBooks,
        )..where((t) => t.bookUrl.equals(searchBook.bookUrl))).go();
      }

      if (searchBookList != null && searchBookList.isNotEmpty) {
        await batch((b) {
          for (final item in searchBookList) {
            b.delete(searchBooks, _searchBookToCompanion(item));
          }
        });
      }
    });
  }

  // ==================== 辅助方法 ====================

  /// 将 Drift 行数据映射到 SearchBook 实体
  sb.SearchBook _mapToSearchBook(dynamic row) {
    // 安全提取字段值，避免使用 as 强制转换
    final bookUrl = row.bookUrl;
    final origin = row.origin;
    final originName = row.originName;
    final type = row.type;
    final name = row.name;
    final author = row.author;
    final kind = row.kind;
    final coverUrl = row.coverUrl;
    final intro = row.intro;
    final wordCount = row.wordCount;
    final latestChapterTitle = row.latestChapterTitle;
    final tocUrl = row.tocUrl;
    final time = row.time;
    final variable = row.variable;
    final originOrder = row.originOrder;
    final chapterWordCountText = row.chapterWordCountText;
    final chapterWordCount = row.chapterWordCount;
    final respondTime = row.respondTime;

    return sb.SearchBook(
      bookUrl: bookUrl is String ? bookUrl : '',
      origin: origin is String ? origin : '',
      originName: originName is String ? originName : '',
      type: type is int ? type : 0,
      name: name is String ? name : '',
      author: author is String ? author : '',
      kind: kind is String ? kind : null,
      coverUrl: coverUrl is String ? coverUrl : null,
      intro: intro is String ? intro : null,
      wordCount: wordCount is String ? wordCount : null,
      latestChapterTitle: latestChapterTitle is String
          ? latestChapterTitle
          : null,
      tocUrl: tocUrl is String ? tocUrl : '',
      time: time is int ? time : 0,
      variable: variable is String ? variable : null,
      originOrder: originOrder is int ? originOrder : 0,
      chapterWordCountText: chapterWordCountText is String
          ? chapterWordCountText
          : null,
      chapterWordCount: chapterWordCount is int ? chapterWordCount : -1,
      respondTime: respondTime is int ? respondTime : -1,
    );
  }

  /// 将原始 SQL 结果映射到 SearchBook 实体
  sb.SearchBook _mapToSearchBookFromRaw(dynamic result) {
    final data = result.data;

    return sb.SearchBook(
      bookUrl: data['book_url'] is String ? data['book_url'] as String : '',
      origin: data['origin'] is String ? data['origin'] as String : '',
      originName: data['origin_name'] is String
          ? data['origin_name'] as String
          : '',
      type: data['type'] is int ? data['type'] as int : 0,
      name: data['name'] is String ? data['name'] as String : '',
      author: data['author'] is String ? data['author'] as String : '',
      kind: data['kind'] is String ? data['kind'] as String : null,
      coverUrl: data['cover_url'] is String
          ? data['cover_url'] as String
          : null,
      intro: data['intro'] is String ? data['intro'] as String : null,
      wordCount: data['word_count'] is String
          ? data['word_count'] as String
          : null,
      latestChapterTitle: data['latest_chapter_title'] is String
          ? data['latest_chapter_title'] as String
          : null,
      tocUrl: data['toc_url'] is String ? data['toc_url'] as String : '',
      time: data['time'] is int ? data['time'] as int : 0,
      variable: data['variable'] is String ? data['variable'] as String : null,
      originOrder: data['origin_order'] is int
          ? data['origin_order'] as int
          : 0,
      chapterWordCountText: data['chapter_word_count_text'] is String
          ? data['chapter_word_count_text'] as String
          : null,
      chapterWordCount: data['chapter_word_count'] is int
          ? data['chapter_word_count'] as int
          : -1,
      respondTime: data['respond_time'] is int
          ? data['respond_time'] as int
          : -1,
    );
  }

  /// 将 SearchBook 实体转换为 Drift Companion
  SearchBooksCompanion _searchBookToCompanion(sb.SearchBook searchBook) {
    return SearchBooksCompanion(
      bookUrl: Value(searchBook.bookUrl),
      origin: Value(searchBook.origin),
      originName: Value(searchBook.originName),
      type: Value(searchBook.type),
      name: Value(searchBook.name),
      author: Value(searchBook.author),
      kind: Value(searchBook.kind),
      coverUrl: Value(searchBook.coverUrl),
      intro: Value(searchBook.intro),
      wordCount: Value(searchBook.wordCount),
      latestChapterTitle: Value(searchBook.latestChapterTitle),
      tocUrl: Value(searchBook.tocUrl),
      time: Value(searchBook.time),
      variable: Value(searchBook.variable),
      originOrder: Value(searchBook.originOrder),
      chapterWordCountText: Value(searchBook.chapterWordCountText),
      chapterWordCount: Value(searchBook.chapterWordCount),
      respondTime: Value(searchBook.respondTime),
    );
  }
}
