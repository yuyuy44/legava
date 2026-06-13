import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_flutter/data/app_database.dart' hide isNull, isNotNull;
import 'package:legado_flutter/data/app_database_schema.dart'
    hide isNull, isNotNull;
import 'package:legado_flutter/data/dao/rss_article_dao.dart' hide isNull, isNotNull;
import 'package:legado_flutter/data/dao/rss_read_record_dao.dart'
    hide isNull, isNotNull;
import 'package:legado_flutter/data/entities/rss_article.dart' as ra;
import 'package:legado_flutter/data/entities/rss_read_record.dart' as rrr;

AppDatabase createTestDb() {
  return AppDatabase(NativeDatabase.memory());
}

/// Helper to create a test RssArticle with default values
ra.RssArticle _createRssArticle({
  String origin = 'https://rss.example.com',
  String sort = 'default',
  String title = 'Test Article',
  int order = 0,
  String link = 'https://article.example.com/1',
  String? pubDate,
  String? description,
  String? content,
  String? image,
  String group = '默认分组',
  bool read = false,
  String? variable,
}) {
  return ra.RssArticle(
    origin: origin,
    sort: sort,
    title: title,
    order: order,
    link: link,
    pubDate: pubDate,
    description: description,
    content: content,
    image: image,
    group: group,
    read: read,
    variable: variable,
  );
}

