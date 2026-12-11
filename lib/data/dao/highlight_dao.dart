/// HighlightDao - 正文标注（手动划线）的持久化
///
/// 对应原项目: data/dao/BookHighlightDao.kt
library;

import 'package:drift/drift.dart';

import '../app_database_schema.dart';
import '../entities/book_highlight.dart' as bh;

part 'highlight_dao.g.dart';

/// 正文标注 DAO
@DriftAccessor(tables: [Highlights])
class HighlightDao extends DatabaseAccessor<AppDatabase>
    with _$HighlightDaoMixin {
  HighlightDao(super.db);

  /// 全部标注（对应原项目 val all）
  Future<List<bh.BookHighlight>> get all async {
    final rows =
        await (select(highlights)..orderBy([
              (t) => OrderingTerm.asc(t.bookName),
              (t) => OrderingTerm.asc(t.bookAuthor),
              (t) => OrderingTerm.asc(t.chapterIndex),
              (t) => OrderingTerm.asc(t.chapterPos),
              (t) => OrderingTerm.asc(t.time),
            ]))
            .get();
    return rows.map(_mapRow).toList();
  }

  /// 某本书的标注（对应原项目 getByBook）
  Future<List<bh.BookHighlight>> getByBook(String bookUrl) async {
    final rows =
        await (select(highlights)
              ..where((t) => t.bookUrl.equals(bookUrl))
              ..orderBy([
                (t) => OrderingTerm.asc(t.chapterIndex),
                (t) => OrderingTerm.asc(t.chapterPos),
                (t) => OrderingTerm.asc(t.time),
              ]))
            .get();
    return rows.map(_mapRow).toList();
  }

  /// 某本书某章的标注。
  ///
  /// 排版时每章都会调用；按章过滤避免把整本书的标注反复读进内存。
  Future<List<bh.BookHighlight>> getByChapter(
    String bookUrl,
    int chapterIndex,
  ) async {
    final rows =
        await (select(highlights)
              ..where(
                (t) =>
                    t.bookUrl.equals(bookUrl) &
                    t.chapterIndex.equals(chapterIndex),
              )
              ..orderBy([
                (t) => OrderingTerm.asc(t.chapterPos),
                (t) => OrderingTerm.asc(t.time),
              ]))
            .get();
    return rows.map(_mapRow).toList();
  }

  /// 某本书的标注（流式，对应原项目 flowByBook）
  Stream<List<bh.BookHighlight>> watchByBook(String bookUrl) {
    return (select(highlights)
          ..where((t) => t.bookUrl.equals(bookUrl))
          ..orderBy([
            (t) => OrderingTerm.asc(t.chapterIndex),
            (t) => OrderingTerm.asc(t.chapterPos),
            (t) => OrderingTerm.asc(t.time),
          ]))
        .watch()
        .map((rows) => rows.map(_mapRow).toList());
  }

  /// 在章节名 / 原文 / 备注里搜索（对应原项目 flowSearch）
  Future<List<bh.BookHighlight>> search(String bookUrl, String key) async {
    final rows =
        await (select(highlights)
              ..where(
                (t) =>
                    t.bookUrl.equals(bookUrl) &
                    (t.chapterName.contains(key) |
                        t.bookText.contains(key) |
                        t.note.contains(key)),
              )
              ..orderBy([
                (t) => OrderingTerm.asc(t.chapterIndex),
                (t) => OrderingTerm.asc(t.chapterPos),
                (t) => OrderingTerm.asc(t.time),
              ]))
            .get();
    return rows.map(_mapRow).toList();
  }

  /// 插入（对应原项目 insert，冲突替换）
  Future<int> insertHighlight(bh.BookHighlight highlight) =>
      into(highlights).insert(_toCompanion(highlight));

  /// 批量插入（恢复备份用，对应原项目 @Insert(onConflict = REPLACE)）
  ///
  /// 主键是创建时间戳，同一条标注重复恢复时按 time 覆盖。
  ///
  /// 同 [HighlightRuleDao.insertRules] 的理由：显式「先删同主键、再插入」，
  /// 不依赖 drift 的 upsert（它只认主键，语义在这里不够明确）。
  Future<void> insertHighlights(List<bh.BookHighlight> list) async {
    if (list.isEmpty) return;
    await transaction(() async {
      final times = list.map((h) => h.time).toList();
      for (var i = 0; i < times.length; i += 500) {
        final chunk = times.sublist(
          i,
          i + 500 > times.length ? times.length : i + 500,
        );
        await (delete(highlights)..where((t) => t.time.isIn(chunk))).go();
      }
      await batch((b) {
        b.insertAll(highlights, list.map(_toCompanion).toList());
      });
    });
  }

  /// 更新（对应原项目 update）
  Future<bool> updateHighlight(bh.BookHighlight highlight) =>
      update(highlights).replace(_toCompanion(highlight));

  /// 删除（对应原项目 delete）
  Future<int> deleteHighlight(bh.BookHighlight highlight) =>
      (delete(highlights)..where((t) => t.time.equals(highlight.time))).go();

  /// 钉住标题长度（对应原项目 pinLayoutTitleLength）
  ///
  /// 只更新**尚未记录**的行（`layout_title_length < 0`）：标题长度是创建
  /// 那一刻的事实，后续重排不该改写它。
  Future<int> pinLayoutTitleLength(
    String bookUrl,
    String chapterUrl,
    int layoutTitleLength,
  ) =>
      (update(highlights)..where(
            (t) =>
                t.bookUrl.equals(bookUrl) &
                t.chapterUrl.equals(chapterUrl) &
                t.layoutTitleLength.isSmallerThanValue(0),
          ))
          .write(
            HighlightsCompanion(layoutTitleLength: Value(layoutTitleLength)),
          );

  /// 补齐章节归属（对应原项目 bindChapterUrl）
  ///
  /// 只补 chapterUrl 为空的行，用于把旧备份里的标注挂到当前章节上。
  Future<int> bindChapterUrl(List<int> times, String chapterUrl) =>
      (update(highlights)
            ..where((t) => t.time.isIn(times) & t.chapterUrl.equals('')))
          .write(HighlightsCompanion(chapterUrl: Value(chapterUrl)));

  /// 同步书名与作者（对应原项目 updateBookMetadata）
  Future<int> updateBookMetadata(
    String bookUrl,
    String bookName,
    String bookAuthor,
  ) => (update(highlights)..where((t) => t.bookUrl.equals(bookUrl))).write(
    HighlightsCompanion(
      bookName: Value(bookName),
      bookAuthor: Value(bookAuthor),
    ),
  );

  bh.BookHighlight _mapRow(BookHighlightRow row) => bh.BookHighlight(
    time: row.time,
    bookUrl: row.bookUrl,
    chapterUrl: row.chapterUrl,
    bookName: row.bookName,
    bookAuthor: row.bookAuthor,
    chapterIndex: row.chapterIndex,
    chapterPos: row.chapterPos,
    chapterPosEnd: row.chapterPosEnd,
    layoutTitleLength: row.layoutTitleLength,
    chapterName: row.chapterName,
    bookText: row.bookText,
    style: row.style,
    note: row.note,
  );

  HighlightsCompanion _toCompanion(bh.BookHighlight h) =>
      HighlightsCompanion.insert(
        time: Value(h.time),
        bookUrl: Value(h.bookUrl),
        chapterUrl: Value(h.chapterUrl),
        bookName: Value(h.bookName),
        bookAuthor: Value(h.bookAuthor),
        chapterIndex: Value(h.chapterIndex),
        chapterPos: Value(h.chapterPos),
        chapterPosEnd: Value(h.chapterPosEnd),
        layoutTitleLength: Value(h.layoutTitleLength),
        chapterName: Value(h.chapterName),
        bookText: Value(h.bookText),
        style: Value(h.style),
        note: Value(h.note),
      );
}
