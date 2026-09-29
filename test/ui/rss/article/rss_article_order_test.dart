import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/app_database_schema.dart' hide RssArticle;
import 'package:legava/data/dao/rss_article_dao.dart';
import 'package:legava/data/entities/rss_article.dart';
import 'package:legava/ui/rss/article/rss_articles_view_model.dart';

AppDatabase createTestDb() => AppDatabase(NativeDatabase.memory());

RssArticle _article(String origin, String sort, String link) => RssArticle(
      origin: origin,
      sort: sort,
      link: link,
      title: link,
      order: 0,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('assignArticleOrder（对应原项目 order-- 后置自减）', () {
    test('按后置自减分配，返回推进到「本次最后一条之下」', () {
      final articles = List.generate(4, (i) => _article('o', 's', 'l$i'));

      final next = assignArticleOrder(articles, 1000);

      expect(articles.map((a) => a.order).toList(), [1000, 999, 998, 997]);
      // 关键不变式：next 必须严格小于本次最小 order，
      // 否则 clearOld(origin, sort, next) 会把本次数据当成旧数据删掉
      expect(next, 996);
      expect(next < articles.last.order, isTrue);
    });

    test('空列表不推进', () {
      expect(assignArticleOrder([], 1000), 1000);
    });
  });

  group('loadArticles 的 order + clearOld 配合', () {
    late AppDatabase db;
    late RssArticleDao dao;

    setUp(() {
      db = createTestDb();
      dao = RssArticleDao(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('本次 n 条全部保留（修复点）', () async {
      const origin = 'https://news-at.zhihu.com/api/4/stories/before/';
      const sort = '全部';

      // 复现 loadArticles：先取时间戳，再分配，最后用推进后的 order 清旧
      var order = 1000000;
      final articles = List.generate(4, (i) => _article(origin, sort, 'l$i'));
      order = assignArticleOrder(articles, order);

      await dao.insertRssArticle(articleList: articles);
      await dao.clearOld(origin, sort, order);

      final left = await dao.flowByOriginSort(origin, sort).first;
      expect(left.length, 4, reason: '本次 4 条不应被 clearOld 删掉任何一条');
    });

    test('上一批（真正更旧的）数据会被清掉', () async {
      const origin = 'o';
      const sort = 's';

      // 第一批：时间更早
      var order1 = 1000;
      final first = List.generate(4, (i) => _article(origin, sort, 'a$i'));
      order1 = assignArticleOrder(first, order1);
      await dao.insertRssArticle(articleList: first);

      // 第二批：时间更新
      var order2 = 2000;
      final second = List.generate(4, (i) => _article(origin, sort, 'b$i'));
      order2 = assignArticleOrder(second, order2);
      await dao.insertRssArticle(articleList: second);
      await dao.clearOld(origin, sort, order2);

      final left = await dao.flowByOriginSort(origin, sort).first;
      expect(left.length, 4);
      expect(left.every((a) => a.link.startsWith('b')), isTrue,
          reason: '刷新后只应保留最新一批');
    });

    test('对照：若 order 不递减（修复前的写法），会只剩 1 条', () async {
      const origin = 'o';
      const sort = 's';

      // 修复前的错误写法：order 本身不变
      const order = 1000;
      final articles = List.generate(4, (i) => _article(origin, sort, 'l$i'));
      for (var i = 0; i < articles.length; i++) {
        articles[i].order = order - i;
      }

      await dao.insertRssArticle(articleList: articles);
      await dao.clearOld(origin, sort, order); // 阈值仍是起始值

      final left = await dao.flowByOriginSort(origin, sort).first;
      expect(left.length, 1,
          reason: '这是修复前的错误行为，保留为对照；若此处变成 4 说明语义被改回');
    });
  });
}
