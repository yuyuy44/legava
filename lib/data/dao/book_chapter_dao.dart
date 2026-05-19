/// BookChapterDao - 使用 Drift ORM 实现
///
/// 对应原项目的 BookChapterDao.kt
library;

import 'package:drift/drift.dart';
import '../app_database_schema.dart';
import '../entities/book_chapter.dart' as entity;

part 'book_chapter_dao.g.dart';

/// BookChapterDao 使用 Drift 实现
@DriftAccessor(tables: [Chapters])
class BookChapterDao extends DatabaseAccessor<AppDatabase>
    with _$BookChapterDaoMixin {
  BookChapterDao(super.db);

  // ==================== 查询方法 ====================

  /// 搜索章节（对应原项目 search(bookUrl, key)）
  Future<List<entity.BookChapter>> search(String bookUrl, String key) async {
    // 对应原项目 BookChapterDao.kt Line 13-14
    // SELECT * FROM chapters where bookUrl = :bookUrl and title like '%'||:key||'%' order by `index`
    final rows =
        await (select(chapters)
              ..where((t) => t.bookUrl.equals(bookUrl) & t.title.like('%$key%'))
              ..orderBy([(t) => OrderingTerm.asc(t.index)]))
            .get();
    return rows.map((row) => _mapToBookChapter(row)).toList();
  }

  /// 搜索章节（指定范围）（对应原项目 search(bookUrl, key, start, end)）
  Future<List<entity.BookChapter>> searchWithRange(
    String bookUrl,
    String key,
    int start,
    int end,
  ) async {
    // 对应原项目 BookChapterDao.kt Line 16-17
    // SELECT * FROM chapters where bookUrl = :bookUrl and `index` >= :start and `index` <= :end and title like '%'||:key||'%' order by `index`
    final rows =
        await (select(chapters)
              ..where(
                (t) =>
                    t.bookUrl.equals(bookUrl) &
                    t.index.isBiggerOrEqualValue(start) &
                    t.index.isSmallerOrEqualValue(end) &
                    t.title.like('%$key%'),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.index)]))
            .get();
    return rows.map((row) => _mapToBookChapter(row)).toList();
  }

  /// 获取章节列表（对应原项目 getChapterList(bookUrl)）
  Future<List<entity.BookChapter>> getChapterList(String bookUrl) async {
    // 对应原项目 BookChapterDao.kt Line 19-20
    // select * from chapters where bookUrl = :bookUrl order by `index`
    final rows =
        await (select(chapters)
              ..where((t) => t.bookUrl.equals(bookUrl))
              ..orderBy([(t) => OrderingTerm.asc(t.index)]))
            .get();
    return rows.map((row) => _mapToBookChapter(row)).toList();
  }

  /// 获取章节列表（指定范围）（对应原项目 getChapterList(bookUrl, start, end)）
  Future<List<entity.BookChapter>> getChapterListWithRange(
    String bookUrl,
    int start,
    int end,
  ) async {
    // 对应原项目 BookChapterDao.kt Line 22-23
    // select * from chapters where bookUrl = :bookUrl and `index` >= :start and `index` <= :end order by `index`
    final rows =
        await (select(chapters)
              ..where(
                (t) =>
                    t.bookUrl.equals(bookUrl) &
                    t.index.isBiggerOrEqualValue(start) &
                    t.index.isSmallerOrEqualValue(end),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.index)]))
            .get();
    return rows.map((row) => _mapToBookChapter(row)).toList();
  }

  /// 根据索引获取章节（对应原项目 getChapter(bookUrl, index)）
  Future<entity.BookChapter?> getChapterByIndex(
    String bookUrl,
    int index,
  ) async {
    // 对应原项目 BookChapterDao.kt Line 25-26
    // select * from chapters where bookUrl = :bookUrl and `index` = :index
    final row =
        await (select(chapters)
              ..where((t) => t.bookUrl.equals(bookUrl) & t.index.equals(index))
              ..limit(1))
            .getSingleOrNull();
    return row != null ? _mapToBookChapter(row) : null;
  }

  /// 根据标题获取章节（对应原项目 getChapter(bookUrl, title)）
  Future<entity.BookChapter?> getChapterByTitle(
    String bookUrl,
    String title,
  ) async {
    // 对应原项目 BookChapterDao.kt Line 28-29
    // select * from chapters where bookUrl = :bookUrl and `title` = :title
    final row =
        await (select(chapters)
              ..where((t) => t.bookUrl.equals(bookUrl) & t.title.equals(title))
              ..limit(1))
            .getSingleOrNull();
    return row != null ? _mapToBookChapter(row) : null;
  }

  /// 获取章节数量（对应原项目 getChapterCount）
  Future<int> getChapterCount(String bookUrl) async {
    // 对应原项目 BookChapterDao.kt Line 31-32
    // select count(url) from chapters where bookUrl = :bookUrl
    final result =
        await (selectOnly(chapters)
              ..addColumns([chapters.url.count()])
              ..where(chapters.bookUrl.equals(bookUrl)))
            .getSingleOrNull();
    return result?.read(chapters.url.count()) ?? 0;
  }

  // ==================== 插入/更新方法（已合并为统一接口）====================

  /// 插入章节（统一接口，支持单个或批量）
  ///
  /// 对应原项目 BookChapterDao.kt Line 34-35
  /// @Insert(onConflict = OnConflictStrategy.REPLACE)
  Future<void> insertChapter({
    entity.BookChapter? chapter,
    List<entity.BookChapter>? chaptersList,
  }) async {
    await transaction(() async {
      if (chapter != null) {
        // 单个插入
        await into(chapters).insert(
          _chapterToCompanion(chapter),
          mode: InsertMode.insertOrReplace,
        );
      }

      if (chaptersList != null && chaptersList.isNotEmpty) {
        // 批量插入
        for (final ch in chaptersList) {
          await into(chapters).insert(
            _chapterToCompanion(ch),
            mode: InsertMode.insertOrReplace,
          );
        }
      }
    });
  }

  /// 更新章节（对应原项目 update）
  Future<int> updateChapter(entity.BookChapter chapter) async {
    // 对应原项目 BookChapterDao.kt Line 37-38
    // @Update
    return await (update(chapters)..where((tbl) => tbl.url.equals(chapter.url)))
        .write(_chapterToCompanion(chapter));
  }

  // ==================== 删除方法 ====================

  /// 根据书籍URL删除所有章节（对应原项目 delByBook）
  Future<void> deleteByBook(String bookUrl) async {
    // 对应原项目 BookChapterDao.kt Line 40-41
    // delete from chapters where bookUrl = :bookUrl
    await (delete(chapters)..where((tbl) => tbl.bookUrl.equals(bookUrl))).go();
  }

  // ==================== 其他方法 ====================

  /// 更新字数（对应原项目 upWordCount）
  Future<void> upWordCount(String bookUrl, String url, String wordCount) async {
    // 对应原项目 BookChapterDao.kt Line 43-44
    // update chapters set wordCount = :wordCount where bookUrl = :bookUrl and url = :url
    await (update(chapters)
          ..where((tbl) => tbl.bookUrl.equals(bookUrl) & tbl.url.equals(url)))
        .write(ChaptersCompanion(wordCount: Value(wordCount)));
  }

  // ==================== 私有方法 ====================

  /// 将 Drift 行数据映射到 BookChapter 实体
  entity.BookChapter _mapToBookChapter(dynamic row) {
    return entity.BookChapter(
      url: row.url as String,
      bookUrl: row.bookUrl as String,
      title: row.title as String,
      isVolume: (row.isVolume as int) == 1,
      baseUrl: row.baseUrl as String, // 非 nullable
      index: row.index as int,
      isVip: (row.isVip as int) == 1,
      isPay: (row.isPay as int) == 1,
      resourceUrl: row.resourceUrl as String?,
      tag: row.tag as String?,
      start: row.start as int?, // IntColumn? -> int?
      end: row.end as int?, // IntColumn? -> int?
      variable: row.variable as String?,
      wordCount: row.wordCount as String?,
    );
  }

  /// 将 BookChapter 实体转换为 Drift Companion
  ChaptersCompanion _chapterToCompanion(entity.BookChapter chapter) {
    return ChaptersCompanion(
      url: Value(chapter.url),
      bookUrl: Value(chapter.bookUrl),
      title: Value(chapter.title),
      isVolume: Value(chapter.isVolume ? 1 : 0),
      baseUrl: Value(chapter.baseUrl),
      index: Value(chapter.index),
      isVip: Value(chapter.isVip ? 1 : 0),
      isPay: Value(chapter.isPay ? 1 : 0),
      resourceUrl: Value(chapter.resourceUrl),
      tag: Value(chapter.tag),
      start: Value(chapter.start),
      end: Value(chapter.end),
      variable: Value(chapter.variable),
      wordCount: Value(chapter.wordCount),
    );
  }
}
