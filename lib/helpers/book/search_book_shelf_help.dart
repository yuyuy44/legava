/// 把「已加载的发现/搜索结果」批量加入书架
///
/// 对应原项目: help/book/SearchBookShelfHelp.kt
///
/// 上游把存储访问抽成 [Store] 接口，方便单测（内部版
/// `addLoadedBooksToShelf(books, store)` 是纯逻辑）；这里照做，
/// 否则这段「已存在 → 移出 notShelf / 不存在 → 插入 + 排序」的分支
/// 只能靠手点发现页验证。
library;

import 'package:legava/constants/book_type.dart'; // BookType
import 'package:legava/data/entities/book.dart'; // Book
import 'package:legava/data/entities/search_book.dart'; // SearchBook

/// 书架存储访问（对应原项目 SearchBookShelfHelp.Store）
abstract class ShelfStore {
  /// 书架最小 order（对应原项目 bookDao.minOrder）
  Future<int> get minOrder;

  /// 按 书名+作者 查书（对应原项目 bookDao.getBook(name, author)）
  Future<Book?> getBookByNameAuthor(String name, String author);

  /// 按 bookUrl 查书（对应原项目 bookDao.getBook(bookUrl)）
  Future<Book?> getBookByUrl(String bookUrl);

  /// 更新书籍（对应原项目 book.update()）
  Future<void> update(Book book);

  /// 插入书籍；返回 false 表示已存在被忽略（对应原项目 bookDao.insertIgnore）
  Future<bool> insertIgnore(Book book);
}

/// 批量加入结果
class AddToShelfResult {
  const AddToShelfResult({required this.total, required this.added});

  /// 传入的书籍数
  final int total;

  /// 实际加入书架的数量（含「从 notShelf 恢复」的书）
  final int added;

  /// 跳过的数量（已在书架）
  int get skipped => total - added;
}

/// 批量加入书架（纯逻辑，便于单测）
///
/// 行为对齐上游 `addLoadedBooksToShelf(books, store)`：
/// - 已存在且**不在书架**（isNotShelf）→ 移出 notShelf 上架，计入 added；
/// - 已在书架 → 跳过；
/// - 不存在 → `toBook()` 后 insertIgnore，计入 added；
/// - order 为 0 的（新插入/上架）统一排到书架最前。
Future<AddToShelfResult> addLoadedBooksToShelf(
  List<SearchBook> books,
  ShelfStore store,
) async {
  if (books.isEmpty) return const AddToShelfResult(total: 0, added: 0);

  final minOrder = await store.minOrder;
  var added = 0;
  final needsOrder = <Book>[];

  for (final searchBook in books) {
    final existing =
        await store.getBookByNameAuthor(searchBook.name, searchBook.author) ??
        await store.getBookByUrl(searchBook.bookUrl);
    if (existing != null) {
      if (existing.isNotShelf) {
        existing.removeType([BookType.notShelf]);
        if (existing.order == 0) {
          needsOrder.add(existing);
        } else {
          await store.update(existing);
        }
        added++;
      }
      // 已在书架：跳过
      continue;
    }

    final newBook = searchBook.toBook()..removeType([BookType.notShelf]);
    if (await store.insertIgnore(newBook)) {
      added++;
      if (newBook.order == 0) needsOrder.add(newBook);
    }
  }

  // order 为 0 的统一排到书架最前（对应原项目 Line 74-82）
  if (needsOrder.isNotEmpty) {
    var nextOrder = minOrder - needsOrder.length;
    final lastOrder = nextOrder + needsOrder.length - 1;
    if (nextOrder <= 0 && lastOrder >= 0) {
      nextOrder = -needsOrder.length;
    }
    for (final book in needsOrder) {
      book.order = nextOrder++;
      await store.update(book);
    }
  }

  return AddToShelfResult(total: books.length, added: added);
}