void main() {
  late AppDatabase db;
  late RssArticleDao rssArticleDao;
  late RssReadRecordDao rssReadRecordDao;

  setUp(() {
    db = createTestDb();
    rssArticleDao = RssArticleDao(db);
    rssReadRecordDao = RssReadRecordDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  // =========================================================================
  // get
  // =========================================================================
  group('get', () {
    test('returns null when no rss article exists', () async {
      final result = await rssArticleDao.get(
        'https://rss.example.com',
        'https://nonexistent.com/1',
      );
      expect(result, isNull);
    });

    test('returns the rss article matching origin and link', () async {
      final article = _createRssArticle(
        origin: 'https://rss1.com',
        link: 'https://article1.com',
        title: 'Article One',
      );
      await rssArticleDao.insertRssArticle(article: article);

      final result = await rssArticleDao.get(
        'https://rss1.com',
        'https://article1.com',
      );
      expect(result, isNotNull);
      expect(result!.origin, 'https://rss1.com');
      expect(result.link, 'https://article1.com');
      expect(result.title, 'Article One');
    });

    test('returns null when origin matches but link does not', () async {
      final article = _createRssArticle(
        origin: 'https://rss1.com',
        link: 'https://article1.com',
      );
      await rssArticleDao.insertRssArticle(article: article);

      final result = await rssArticleDao.get(
        'https://rss1.com',
        'https://different.com',
      );
      expect(result, isNull);
    });

    test('returns null when link matches but origin does not', () async {
      final article = _createRssArticle(
        origin: 'https://rss1.com',
        link: 'https://article1.com',
      );
      await rssArticleDao.insertRssArticle(article: article);

      final result = await rssArticleDao.get(
        'https://different.com',
        'https://article1.com',
      );
      expect(result, isNull);
    });
  });

  // =========================================================================
  // flowByOriginSort
  // =========================================================================
  group('flowByOriginSort', () {
    test('returns empty list when no articles match origin and sort',
        () async {
      final article = _createRssArticle(
        origin: 'https://rss1.com',
        sort: 'tech',
      );
      await rssArticleDao.insertRssArticle(article: article);

      final result = await rssArticleDao
          .flowByOriginSort('https://rss1.com', 'sports')
          .first;
      expect(result, isEmpty);
    });

    test('returns articles matching origin and sort ordered by order desc',
        () async {
      final articles = [
        _createRssArticle(
          origin: 'https://rss1.com',
          sort: 'tech',
          link: 'https://a.com/1',
          title: 'Low Order',
          order: 1,
        ),
        _createRssArticle(
          origin: 'https://rss1.com',
          sort: 'tech',
          link: 'https://a.com/2',
          title: 'High Order',
          order: 10,
        ),
        _createRssArticle(
          origin: 'https://rss1.com',
          sort: 'tech',
          link: 'https://a.com/3',
          title: 'Mid Order',
          order: 5,
        ),
      ];
      await rssArticleDao.insertRssArticle(articleList: articles);

      final result = await rssArticleDao
          .flowByOriginSort('https://rss1.com', 'tech')
          .first;
      expect(result.length, 3);
      expect(result[0].title, 'High Order');
      expect(result[1].title, 'Mid Order');
      expect(result[2].title, 'Low Order');
    });

    test('joins with rssReadRecords to reflect read status', () async {
      final article = _createRssArticle(
        origin: 'https://rss1.com',
        sort: 'tech',
        link: 'https://a.com/1',
        read: false,
      );
      await rssArticleDao.insertRssArticle(article: article);

      // Mark as read via read record
      await rssReadRecordDao.insertRecord(
        record: rrr.RssReadRecord(
          record: 'https://a.com/1',
          read: true,
        ),
      );

      final result = await rssArticleDao
          .flowByOriginSort('https://rss1.com', 'tech')
          .first;
      expect(result.length, 1);
      expect(result[0].read, isTrue);
    });

    test('returns unread when no read record exists', () async {
      final article = _createRssArticle(
        origin: 'https://rss1.com',
        sort: 'tech',
        link: 'https://a.com/1',
        read: false,
      );
      await rssArticleDao.insertRssArticle(article: article);

      final result = await rssArticleDao
          .flowByOriginSort('https://rss1.com', 'tech')
          .first;
      expect(result.length, 1);
      expect(result[0].read, isFalse);
    });
  });

  // =========================================================================
  // insertRssArticle
  // =========================================================================
  group('insertRssArticle', () {
    test('insert a single rss article', () async {
      final article = _createRssArticle(
        origin: 'https://rss1.com',
        link: 'https://a.com/1',
        title: 'Single Insert',
      );
      await rssArticleDao.insertRssArticle(article: article);

      final result = await rssArticleDao.get(
        'https://rss1.com',
        'https://a.com/1',
      );
      expect(result, isNotNull);
      expect(result!.title, 'Single Insert');
    });

    test('insert multiple rss articles via articleList', () async {
      final articles = [
        _createRssArticle(
          origin: 'https://rss1.com',
          link: 'https://a.com/1',
          title: 'A1',
        ),
        _createRssArticle(
          origin: 'https://rss1.com',
          link: 'https://a.com/2',
          title: 'A2',
        ),
      ];
      await rssArticleDao.insertRssArticle(articleList: articles);

      expect(
        await rssArticleDao.get('https://rss1.com', 'https://a.com/1'),
        isNotNull,
      );
      expect(
        await rssArticleDao.get('https://rss1.com', 'https://a.com/2'),
        isNotNull,
      );
    });

    test('insert replaces existing article with same origin and link', () async {
      await rssArticleDao.insertRssArticle(
        article: _createRssArticle(
          origin: 'https://rss1.com',
          link: 'https://a.com/1',
          title: 'Old Title',
        ),
      );
      await rssArticleDao.insertRssArticle(
        article: _createRssArticle(
          origin: 'https://rss1.com',
          link: 'https://a.com/1',
          title: 'New Title',
        ),
      );

      final result = await rssArticleDao.get(
        'https://rss1.com',
        'https://a.com/1',
      );
      expect(result!.title, 'New Title');
    });

    test('insert both single and list when both provided', () async {
      await rssArticleDao.insertRssArticle(
        article: _createRssArticle(
          origin: 'https://rss1.com',
          link: 'https://a.com/1',
          title: 'Single',
        ),
        articleList: [
          _createRssArticle(
            origin: 'https://rss1.com',
            link: 'https://a.com/2',
            title: 'List1',
          ),
        ],
      );

      expect(
        (await rssArticleDao.get('https://rss1.com', 'https://a.com/1'))!
            .title,
        'Single',
      );
      expect(
        (await rssArticleDao.get('https://rss1.com', 'https://a.com/2'))!
            .title,
        'List1',
      );
    });
  });

  // =========================================================================
  // appendRssArticle
  // =========================================================================
  group('appendRssArticle', () {
    test('append a single new rss article', () async {
      final article = _createRssArticle(
        origin: 'https://rss1.com',
        link: 'https://a.com/1',
        title: 'Appended',
      );
      await rssArticleDao.appendRssArticle(article: article);

      final result = await rssArticleDao.get(
        'https://rss1.com',
        'https://a.com/1',
      );
      expect(result, isNotNull);
      expect(result!.title, 'Appended');
    });

    test('append ignores existing article with same origin and link', () async {
      await rssArticleDao.insertRssArticle(
        article: _createRssArticle(
          origin: 'https://rss1.com',
          link: 'https://a.com/1',
          title: 'Original',
        ),
      );
      await rssArticleDao.appendRssArticle(
        article: _createRssArticle(
          origin: 'https://rss1.com',
          link: 'https://a.com/1',
          title: 'Ignored',
        ),
      );

      final result = await rssArticleDao.get(
        'https://rss1.com',
        'https://a.com/1',
      );
      expect(result!.title, 'Original');
    });

    test('append multiple rss articles via articleList', () async {
      final articles = [
        _createRssArticle(
          origin: 'https://rss1.com',
          link: 'https://a.com/1',
          title: 'A1',
        ),
        _createRssArticle(
          origin: 'https://rss1.com',
          link: 'https://a.com/2',
          title: 'A2',
        ),
      ];
      await rssArticleDao.appendRssArticle(articleList: articles);

      expect(
        await rssArticleDao.get('https://rss1.com', 'https://a.com/1'),
        isNotNull,
      );
      expect(
        await rssArticleDao.get('https://rss1.com', 'https://a.com/2'),
        isNotNull,
      );
    });
  });

  // =========================================================================
  // clearOld
  // =========================================================================
  group('clearOld', () {
    test('deletes articles with order less than specified value', () async {
      final articles = [
        _createRssArticle(
          origin: 'https://rss1.com',
          sort: 'tech',
          link: 'https://a.com/1',
          order: 1,
        ),
        _createRssArticle(
          origin: 'https://rss1.com',
          sort: 'tech',
          link: 'https://a.com/2',
          order: 5,
        ),
        _createRssArticle(
          origin: 'https://rss1.com',
          sort: 'tech',
          link: 'https://a.com/3',
          order: 10,
        ),
      ];
      await rssArticleDao.insertRssArticle(articleList: articles);

      await rssArticleDao.clearOld('https://rss1.com', 'tech', 5);

      // order < 5 should be deleted (order=1)
      expect(
        await rssArticleDao.get('https://rss1.com', 'https://a.com/1'),
        isNull,
      );
      // order >= 5 should remain
      expect(
        await rssArticleDao.get('https://rss1.com', 'https://a.com/2'),
        isNotNull,
      );
      expect(
        await rssArticleDao.get('https://rss1.com', 'https://a.com/3'),
        isNotNull,
      );
    });

    test('does not delete articles from different origin or sort', () async {
      await rssArticleDao.insertRssArticle(
        article: _createRssArticle(
          origin: 'https://rss1.com',
          sort: 'tech',
          link: 'https://a.com/1',
          order: 1,
        ),
      );
      await rssArticleDao.insertRssArticle(
        article: _createRssArticle(
          origin: 'https://rss2.com',
          sort: 'tech',
          link: 'https://a.com/2',
          order: 1,
        ),
      );

      await rssArticleDao.clearOld('https://rss1.com', 'tech', 5);

      // Different origin should not be affected
      expect(
        await rssArticleDao.get('https://rss2.com', 'https://a.com/2'),
        isNotNull,
      );
    });

    test('does nothing when no articles match the criteria', () async {
      await rssArticleDao.insertRssArticle(
        article: _createRssArticle(
          origin: 'https://rss1.com',
          sort: 'tech',
          link: 'https://a.com/1',
          order: 10,
        ),
      );

      await rssArticleDao.clearOld('https://rss1.com', 'tech', 5);

      // order=10 is not < 5, so it should remain
      expect(
        await rssArticleDao.get('https://rss1.com', 'https://a.com/1'),
        isNotNull,
      );
    });
  });

  // =========================================================================
  // updateRssArticle
  // =========================================================================
  group('updateRssArticle', () {
    test('update a single rss article', () async {
      await rssArticleDao.insertRssArticle(
        article: _createRssArticle(
          origin: 'https://rss1.com',
          link: 'https://a.com/1',
          title: 'Old Title',
          content: 'Old content',
        ),
      );
      await rssArticleDao.updateRssArticle(
        article: _createRssArticle(
          origin: 'https://rss1.com',
          link: 'https://a.com/1',
          title: 'Updated Title',
          content: 'Updated content',
        ),
      );

      final result = await rssArticleDao.get(
        'https://rss1.com',
        'https://a.com/1',
      );
      expect(result!.title, 'Updated Title');
      expect(result.content, 'Updated content');
    });

    test('update article fields while keeping same primary key', () async {
      await rssArticleDao.insertRssArticle(
        article: _createRssArticle(
          origin: 'https://rss1.com',
          link: 'https://a.com/1',
          title: 'Old Title',
          sort: 'old_sort',
          order: 1,
          description: 'Old desc',
        ),
      );

      await rssArticleDao.updateRssArticle(
        article: _createRssArticle(
          origin: 'https://rss1.com',
          link: 'https://a.com/1',
          title: 'New Title',
          sort: 'new_sort',
          order: 2,
          description: 'New desc',
        ),
      );

      final result = await rssArticleDao.get(
        'https://rss1.com',
        'https://a.com/1',
      );
      expect(result!.title, 'New Title');
      expect(result.sort, 'new_sort');
      expect(result.order, 2);
      expect(result.description, 'New desc');
    });

    test('update non-existent article does not insert it', () async {
      await rssArticleDao.updateRssArticle(
        article: _createRssArticle(
          origin: 'https://rss1.com',
          link: 'https://nonexistent.com/1',
          title: 'Ghost',
        ),
      );
      expect(
        await rssArticleDao.get(
          'https://rss1.com',
          'https://nonexistent.com/1',
        ),
        isNull,
      );
    });
  });

  // =========================================================================
  // updateOrigin
  // =========================================================================
  group('updateOrigin', () {
    test('updates origin for all articles with old origin', () async {
      await rssArticleDao.insertRssArticle(
        articleList: [
          _createRssArticle(
            origin: 'https://old.com',
            link: 'https://a.com/1',
            title: 'A1',
          ),
          _createRssArticle(
            origin: 'https://old.com',
            link: 'https://a.com/2',
            title: 'A2',
          ),
          _createRssArticle(
            origin: 'https://other.com',
            link: 'https://a.com/3',
            title: 'A3',
          ),
        ],
      );

      await rssArticleDao.updateOrigin('https://new.com', 'https://old.com');

      // Old origin articles should now have new origin
      expect(
        await rssArticleDao.get('https://new.com', 'https://a.com/1'),
        isNotNull,
      );
      expect(
        await rssArticleDao.get('https://new.com', 'https://a.com/2'),
        isNotNull,
      );
      // Other origin should not be affected
      expect(
        await rssArticleDao.get('https://other.com', 'https://a.com/3'),
        isNotNull,
      );
      // Old origin should no longer return results
      expect(
        await rssArticleDao.get('https://old.com', 'https://a.com/1'),
        isNull,
      );
    });

    test('does nothing when no articles match old origin', () async {
      await rssArticleDao.insertRssArticle(
        article: _createRssArticle(
          origin: 'https://exists.com',
          link: 'https://a.com/1',
        ),
      );

      await rssArticleDao.updateOrigin(
        'https://new.com',
        'https://nonexistent.com',
      );

      // Original article should remain unchanged
      expect(
        await rssArticleDao.get('https://exists.com', 'https://a.com/1'),
        isNotNull,
      );
    });
  });

  // =========================================================================
  // deleteByOrigin
  // =========================================================================
  group('deleteByOrigin', () {
    test('deletes all articles with the specified origin', () async {
      await rssArticleDao.insertRssArticle(
        articleList: [
          _createRssArticle(
            origin: 'https://del.com',
            link: 'https://a.com/1',
          ),
          _createRssArticle(
            origin: 'https://del.com',
            link: 'https://a.com/2',
          ),
          _createRssArticle(
            origin: 'https://keep.com',
            link: 'https://a.com/3',
          ),
        ],
      );

      await rssArticleDao.deleteByOrigin('https://del.com');

      expect(
        await rssArticleDao.get('https://del.com', 'https://a.com/1'),
        isNull,
      );
      expect(
        await rssArticleDao.get('https://del.com', 'https://a.com/2'),
        isNull,
      );
      expect(
        await rssArticleDao.get('https://keep.com', 'https://a.com/3'),
        isNotNull,
      );
    });

    test('does nothing when no articles match the origin', () async {
      await rssArticleDao.insertRssArticle(
        article: _createRssArticle(
          origin: 'https://exists.com',
          link: 'https://a.com/1',
        ),
      );

      await rssArticleDao.deleteByOrigin('https://nonexistent.com');

      expect(
        await rssArticleDao.get('https://exists.com', 'https://a.com/1'),
        isNotNull,
      );
    });
  });

  // =========================================================================
  // bool/int mapping round-trip
  // =========================================================================
  group('bool/int mapping', () {
    test('read=true is correctly mapped on round-trip', () async {
      final article = _createRssArticle(
        origin: 'https://rss1.com',
        link: 'https://a.com/1',
        read: true,
      );
      await rssArticleDao.insertRssArticle(article: article);

      final result = await rssArticleDao.get(
        'https://rss1.com',
        'https://a.com/1',
      );
      expect(result, isNotNull);
      expect(result!.read, isTrue);
    });

    test('read=false is correctly mapped on round-trip', () async {
      final article = _createRssArticle(
        origin: 'https://rss1.com',
        link: 'https://a.com/1',
        read: false,
      );
      await rssArticleDao.insertRssArticle(article: article);

      final result = await rssArticleDao.get(
        'https://rss1.com',
        'https://a.com/1',
      );
      expect(result, isNotNull);
      expect(result!.read, isFalse);
    });
  });

  // =========================================================================
  // nullable fields round-trip
  // =========================================================================
  group('nullable fields round-trip', () {
    test('nullable fields are correctly stored and retrieved', () async {
      final article = _createRssArticle(
        origin: 'https://rss1.com',
        link: 'https://a.com/1',
        pubDate: '2025-01-01',
        description: 'A description',
        content: 'Full content',
        image: 'https://img.com/1.png',
        variable: '{"key":"value"}',
      );
      await rssArticleDao.insertRssArticle(article: article);

      final result = await rssArticleDao.get(
        'https://rss1.com',
        'https://a.com/1',
      );
      expect(result, isNotNull);
      expect(result!.pubDate, '2025-01-01');
      expect(result.description, 'A description');
      expect(result.content, 'Full content');
      expect(result.image, 'https://img.com/1.png');
      expect(result.variable, '{"key":"value"}');
    });

    test('nullable fields can be null', () async {
      final article = _createRssArticle(
        origin: 'https://rss1.com',
        link: 'https://a.com/1',
        pubDate: null,
        description: null,
        content: null,
        image: null,
        variable: null,
      );
      await rssArticleDao.insertRssArticle(article: article);

      final result = await rssArticleDao.get(
        'https://rss1.com',
        'https://a.com/1',
      );
      expect(result, isNotNull);
      expect(result!.pubDate, isNull);
      expect(result.description, isNull);
      expect(result.content, isNull);
      expect(result.image, isNull);
      expect(result.variable, isNull);
    });
  });
}
