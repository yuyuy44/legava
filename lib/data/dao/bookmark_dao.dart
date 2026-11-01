/// BookmarkDao - 使用 Drift ORM 实现
///
/// 对应原项目的 BookmarkDao.kt
library;

import 'package:drift/drift.dart';

import '../app_database_schema.dart';
import '../entities/bookmark.dart' as b;

part 'bookmark_dao.g.dart';

/// BookmarkDao 使用 Drift 实现
@DriftAccessor(tables: [Bookmarks])
class BookmarkDao extends DatabaseAccessor<AppDatabase>
    with _$BookmarkDaoMixin {
  BookmarkDao(super.db);

  // ==================== 核心查询方法 ====================

  /// 获取所有书签（对应原项目 val all）
  ///
  /// 对应原项目 BookmarkDao.kt Line 16:
  /// @get:Query("select * from bookmarks order by bookName collate localized, bookAuthor collate localized, chapterIndex, chapterPos")
  /// val all: List< Bookmark >
  Future<List<b.Bookmark>> get all async {
    // 对应原项目 BookmarkDao.kt Line 11-16
    // select * from bookmarks order by bookName collate localized, bookAuthor collate localized, chapterIndex, chapterPos
    final rows =
        await (select(bookmarks)..orderBy([
              (t) => OrderingTerm.asc(t.bookName),
              (t) => OrderingTerm.asc(t.bookAuthor),
              (t) => OrderingTerm.asc(t.chapterIndex),
              (t) => OrderingTerm.asc(t.chapterPos),
            ]))
            .get();
    return rows.map((row) => _mapToBookmark(row)).toList();
  }

  /// 根据书名和作者获取书签列表（对应原项目 getByBook）
  Future<List<b.Bookmark>> getByBook(String bookName, String bookAuthor) async {
    // 对应原项目 BookmarkDao.kt Line 36-41
    // select * from bookmarks where bookName = :bookName and bookAuthor = :bookAuthor order by chapterIndex
    final rows =
        await (select(bookmarks)
              ..where(
                (t) =>
                    t.bookName.equals(bookName) &
                    t.bookAuthor.equals(bookAuthor),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.chapterIndex)]))
            .get();
    return rows.map((row) => _mapToBookmark(row)).toList();
  }

  /// 搜索书签（普通查询版本）（对应原项目 search）
  Future<List<b.Bookmark>> search(
    String bookName,
    String bookAuthor,
    String key,
  ) async {
    // 对应原项目 BookmarkDao.kt Line 43-49
    // SELECT * FROM bookmarks where bookName = :bookName and bookAuthor = :bookAuthor
    // and chapterName like '%'||:key||'%' or content like '%'||:key||'%'
    // order by chapterIndex
    final rows =
        await (select(bookmarks)
              ..where(
                (t) =>
                    t.bookName.equals(bookName) &
                    t.bookAuthor.equals(bookAuthor) &
                    (t.chapterName.like('%$key%') | t.content.like('%$key%')),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.chapterIndex)]))
            .get();
    return rows.map((row) => _mapToBookmark(row)).toList();
  }

  // ==================== 插入/更新/删除方法 ====================

  /// 插入书签（对应原项目 insert）
  ///
  /// 支持单个插入和批量插入：
  /// - 单个插入：insertBookmark(bookmark: bookmark1)
  /// - 批量插入：insertBookmark(bookmarks: [bookmark1, bookmark2])
  /// - 同时传入：insertBookmark(bookmark: b1, bookmarks: [b2, b3]) - 都执行
  Future<void> insertBookmark({
    b.Bookmark? bookmark,
    List<b.Bookmark>? bookmarks,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Transaction）
    await transaction(() async {
      if (bookmark != null) {
        // 单个插入
        // 对应原项目 BookmarkDao.kt Line 51-52
        // @Insert(onConflict = OnConflictStrategy.REPLACE)
        await into(this.bookmarks).insert(
          _bookmarkToCompanion(bookmark),
          mode: InsertMode.insertOrReplace,
        );
      }

      if (bookmarks != null && bookmarks.isNotEmpty) {
        // 批量插入
        await batch((b) {
          b.insertAllOnConflictUpdate(
            this.bookmarks,
            bookmarks.map((b) => _bookmarkToCompanion(b)).toList(),
          );
        });
      }
    });
  }

  /// 同步书签的书名与作者（对应原项目 BookmarkDao.renameBook）
  ///
  /// 书签以「书名 + 作者」作为归属键，书籍改名后必须一起改，否则书签会丢。
  Future<int> renameBook(
    String oldName,
    String oldAuthor,
    String newName,
    String newAuthor,
  ) {
    return (update(bookmarks)..where(
          (t) => t.bookName.equals(oldName) & t.bookAuthor.equals(oldAuthor),
        ))
        .write(
          BookmarksCompanion(
            bookName: Value(newName),
            bookAuthor: Value(newAuthor),
          ),
        );
  }

  /// 更新书签（对应原项目 update）
  Future<int> updateBookmark(b.Bookmark bookmark) async {
    // 对应原项目 BookmarkDao.kt Line 54-55
    // @Update
    return await (update(bookmarks)
          ..where((tbl) => tbl.time.equals(bookmark.time)))
        .write(_bookmarkToCompanion(bookmark));
  }

  /// 删除书签（对应原项目 delete）
  ///
  /// 支持单个删除和批量删除：
  /// - 单个删除：deleteBookmark(bookmark: bookmark1)
  /// - 批量删除：deleteBookmark(bookmarks: [bookmark1, bookmark2])
  /// - 同时传入：deleteBookmark(bookmark: b1, bookmarks: [b2, b3]) - 都执行
  Future<void> deleteBookmark({
    b.Bookmark? bookmark,
    List<b.Bookmark>? bookmarks,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Transaction）
    await transaction(() async {
      if (bookmark != null) {
        // 单个删除
        // 对应原项目 BookmarkDao.kt Line 57-58
        // @Delete
        await (delete(
          this.bookmarks,
        )..where((tbl) => tbl.time.equals(bookmark.time))).go();
      }

      if (bookmarks != null && bookmarks.isNotEmpty) {
        // 批量删除
        await batch((b) {
          for (final item in bookmarks) {
            b.delete(this.bookmarks, _bookmarkToCompanion(item));
          }
        });
      }
    });
  }

  // ==================== 流式查询方法（使用 Drift watch()）====================

  /// 流式获取所有书签（对应原项目 flowAll）
  Stream<List<b.Bookmark>> flowAll() {
    // 对应原项目 BookmarkDao.kt Line 18-19
    // select * from bookmarks order by bookName collate localized, bookAuthor collate localized, chapterIndex, chapterPos
    return (select(bookmarks)..orderBy([
          (t) => OrderingTerm.asc(t.bookName),
          (t) => OrderingTerm.asc(t.bookAuthor),
          (t) => OrderingTerm.asc(t.chapterIndex),
          (t) => OrderingTerm.asc(t.chapterPos),
        ]))
        .watch()
        .map((rows) => rows.map((row) => _mapToBookmark(row)).toList());
  }

  /// 流式获取指定书籍的书签（对应原项目 flowByBook）
  Stream<List<b.Bookmark>> flowByBook(String bookName, String bookAuthor) {
    // 对应原项目 BookmarkDao.kt Line 21-26
    // select * from bookmarks where bookName = :bookName and bookAuthor = :bookAuthor order by chapterIndex
    return (select(bookmarks)
          ..where(
            (t) =>
                t.bookName.equals(bookName) & t.bookAuthor.equals(bookAuthor),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.chapterIndex)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToBookmark(row)).toList());
  }

  /// 流式搜索书签（对应原项目 flowSearch）
  Stream<List<b.Bookmark>> flowSearch(
    String bookName,
    String bookAuthor,
    String key,
  ) {
    // 对应原项目 BookmarkDao.kt Line 28-34
    // SELECT * FROM bookmarks where bookName = :bookName and bookAuthor = :bookAuthor
    // and chapterName like '%'||:key||'%' or content like '%'||:key||'%'
    // order by chapterIndex
    return (select(bookmarks)
          ..where(
            (t) =>
                t.bookName.equals(bookName) &
                t.bookAuthor.equals(bookAuthor) &
                (t.chapterName.like('%$key%') | t.content.like('%$key%')),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.chapterIndex)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToBookmark(row)).toList());
  }

  // ==================== 私有方法 ====================

  /// 将 Drift 行数据映射到 Bookmark 实体
  b.Bookmark _mapToBookmark(dynamic row) {
    return b.Bookmark(
      time: row.time as int,
      bookName: row.bookName as String,
      bookAuthor: row.bookAuthor as String,
      chapterIndex: row.chapterIndex as int,
      chapterPos: row.chapterPos as int,
      chapterName: row.chapterName as String,
      bookText: row.bookText as String,
      content: row.content as String,
    );
  }

  /// 将 Bookmark 实体转换为 Drift Companion
  BookmarksCompanion _bookmarkToCompanion(b.Bookmark bookmark) {
    return BookmarksCompanion(
      time: Value(bookmark.time),
      bookName: Value(bookmark.bookName),
      bookAuthor: Value(bookmark.bookAuthor),
      chapterIndex: Value(bookmark.chapterIndex),
      chapterPos: Value(bookmark.chapterPos),
      chapterName: Value(bookmark.chapterName),
      bookText: Value(bookmark.bookText),
      content: Value(bookmark.content),
    );
  }
}
