import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/data/app_database_schema.dart' hide BookSource, SearchBook;
import 'package:legava_flutter/data/dao/book_source_dao.dart';
import 'package:legava_flutter/data/dao/search_book_dao.dart';
import 'package:legava_flutter/data/entities/book_source.dart';
import 'package:legava_flutter/data/entities/search_book.dart';
import 'package:legava_flutter/data/repository/search_book_repository.dart';

AppDatabase createTestDb() => AppDatabase(NativeDatabase.memory());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late SearchBookRepository repo;
  late BookSourceDao sourceDao;

  setUp(() {
    db = createTestDb();
    repo = SearchBookRepository(dao: SearchBookDao(db));
    sourceDao = BookSourceDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  SearchBook sb(
    String url, {
    String name = 'n',
    String author = 'a',
    String origin = 'o',
    String? coverUrl,
  }) =>
      SearchBook(
        bookUrl: url,
        name: name,
        author: author,
        origin: origin,
        coverUrl: coverUrl,
      );

  group('查询', () {
    test('findByUrl / findFirstByNameAuthor（需匹配书源）', () async {
      await sourceDao.insertBookSource(bookSource: BookSource(bookSourceUrl: 'o'));
      await repo.insert(searchBook: sb('u1', name: 'n', author: 'a', origin: 'o'));

      expect((await repo.findByUrl('u1'))?.name, 'n');
      expect((await repo.findFirstByNameAuthor('n', 'a'))?.bookUrl, 'u1');
      expect(await repo.findByUrl('missing'), isNull);
      // 无对应书源时跨表 JOIN 返回空
      expect(await repo.findFirstByNameAuthor('x', 'y'), isNull);
    });

    test('changeSourceByGroup 返回候选列表', () async {
      expect(await repo.changeSourceByGroup('n', 'a', 'g1'), isA<List>());
    });

    test('getEnableHasCover 需书源启用且有封面', () async {
      await sourceDao.insertBookSource(bookSource: BookSource(bookSourceUrl: 'o'));
      await repo.insert(
        searchBook: sb('u1', name: 'n', author: 'a', origin: 'o', coverUrl: 'c'),
      );
      expect(await repo.getEnableHasCover('n', 'a'), hasLength(1));
    });
  });

  group('写入', () {
    test('insert 单条与批量', () async {
      await repo.insert(searchBook: sb('u1'));
      await repo.insert(searchBookList: [sb('u2'), sb('u3')]);
      expect(await repo.findByUrl('u3'), isNotNull);
    });

    test('update 修改书源', () async {
      await repo.insert(searchBook: sb('u1', origin: 'old'));
      await repo.update(searchBook: sb('u1', origin: 'new'));
      expect((await repo.findByUrl('u1'))?.origin, 'new');
    });

    test('clear 按书名作者清空', () async {
      await repo.insert(searchBook: sb('u1', name: 'n', author: 'a'));
      await repo.clear('n', 'a');
      expect(await repo.findByUrl('u1'), isNull);
    });

    test('removeByOrigin 按书源删除', () async {
      await repo.insert(searchBook: sb('u1', origin: 'o'));
      await repo.removeByOrigin('o');
      expect(await repo.findByUrl('u1'), isNull);
    });
  });
}
