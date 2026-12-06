/// BookMemoDao - 使用 Drift ORM 实现
///
/// 对应原项目 `data/dao/BookMemoDao.kt`
library;

import 'package:drift/drift.dart';

import '../app_database_schema.dart';
import '../entities/book_memo.dart' as m;

part 'book_memo_dao.g.dart';

/// 书籍备忘录 DAO
///
/// 上游语义（BookMemoDao.kt）：
/// - 主键 bookUrl，一本书一条
/// - `save` 先校验书仍在书架（`hasBook`），否则抛错；
/// - `save` 的 updatedAt 单调递增（`maxOf(now, previous + 1)`），
///   清空时也写空 content 的带时间戳记录，防止旧备份把旧文本恢复回来；
/// - `restore` 只接受「书存在 且 备份里的 updatedAt 比现有更新」的条目。
@DriftAccessor(tables: [BookMemos])
class BookMemoDao extends DatabaseAccessor<AppDatabase>
    with _$BookMemoDaoMixin {
  BookMemoDao(super.db);

  m.BookMemo _toEntity(BookMemoRow row) => m.BookMemo(
    bookUrl: row.bookUrl,
    content: row.content,
    updatedAt: row.updatedAt,
  );

  /// 读取单本书的备忘录（对应上游 get）
  Future<m.BookMemo?> get(String bookUrl) async {
    final row = await (select(
      bookMemos,
    )..where((tbl) => tbl.bookUrl.equals(bookUrl))).getSingleOrNull();
    return row == null ? null : _toEntity(row);
  }

  /// 监听单本书的备忘录（对应上游 flow）
  Stream<m.BookMemo?> flow(String bookUrl) {
    return (select(bookMemos)..where((tbl) => tbl.bookUrl.equals(bookUrl)))
        .watchSingleOrNull()
        .map((row) => row == null ? null : _toEntity(row));
  }

  /// 所有仍在书架中的备忘录（对应上游 all 的 inner join books）
  ///
  /// 上游 SQL：`select book_memos.* from book_memos inner join books using (bookUrl)`
  /// 用于备份导出：书架里已删掉的书，其备忘录不再导出。
  Future<List<m.BookMemo>> get all async {
    final rows = await customSelect(
      'SELECT book_memos.book_url, book_memos.content, book_memos.updated_at '
      'FROM book_memos INNER JOIN books '
      'ON book_memos.book_url = books.book_url',
    ).get();
    return rows
        .map(
          (row) => m.BookMemo(
            bookUrl: row.read<String>('book_url'),
            content: row.read<String>('content'),
            updatedAt: row.read<int>('updated_at'),
          ),
        )
        .toList();
  }

  /// 书是否仍在书架（对应上游 hasBook）
  Future<bool> hasBook(String bookUrl) async {
    final row = await customSelect(
      'SELECT EXISTS(SELECT 1 FROM books WHERE book_url = ?) AS ok',
      variables: [Variable.withString(bookUrl)],
    ).getSingle();
    return row.read<bool>('ok');
  }

  /// 保存备忘录（对应上游 save）
  ///
  /// [content] 为空表示清空：仍然写一条记录，让 updatedAt 前进，
  /// 避免之后恢复旧备份时把旧文本又写回来。
  Future<m.BookMemo> save(String bookUrl, String content) async {
    if (!await hasBook(bookUrl)) {
      throw StateError("The memo's book no longer exists");
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final previous = await get(bookUrl);
    final updatedAt = now > (previous?.updatedAt ?? 0) + 1
        ? now
        : (previous?.updatedAt ?? 0) + 1;

    await into(bookMemos).insertOnConflictUpdate(
      BookMemosCompanion.insert(
        bookUrl: bookUrl,
        content: Value(content),
        updatedAt: updatedAt,
      ),
    );
    return m.BookMemo(bookUrl: bookUrl, content: content, updatedAt: updatedAt);
  }

  /// 恢复备份里的备忘录（对应上游 restore）
  ///
  /// 只恢复「书仍存在」且「备份比现有更新」的条目；
  /// 现有记录不存在时以 -1 作为基准，因此任何备份都能写入。
  Future<void> restore(List<m.BookMemo> memos) async {
    final currentByUrl = {for (final memo in await all) memo.bookUrl: memo};
    final restorable = memos.where((memo) {
      if (memo.bookUrl.isEmpty) return false;
      final current = currentByUrl[memo.bookUrl];
      // `all` 已 INNER JOIN books，未出现在其中的备忘录对应书已删除。
      return current != null && memo.updatedAt > current.updatedAt;
    }).toList();
    if (restorable.isEmpty) return;

    await transaction(() async {
      await batch((b) {
        b.insertAllOnConflictUpdate(
          bookMemos,
          restorable
              .map(
                (memo) => BookMemosCompanion.insert(
                  bookUrl: memo.bookUrl,
                  content: Value(memo.content),
                  updatedAt: memo.updatedAt,
                ),
              )
              .toList(),
        );
      });
    });
  }

  /// 删除单本书的备忘录（对应上游 deleteMemo，供 BookDao 级联调用）
  Future<void> deleteByBook(String bookUrl) async {
    await (delete(bookMemos)..where((tbl) => tbl.bookUrl.equals(bookUrl))).go();
  }

  /// 批量删除（对应上游 BookDao.kt:423 的 `delete from book_memos where bookUrl in (...)`）
  Future<void> deleteByBooks(List<String> bookUrls) async {
    if (bookUrls.isEmpty) return;
    await (delete(bookMemos)..where((tbl) => tbl.bookUrl.isIn(bookUrls))).go();
  }

  /// 换源时把旧书的备忘录迁到新 bookUrl（对应上游 copyNewerMemo）
  ///
  /// 只在新记录不存在或旧记录更新时迁移，避免覆盖用户在新书上写的备忘录。
  Future<void> copyNewerMemo(String oldBookUrl, String newBookUrl) async {
    if (oldBookUrl == newBookUrl) return;
    final source = await get(oldBookUrl);
    if (source == null) return;
    final target = await get(newBookUrl);
    if (source.updatedAt <= (target?.updatedAt ?? -1)) return;
    await into(bookMemos).insertOnConflictUpdate(
      BookMemosCompanion.insert(
        bookUrl: newBookUrl,
        content: Value(source.content),
        updatedAt: source.updatedAt,
      ),
    );
  }
}
