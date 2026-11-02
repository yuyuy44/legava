/// BookChapterDao - 使用 Drift ORM 实现
///
/// 对应原项目的 BookChapterDao.kt
library;

import 'package:drift/drift.dart';

import '../app_database_schema.dart';
import '../entities/book_chapter.dart';

part 'book_chapter_dao.g.dart';

/// BookChapterDao 使用 Drift 实现
@DriftAccessor(tables: [Chapters])
class BookChapterDao extends DatabaseAccessor<AppDatabase>
    with _$BookChapterDaoMixin {
  BookChapterDao(super.db);

  // ==================== 查询方法 ====================

  /// 搜索章节（对应原项目 search(bookUrl, key)）
  Future<List<BookChapter>> search(String bookUrl, String key) async {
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
  Future<List<BookChapter>> searchWithRange(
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
  Future<List<BookChapter>> getChapterList(String bookUrl) async {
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
  Future<List<BookChapter>> getChapterListWithRange(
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
  Future<BookChapter?> getChapterByIndex(String bookUrl, int index) async {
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
  Future<BookChapter?> getChapterByTitle(String bookUrl, String title) async {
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
  ///
  /// **必须使用 InsertMode.insertOrReplace（REPLACE 语义）**：
  /// chapters 表存在 UNIQUE(bookUrl, index) 约束（对齐原项目
  /// BookChapter.kt 的 indices）。当重排章节索引（如 reverseToc 反转目录）
  /// 时，新索引会与既有行临时冲突。UPSERT（insertAllOnConflictUpdate）的
  /// DO UPDATE 无法解决"更新目标索引已被占用"的二阶冲突，会抛出
  /// UNIQUE constraint failed；而 REPLACE 会先删除冲突行再插入，
  /// 由于重排列表包含全部章节，被删除的行会在后续插入中恢复，最终状态正确。
  /// 这与原项目 OnConflictStrategy.REPLACE 行为完全一致。
  Future<void> insertChapter({
    BookChapter? chapter,
    List<BookChapter>? chaptersList,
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
        // 批量插入（使用 batch 提升性能）
        // 对齐原项目 @Insert(onConflict = REPLACE)，使用 insertOrReplace
        await batch((b) {
          b.insertAll(
            chapters,
            chaptersList.map((ch) => _chapterToCompanion(ch)).toList(),
            mode: InsertMode.insertOrReplace,
          );
        });
      }
    });
  }

  /// 批量插入章节（使用 batch 提高速度，createInBackground 下不会死锁）
  ///
  /// 同 [insertChapter]，使用 insertOrReplace 对齐原项目 REPLACE 语义，
  /// 确保 UNIQUE(bookUrl, index) 约束下重排索引不会失败。
  Future<void> insertChaptersDirect(List<BookChapter> chaptersList) async {
    if (chaptersList.isEmpty) return;
    await batch((b) {
      b.insertAll(
        chapters,
        chaptersList.map((ch) => _chapterToCompanion(ch)).toList(),
        mode: InsertMode.insertOrReplace,
      );
    });
  }

  /// 更新章节（对应原项目 update）
  Future<int> updateChapter(BookChapter chapter) async {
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

  /// 批量按书籍URL删除所有章节
  ///
  /// 供批量删书等场景使用：此前调用方在循环里逐条调用 [deleteByBook]，
  /// 每次都是一条独立的 SQL。改为单条 `bookUrl IN (...)` 后，N 次查询降为 1 次。
  Future<void> deleteByBooks(List<String> bookUrls) async {
    final urls = bookUrls.where((e) => e.isNotEmpty).toList(growable: false);
    if (urls.isEmpty) return;
    await (delete(chapters)..where((tbl) => tbl.bookUrl.isIn(urls))).go();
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

  /// 将 Drift Chapter 数据类映射到 BookChapter 实体
  BookChapter _mapToBookChapter(Chapter chapter) {
    return BookChapter(
      url: chapter.url,
      bookUrl: chapter.bookUrl,
      title: chapter.title,
      isVolume: chapter.isVolume == 1,
      baseUrl: chapter.baseUrl,
      index: chapter.index,
      isVip: chapter.isVip == 1,
      isPay: chapter.isPay == 1,
      resourceUrl: chapter.resourceUrl,
      tag: chapter.tag,
      start: chapter.start,
      end: chapter.end,
      variable: chapter.variable,
      wordCount: chapter.wordCount,
      imgUrl: chapter.imgUrl,
      startFragmentId: chapter.startFragmentId,
      endFragmentId: chapter.endFragmentId,
    );
  }

  /// 将 BookChapter 实体转换为 Drift Companion
  ChaptersCompanion _chapterToCompanion(BookChapter chapter) {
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
      // D-P1-1 新增列：章节配图（标题段评图 / 视频封面），此前漏了映射
      imgUrl: Value(chapter.imgUrl),
      // EPUB 的 fragment 定位（写不进库会丢阅读位置）
      startFragmentId: Value(chapter.startFragmentId),
      endFragmentId: Value(chapter.endFragmentId),
    );
  }
}
