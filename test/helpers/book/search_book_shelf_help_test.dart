import 'package:flutter_test/flutter_test.dart';
import 'package:legava/constants/book_type.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/search_book.dart';
import 'package:legava/helpers/book/search_book_shelf_help.dart';

/// 对应上游 SearchBookShelfHelpTest：批量加入书架的去重 / 上架 / 排序规则。
///
/// 存储用内存 fake，覆盖三条关键分支：
/// - 已存在且不在书架 → 恢复上架（计入 added）
/// - 已在书架 → 跳过
/// - 不存在 → 插入，order 为 0 的统一排到书架最前
void main() {
  SearchBook sb(String name, {String author = '', String url = ''}) =>
      SearchBook(
        name: name,
        author: author,
        bookUrl: url.isEmpty ? 'https://x/$name' : url,
      );

  group('addLoadedBooksToShelf', () {
    test('空列表直接返回零', () async {
      final store = _FakeStore();
      final result = await addLoadedBooksToShelf(const [], store);
      expect(result.total, 0);
      expect(result.added, 0);
      expect(result.skipped, 0);
      expect(store.books, isEmpty);
    });

    test('新书入库且默认排到书架最前', () async {
      // minOrder=0（书架为空）时 nextOrder = 0-2 = -2，直接为负 → 从 -2 起排
      final store = _FakeStore(minOrder: 0);
      final result = await addLoadedBooksToShelf([sb('甲'), sb('乙')], store);
      expect(result.added, 2);
      expect(result.skipped, 0);
      expect(store.orders['甲'], -2);
      expect(store.orders['乙'], -1);
    });

    test('已在书架的书跳过，不计入 added', () async {
      final store = _FakeStore(minOrder: 0)
        ..addExisting(_book('甲', author: '', order: 5));
      final result = await addLoadedBooksToShelf([sb('甲')], store);
      expect(result.added, 0);
      expect(result.skipped, 1);
      // 已在书架的书不被改写 order
      expect(store.orders['甲'], 5);
    });

    test('存在但不在书架（notShelf）的书恢复上架，计入 added', () async {
      final store = _FakeStore(minOrder: 0)
        ..addExisting(_book('甲', author: '', order: 7, notShelf: true));
      final result = await addLoadedBooksToShelf([sb('甲')], store);
      expect(result.added, 1);
      expect(result.skipped, 0);
      // order 非 0：直接 update，不参与重排
      expect(store.orders['甲'], 7);
      expect(store.existing.single.isNotShelf, isFalse);
    });

    test('同批里去重：同书两次只加一次', () async {
      final store = _FakeStore(minOrder: 0);
      final result = await addLoadedBooksToShelf([sb('甲'), sb('甲')], store);
      // 第一本插入；第二本查重命中，已在书架 → 跳过
      expect(result.added, 1);
      expect(result.skipped, 1);
    });

    test('按 bookUrl 也能查重', () async {
      final store = _FakeStore(minOrder: 0)
        ..addExisting(
          _book('别的书名', author: '', order: 1, bookUrl: 'https://x/甲'),
        );
      final result = await addLoadedBooksToShelf([sb('甲')], store);
      expect(result.added, 0, reason: 'bookUrl 相同应判为已在书架');
      expect(result.skipped, 1);
    });

    test('按 书名+作者 查重', () async {
      final store = _FakeStore(minOrder: 0)
        ..addExisting(_book('甲', author: '鲁迅', order: 2));
      final result = await addLoadedBooksToShelf([
        sb('甲', author: '鲁迅', url: 'https://other/甲'),
      ], store);
      expect(result.added, 0);
      expect(result.skipped, 1);
    });

    test('恢复上架且 order 为 0 的书参与最前排重', () async {
      final store = _FakeStore(minOrder: 0)
        ..addExisting(_book('甲', author: '', order: 0, notShelf: true));
      final result = await addLoadedBooksToShelf([sb('甲'), sb('乙')], store);
      expect(result.added, 2);
      // 两本 order 都为 0 → 一起从 -2 开始排
      expect(store.orders['甲'], -2);
      expect(store.orders['乙'], -1);
    });
  });
}

Book _book(
  String name, {
  required String author,
  required int order,
  String bookUrl = '',
  bool notShelf = false,
}) {
  final book = Book(
    name: name,
    author: author,
    bookUrl: bookUrl.isEmpty ? 'https://x/$name' : bookUrl,
    origin: 'https://origin',
  );
  book.origin = book.origin;
  book.order = order;
  if (notShelf) book.addType([BookType.notShelf]);
  return book;
}

/// 内存版 [ShelfStore]
class _FakeStore implements ShelfStore {
  _FakeStore({this._minOrder = 0});

  final int _minOrder;

  @override
  Future<int> get minOrder async => _minOrder;

  final List<Book> existing = <Book>[];
  final List<Book> books = <Book>[];
  final Map<String, int> orders = <String, int>{};

  void _touch(Book book) => orders[book.name] = book.order;

  void addExisting(Book book) {
    existing.add(book);
    _touch(book);
  }

  @override
  Future<Book?> getBookByNameAuthor(String name, String author) async {
    for (final book in existing) {
      if (book.name == name && book.author == author) return book;
    }
    for (final book in books) {
      if (book.name == name && book.author == author) return book;
    }
    return null;
  }

  @override
  Future<Book?> getBookByUrl(String bookUrl) async {
    for (final book in [...existing, ...books]) {
      if (book.bookUrl == bookUrl) return book;
    }
    return null;
  }

  @override
  Future<void> update(Book book) async => _touch(book);

  @override
  Future<bool> insertIgnore(Book book) async {
    final same =
        await getBookByNameAuthor(book.name, book.author) ??
        await getBookByUrl(book.bookUrl);
    if (same != null) return false;
    books.add(book);
    _touch(book);
    return true;
  }
}
