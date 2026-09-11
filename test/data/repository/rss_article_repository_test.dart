import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/data/app_database_schema.dart' hide RssArticle;
import 'package:legava_flutter/data/dao/rss_article_dao.dart';
import 'package:legava_flutter/data/entities/rss_article.dart';
import 'package:legava_flutter/data/repository/rss_article_repository.dart';

AppDatabase createTestDb() => AppDatabase(NativeDatabase.memory());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late RssArticleRepository repo;

  setUp(() {
    db = createTestDb();
    repo = RssArticleRepository(dao: RssArticleDao(db));
  });

  tearDown(() async {
    await db.close();
  });

  RssArticle art(
    String origin,
    String link, {
    String title = 't',
    String sort = 's',
  }) =>
      RssArticle(origin: origin, link: link, title: title, sort: sort);

  group('查询', () {
    test('find 按 源+链接 命中', () async {
      await repo.insert(article: art('o1', 'l1', title: 'hello'));
      expect((await repo.find('o1', 'l1'))?.title, 'hello');
      expect(await repo.find('o1', 'missing'), isNull);
    });

    test('watchByOriginSort 在插入后推送', () async {
      final emitted = <int>[];
      final sub = repo.watchByOriginSort('o1', 's').listen((list) => emitted.add(list.length));

      await repo.insert(article: art('o1', 'l1'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await sub.cancel();

      expect(emitted.last, 1);
    });
  });

  group('写入', () {
    test('insert 单条与批量', () async {
      await repo.insert(article: art('o1', 'l1'));
      await repo.insert(articleList: [art('o1', 'l2'), art('o2', 'l1')]);
      expect(await repo.find('o1', 'l1'), isNotNull);
      expect(await repo.find('o2', 'l1'), isNotNull);
    });

    test('update 修改标题', () async {
      await repo.insert(article: art('o1', 'l1', title: 'old'));
      await repo.update(article: art('o1', 'l1', title: 'new'));
      expect((await repo.find('o1', 'l1'))?.title, 'new');
    });

    test('removeByOrigin 删除整源文章', () async {
      await repo.insert(articleList: [art('o1', 'l1'), art('o1', 'l2')]);
      await repo.removeByOrigin('o1');
      expect(await repo.find('o1', 'l1'), isNull);
    });

    test('updateOrigin 迁移文章到新源', () async {
      await repo.insert(article: art('o1', 'l1'));
      await repo.updateOrigin('o2', 'o1');
      expect(await repo.find('o1', 'l1'), isNull);
      expect((await repo.find('o2', 'l1'))?.origin, 'o2');
    });
  });
}
