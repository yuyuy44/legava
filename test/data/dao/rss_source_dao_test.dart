import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/app_database_schema.dart' hide RssSource;
import 'package:legava/data/dao/rss_source_dao.dart';
import 'package:legava/data/entities/rss_source.dart' as rs;

AppDatabase createTestDb() {
  return AppDatabase(NativeDatabase.memory());
}

/// Helper to create a test RssSource with default values
rs.RssSource _createRssSource({
  String sourceUrl = 'https://rss.example.com',
  String sourceName = 'Test RSS',
  String sourceIcon = '',
  String? sourceGroup,
  String? sourceComment,
  bool enabled = true,
  int customOrder = 0,
  String? loginUrl,
  String? header,
  bool singleUrl = false,
  int articleStyle = 0,
  String? ruleArticles,
  String? ruleNextPage,
  String? ruleTitle,
  String? rulePubDate,
  String? ruleDescription,
  String? ruleImage,
  String? ruleLink,
  String? ruleContent,
  String? style,
  String? concurrentRate,
  String? variableComment,
  String? sortUrl,
  String? loginUi,
}) {
  return rs.RssSource(
    sourceUrl: sourceUrl,
    sourceName: sourceName,
    sourceIcon: sourceIcon,
    sourceGroup: sourceGroup,
    sourceComment: sourceComment,
    enabled: enabled,
    customOrder: customOrder,
    loginUrl: loginUrl,
    header: header,
    singleUrl: singleUrl,
    articleStyle: articleStyle,
    ruleArticles: ruleArticles,
    ruleNextPage: ruleNextPage,
    ruleTitle: ruleTitle,
    rulePubDate: rulePubDate,
    ruleDescription: ruleDescription,
    ruleImage: ruleImage,
    ruleLink: ruleLink,
    ruleContent: ruleContent,
    style: style,
    concurrentRate: concurrentRate,
    variableComment: variableComment,
    sortUrl: sortUrl,
    loginUi: loginUi,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late RssSourceDao rssSourceDao;

  setUp(() {
    db = createTestDb();
    rssSourceDao = RssSourceDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  // =========================================================================
  // getByKey
  // =========================================================================
  group('getByKey', () {
    test('returns null when no rss source exists', () async {
      final result = await rssSourceDao.getByKey('https://nonexistent.com');
      expect(result, isNull);
    });

    test('returns the rss source matching the key', () async {
      final source = _createRssSource(
        sourceUrl: 'https://rss1.com',
        sourceName: 'RSS One',
      );
      await rssSourceDao.insertRssSource(rssSource: source);

      final result = await rssSourceDao.getByKey('https://rss1.com');
      expect(result, isNotNull);
      expect(result!.sourceUrl, 'https://rss1.com');
      expect(result.sourceName, 'RSS One');
    });

    test('returns null for a non-matching key', () async {
      final source = _createRssSource(sourceUrl: 'https://rss1.com');
      await rssSourceDao.insertRssSource(rssSource: source);

      final result = await rssSourceDao.getByKey('https://other.com');
      expect(result, isNull);
    });
  });

  // =========================================================================
  // getRssSources
  // =========================================================================
  group('getRssSources', () {
    test('returns empty list for non-existent urls', () async {
      final result = await rssSourceDao.getRssSources(['https://a.com']);
      expect(result, isEmpty);
    });

    test('returns matching rss sources by urls', () async {
      final List<rs.RssSource> sources = [
        _createRssSource(sourceUrl: 'https://a.com', sourceName: 'A'),
        _createRssSource(sourceUrl: 'https://b.com', sourceName: 'B'),
        _createRssSource(sourceUrl: 'https://c.com', sourceName: 'C'),
      ];
      await rssSourceDao.insertRssSource(rssSourcesList: sources);

      final result = await rssSourceDao.getRssSources([
        'https://a.com',
        'https://c.com',
      ]);
      expect(result.length, 2);
      expect(result.any((s) => s.sourceUrl == 'https://a.com'), isTrue);
      expect(result.any((s) => s.sourceUrl == 'https://c.com'), isTrue);
    });
  });

  // =========================================================================
  // size
  // =========================================================================
  group('size', () {
    test('returns 0 when no rss sources exist', () async {
      expect(await rssSourceDao.size, 0);
    });

    test('returns correct count after inserting sources', () async {
      await rssSourceDao.insertRssSource(
        rssSourcesList: <rs.RssSource>[
          _createRssSource(sourceUrl: 'https://a.com'),
          _createRssSource(sourceUrl: 'https://b.com'),
          _createRssSource(sourceUrl: 'https://c.com'),
        ],
      );
      expect(await rssSourceDao.size, 3);
    });
  });

  // =========================================================================
  // has
  // =========================================================================
  group('has', () {
    test('returns false when source does not exist', () async {
      expect(await rssSourceDao.has('https://nonexistent.com'), isFalse);
    });

    test('returns true when source exists', () async {
      await rssSourceDao.insertRssSource(
        rssSource: _createRssSource(sourceUrl: 'https://exists.com'),
      );
      expect(await rssSourceDao.has('https://exists.com'), isTrue);
    });
  });

  // =========================================================================
  // search
  // =========================================================================
  group('search', () {
    test('returns empty list when no sources match', () async {
      await rssSourceDao.insertRssSource(
        rssSource: _createRssSource(
          sourceUrl: 'https://rss1.com',
          sourceName: 'Tech News',
        ),
      );
      final result = await rssSourceDao.search('Sports');
      expect(result, isEmpty);
    });

    test('matches by sourceName', () async {
      await rssSourceDao.insertRssSource(
        rssSourcesList: <rs.RssSource>[
          _createRssSource(
            sourceUrl: 'https://tech.com',
            sourceName: 'Tech News',
          ),
          _createRssSource(
            sourceUrl: 'https://sports.com',
            sourceName: 'Sports Daily',
          ),
        ],
      );
      final result = await rssSourceDao.search('Tech');
      expect(result.length, 1);
      expect(result.first.sourceName, 'Tech News');
    });

    test('matches by sourceUrl', () async {
      await rssSourceDao.insertRssSource(
        rssSource: _createRssSource(
          sourceUrl: 'https://tech.com/feed',
          sourceName: 'News',
        ),
      );
      final result = await rssSourceDao.search('tech.com');
      expect(result.length, 1);
    });

    test('matches by sourceGroup', () async {
      await rssSourceDao.insertRssSource(
        rssSource: _createRssSource(
          sourceUrl: 'https://rss1.com',
          sourceName: 'News',
          sourceGroup: 'technology',
        ),
      );
      final result = await rssSourceDao.search('technology');
      expect(result.length, 1);
    });

    test('matches by sourceComment', () async {
      await rssSourceDao.insertRssSource(
        rssSource: _createRssSource(
          sourceUrl: 'https://rss1.com',
          sourceName: 'News',
          sourceComment: 'A great feed about science',
        ),
      );
      final result = await rssSourceDao.search('science');
      expect(result.length, 1);
    });
  });

  // =========================================================================
  // getByGroup
  // =========================================================================
  group('getByGroup', () {
    test('returns empty list when no sources have the group', () async {
      await rssSourceDao.insertRssSource(
        rssSource: _createRssSource(
          sourceUrl: 'https://rss1.com',
          sourceGroup: 'tech',
        ),
      );
      final result = await rssSourceDao.getByGroup('sports');
      expect(result, isEmpty);
    });

    test('returns sources matching the group', () async {
      await rssSourceDao.insertRssSource(
        rssSourcesList: <rs.RssSource>[
          _createRssSource(sourceUrl: 'https://a.com', sourceGroup: 'tech'),
          _createRssSource(
            sourceUrl: 'https://b.com',
            sourceGroup: 'tech,sports',
          ),
          _createRssSource(sourceUrl: 'https://c.com', sourceGroup: 'sports'),
        ],
      );
      final result = await rssSourceDao.getByGroup('tech');
      expect(result.length, 2);
    });
  });

  // =========================================================================
  // noGroup
  // =========================================================================
  group('noGroup', () {
    test('returns sources with null or empty sourceGroup', () async {
      await rssSourceDao.insertRssSource(
        rssSourcesList: <rs.RssSource>[
          _createRssSource(sourceUrl: 'https://a.com'),
          _createRssSource(sourceUrl: 'https://b.com', sourceGroup: ''),
          _createRssSource(sourceUrl: 'https://c.com', sourceGroup: 'tech'),
        ],
      );
      final result = await rssSourceDao.noGroup;
      expect(result.length, 2);
      expect(
        result.every((s) => s.sourceGroup == null || s.sourceGroup!.isEmpty),
        isTrue,
      );
    });
  });

  // =========================================================================
  // insertRssSource
  // =========================================================================
  group('insertRssSource', () {
    test('insert a single rss source', () async {
      final source = _createRssSource(
        sourceUrl: 'https://rss1.com',
        sourceName: 'Test',
      );
      await rssSourceDao.insertRssSource(rssSource: source);
      final result = await rssSourceDao.getByKey('https://rss1.com');
      expect(result, isNotNull);
      expect(result!.sourceName, 'Test');
    });

    test('insert multiple rss sources via rssSourcesList', () async {
      final List<rs.RssSource> sources = [
        _createRssSource(sourceUrl: 'https://a.com', sourceName: 'A'),
        _createRssSource(sourceUrl: 'https://b.com', sourceName: 'B'),
      ];
      await rssSourceDao.insertRssSource(rssSourcesList: sources);
      expect(await rssSourceDao.size, 2);
    });

    test('insert replaces existing source with same sourceUrl', () async {
      await rssSourceDao.insertRssSource(
        rssSource: _createRssSource(
          sourceUrl: 'https://rss1.com',
          sourceName: 'Old Name',
        ),
      );
      await rssSourceDao.insertRssSource(
        rssSource: _createRssSource(
          sourceUrl: 'https://rss1.com',
          sourceName: 'New Name',
        ),
      );
      final result = await rssSourceDao.getByKey('https://rss1.com');
      expect(result!.sourceName, 'New Name');
      expect(await rssSourceDao.size, 1);
    });
  });

  // =========================================================================
  // deleteRssSource
  // =========================================================================
  group('deleteRssSource', () {
    test('delete by rssSource entity', () async {
      final source = _createRssSource(sourceUrl: 'https://del.com');
      await rssSourceDao.insertRssSource(rssSource: source);
      await rssSourceDao.deleteRssSource(rssSource: source);
      expect(await rssSourceDao.getByKey('https://del.com'), isNull);
    });

    test('delete by url string', () async {
      await rssSourceDao.insertRssSource(
        rssSource: _createRssSource(sourceUrl: 'https://del.com'),
      );
      await rssSourceDao.deleteRssSource(url: 'https://del.com');
      expect(await rssSourceDao.getByKey('https://del.com'), isNull);
    });

    test('delete by rssSourcesList', () async {
      final List<rs.RssSource> sources = [
        _createRssSource(sourceUrl: 'https://a.com'),
        _createRssSource(sourceUrl: 'https://b.com'),
      ];
      await rssSourceDao.insertRssSource(rssSourcesList: sources);
      await rssSourceDao.deleteRssSource(rssSourcesList: sources);
      expect(await rssSourceDao.size, 0);
    });

    test('delete non-existent source does not throw', () async {
      await rssSourceDao.deleteRssSource(url: 'https://nonexistent.com');
      // Should complete without error
    });
  });

  // =========================================================================
  // updateRssSource
  // =========================================================================
  group('updateRssSource', () {
    test('update a single rss source', () async {
      await rssSourceDao.insertRssSource(
        rssSource: _createRssSource(
          sourceUrl: 'https://rss1.com',
          sourceName: 'Old',
        ),
      );
      await rssSourceDao.updateRssSource(
        rssSource: _createRssSource(
          sourceUrl: 'https://rss1.com',
          sourceName: 'Updated',
        ),
      );
      final result = await rssSourceDao.getByKey('https://rss1.com');
      expect(result!.sourceName, 'Updated');
    });

    test('update multiple rss sources via rssSourcesList', () async {
      await rssSourceDao.insertRssSource(
        rssSourcesList: <rs.RssSource>[
          _createRssSource(sourceUrl: 'https://a.com', sourceName: 'Old A'),
          _createRssSource(sourceUrl: 'https://b.com', sourceName: 'Old B'),
        ],
      );
      await rssSourceDao.updateRssSource(
        rssSourcesList: <rs.RssSource>[
          _createRssSource(sourceUrl: 'https://a.com', sourceName: 'New A'),
          _createRssSource(sourceUrl: 'https://b.com', sourceName: 'New B'),
        ],
      );
      expect(
        (await rssSourceDao.getByKey('https://a.com'))!.sourceName,
        'New A',
      );
      expect(
        (await rssSourceDao.getByKey('https://b.com'))!.sourceName,
        'New B',
      );
    });

    test('update non-existent source does not insert it', () async {
      await rssSourceDao.updateRssSource(
        rssSource: _createRssSource(
          sourceUrl: 'https://nonexistent.com',
          sourceName: 'Ghost',
        ),
      );
      expect(await rssSourceDao.getByKey('https://nonexistent.com'), isNull);
    });
  });

  // =========================================================================
  // enableRssSource
  // =========================================================================
  group('enableRssSource', () {
    test('enable a single source by sourceUrl', () async {
      await rssSourceDao.insertRssSource(
        rssSource: _createRssSource(
          sourceUrl: 'https://rss1.com',
          enabled: false,
        ),
      );
      await rssSourceDao.enableRssSource(
        sourceUrl: 'https://rss1.com',
        enable: true,
      );
      final result = await rssSourceDao.getByKey('https://rss1.com');
      expect(result!.enabled, isTrue);
    });

    test('disable a single source by sourceUrl', () async {
      await rssSourceDao.insertRssSource(
        rssSource: _createRssSource(sourceUrl: 'https://rss1.com'),
      );
      await rssSourceDao.enableRssSource(
        sourceUrl: 'https://rss1.com',
        enable: false,
      );
      final result = await rssSourceDao.getByKey('https://rss1.com');
      expect(result!.enabled, isFalse);
    });

    test('enable multiple sources via rssSourcesList', () async {
      final List<rs.RssSource> sources = [
        _createRssSource(sourceUrl: 'https://a.com', enabled: false),
        _createRssSource(sourceUrl: 'https://b.com', enabled: false),
      ];
      await rssSourceDao.insertRssSource(rssSourcesList: sources);
      await rssSourceDao.enableRssSource(rssSourcesList: sources, enable: true);
      expect((await rssSourceDao.getByKey('https://a.com'))!.enabled, isTrue);
      expect((await rssSourceDao.getByKey('https://b.com'))!.enabled, isTrue);
    });

    test('throws ArgumentError when enable is null', () async {
      expect(
        () => rssSourceDao.enableRssSource(sourceUrl: 'https://rss1.com'),
        throwsArgumentError,
      );
    });
  });

  // =========================================================================
  // upOrderRssSource
  // =========================================================================
  group('upOrderRssSource', () {
    test('update customOrder by sourceUrl and customOrder', () async {
      await rssSourceDao.insertRssSource(
        rssSource: _createRssSource(sourceUrl: 'https://rss1.com'),
      );
      await rssSourceDao.upOrderRssSource(
        sourceUrl: 'https://rss1.com',
        customOrder: 5,
      );
      final result = await rssSourceDao.getByKey('https://rss1.com');
      expect(result!.customOrder, 5);
    });

    test('update customOrder by rssSource entity', () async {
      await rssSourceDao.insertRssSource(
        rssSource: _createRssSource(sourceUrl: 'https://rss1.com'),
      );
      await rssSourceDao.upOrderRssSource(
        rssSource: _createRssSource(
          sourceUrl: 'https://rss1.com',
          customOrder: 10,
        ),
      );
      final result = await rssSourceDao.getByKey('https://rss1.com');
      expect(result!.customOrder, 10);
    });

    test(
      'update customOrder for multiple sources via rssSourcesList',
      () async {
        await rssSourceDao.insertRssSource(
          rssSourcesList: <rs.RssSource>[
            _createRssSource(sourceUrl: 'https://a.com'),
            _createRssSource(sourceUrl: 'https://b.com'),
          ],
        );
        await rssSourceDao.upOrderRssSource(
          rssSourcesList: <rs.RssSource>[
            _createRssSource(sourceUrl: 'https://a.com', customOrder: 3),
            _createRssSource(sourceUrl: 'https://b.com', customOrder: 7),
          ],
        );
        expect((await rssSourceDao.getByKey('https://a.com'))!.customOrder, 3);
        expect((await rssSourceDao.getByKey('https://b.com'))!.customOrder, 7);
      },
    );
  });

  // =========================================================================
  // upGroupRssSource
  // =========================================================================
  group('upGroupRssSource', () {
    test('update sourceGroup by sourceUrl', () async {
      await rssSourceDao.insertRssSource(
        rssSource: _createRssSource(
          sourceUrl: 'https://rss1.com',
          sourceGroup: 'old',
        ),
      );
      await rssSourceDao.upGroupRssSource(
        sourceUrl: 'https://rss1.com',
        sourceGroup: 'new',
      );
      final result = await rssSourceDao.getByKey('https://rss1.com');
      expect(result!.sourceGroup, 'new');
    });

    test(
      'update sourceGroup for multiple sources via rssSourcesList',
      () async {
        await rssSourceDao.insertRssSource(
          rssSourcesList: <rs.RssSource>[
            _createRssSource(sourceUrl: 'https://a.com', sourceGroup: 'old'),
            _createRssSource(sourceUrl: 'https://b.com', sourceGroup: 'old'),
          ],
        );
        await rssSourceDao.upGroupRssSource(
          rssSourcesList: <rs.RssSource>[
            _createRssSource(sourceUrl: 'https://a.com', sourceGroup: 'tech'),
            _createRssSource(sourceUrl: 'https://b.com', sourceGroup: 'sports'),
          ],
        );
        expect(
          (await rssSourceDao.getByKey('https://a.com'))!.sourceGroup,
          'tech',
        );
        expect(
          (await rssSourceDao.getByKey('https://b.com'))!.sourceGroup,
          'sports',
        );
      },
    );
  });

  // =========================================================================
  // deleteDefault
  // =========================================================================
  group('deleteDefault', () {
    test('deletes sources with sourceGroup exactly like legado', () async {
      await rssSourceDao.insertRssSource(
        rssSourcesList: <rs.RssSource>[
          _createRssSource(sourceUrl: 'https://a.com', sourceGroup: 'legado'),
          _createRssSource(sourceUrl: 'https://c.com', sourceGroup: 'tech'),
        ],
      );
      await rssSourceDao.deleteDefault();
      final all = await rssSourceDao.all;
      expect(all.length, 1);
      expect(all.first.sourceUrl, 'https://c.com');
    });

    test('does nothing when no legado sources exist', () async {
      await rssSourceDao.insertRssSource(
        rssSource: _createRssSource(
          sourceUrl: 'https://a.com',
          sourceGroup: 'tech',
        ),
      );
      await rssSourceDao.deleteDefault();
      expect(await rssSourceDao.size, 1);
    });
  });

  // =========================================================================
  // minOrder & maxOrder
  // =========================================================================
  group('minOrder and maxOrder', () {
    test('returns 0 when no sources exist', () async {
      expect(await rssSourceDao.minOrder, 0);
      expect(await rssSourceDao.maxOrder, 0);
    });

    test('returns correct min and max customOrder', () async {
      await rssSourceDao.insertRssSource(
        rssSourcesList: <rs.RssSource>[
          _createRssSource(sourceUrl: 'https://a.com', customOrder: 5),
          _createRssSource(sourceUrl: 'https://b.com', customOrder: 2),
          _createRssSource(sourceUrl: 'https://c.com', customOrder: 8),
        ],
      );
      expect(await rssSourceDao.minOrder, 2);
      expect(await rssSourceDao.maxOrder, 8);
    });
  });

  // =========================================================================
  // all
  // =========================================================================
  group('all', () {
    test('returns empty list when no sources exist', () async {
      expect(await rssSourceDao.all, isEmpty);
    });

    test('returns all sources ordered by customOrder asc', () async {
      await rssSourceDao.insertRssSource(
        rssSourcesList: <rs.RssSource>[
          _createRssSource(sourceUrl: 'https://c.com', customOrder: 10),
          _createRssSource(sourceUrl: 'https://a.com', customOrder: 1),
          _createRssSource(sourceUrl: 'https://b.com', customOrder: 5),
        ],
      );
      final result = await rssSourceDao.all;
      expect(result.length, 3);
      expect(result[0].sourceUrl, 'https://a.com');
      expect(result[1].sourceUrl, 'https://b.com');
      expect(result[2].sourceUrl, 'https://c.com');
    });
  });

  // =========================================================================
  // allGroups
  // =========================================================================
  group('allGroups', () {
    test('returns empty list when no sources exist', () async {
      expect(await rssSourceDao.allGroups(), isEmpty);
    });

    test('returns distinct groups split and sorted', () async {
      await rssSourceDao.insertRssSource(
        rssSourcesList: <rs.RssSource>[
          _createRssSource(
            sourceUrl: 'https://a.com',
            sourceGroup: 'tech,sports',
          ),
          _createRssSource(sourceUrl: 'https://b.com', sourceGroup: 'sports'),
          _createRssSource(sourceUrl: 'https://c.com', sourceGroup: 'news'),
        ],
      );
      final groups = await rssSourceDao.allGroups();
      expect(groups, containsAll(['tech', 'sports', 'news']));
    });

    test('excludes empty and null groups', () async {
      await rssSourceDao.insertRssSource(
        rssSourcesList: <rs.RssSource>[
          _createRssSource(sourceUrl: 'https://a.com'),
          _createRssSource(sourceUrl: 'https://b.com', sourceGroup: 'tech'),
        ],
      );
      final groups = await rssSourceDao.allGroups();
      expect(groups, ['tech']);
    });
  });

  // =========================================================================
  // allGroupsUnProcessed
  // =========================================================================
  group('allGroupsUnProcessed', () {
    test('returns raw distinct sourceGroup values', () async {
      await rssSourceDao.insertRssSource(
        rssSourcesList: <rs.RssSource>[
          _createRssSource(
            sourceUrl: 'https://a.com',
            sourceGroup: 'tech,sports',
          ),
          _createRssSource(sourceUrl: 'https://b.com', sourceGroup: 'tech'),
        ],
      );
      final groups = await rssSourceDao.allGroupsUnProcessed;
      // Raw groups: 'tech,sports' and 'tech' -> distinct values
      expect(groups.length, 2);
      expect(groups, containsAll(['tech,sports', 'tech']));
    });
  });

  // =========================================================================
  // bool/int mapping round-trip
  // =========================================================================
  group('bool/int mapping', () {
    test('enabled and singleUrl are correctly mapped on round-trip', () async {
      final source = _createRssSource(
        sourceUrl: 'https://roundtrip.com',
        sourceName: 'RoundTrip',
        singleUrl: true,
      );
      await rssSourceDao.insertRssSource(rssSource: source);
      final result = await rssSourceDao.getByKey('https://roundtrip.com');
      expect(result, isNotNull);
      expect(result!.enabled, isTrue);
      expect(result.singleUrl, isTrue);
    });

    test(
      'disabled and non-singleUrl are correctly mapped on round-trip',
      () async {
        final source = _createRssSource(
          sourceUrl: 'https://roundtrip2.com',
          sourceName: 'RoundTrip2',
          enabled: false,
        );
        await rssSourceDao.insertRssSource(rssSource: source);
        final result = await rssSourceDao.getByKey('https://roundtrip2.com');
        expect(result, isNotNull);
        expect(result!.enabled, isFalse);
        expect(result.singleUrl, isFalse);
      },
    );
  });

  // =========================================================================
  // 全字段 round-trip
  // =========================================================================
  group('full field round-trip', () {
    test('preserves all columns including jsLib', () async {
      final source = rs.RssSource(
        sourceUrl: 'https://full.example.com',
        sourceName: 'Full',
        sourceIcon: 'https://full.example.com/icon.png',
        sourceGroup: 'tech,news',
        sourceComment: 'comment',
        enabled: true,
        variableComment: '变量说明',
        jsLib: 'function bhost() { return "https://host.example.com"; }',
        enabledCookieJar: true,
        concurrentRate: '1000',
        header: '{"User-Agent":"Legado"}',
        loginUrl: 'https://full.example.com/login',
        loginUi: '[{"name":"账号"}]',
        loginCheckJs: 'cookie.getCookie("token") != null',
        coverDecodeJs: 'result = result.replace("small", "large")',
        sortUrl: 'https://full.example.com/sort',
        singleUrl: true,
        articleStyle: 2,
        ruleArticles: '.article',
        ruleNextPage: '.next',
        ruleTitle: '.title',
        rulePubDate: '.date',
        ruleDescription: '.desc',
        ruleImage: '.img',
        ruleLink: 'a@href',
        ruleContent: '.content',
        contentWhitelist: 'example.com',
        contentBlacklist: 'ads.example.com',
        shouldOverrideUrlLoading: 'https://full.example.com/.*',
        style: 'body { color: #333; }',
        startStyle: '.start',
        startHtml: '<div>start</div>',
        startJs: 'java.log("start")',
        preloadJs: 'java.log("preload")',
        searchUrl: 'https://full.example.com/search?q={{key}}',
        nextContentUrl: '.next-content',
        type: 1,
        cacheFirst: true,
        enableJs: false,
        loadWithBaseUrl: false,
        injectJs: 'java.log("inject")',
        lastUpdateTime: 1729900000000,
        customOrder: -42,
      );

      await rssSourceDao.insertRssSource(rssSource: source);
      final result = await rssSourceDao.getByKey('https://full.example.com');

      expect(result, isNotNull);
      final r = result!;
      expect(r.sourceUrl, source.sourceUrl);
      expect(r.sourceName, source.sourceName);
      expect(r.sourceIcon, source.sourceIcon);
      expect(r.sourceGroup, source.sourceGroup);
      expect(r.sourceComment, source.sourceComment);
      expect(r.enabled, source.enabled);
      expect(r.variableComment, source.variableComment);
      expect(r.jsLib, source.jsLib);
      expect(r.enabledCookieJar, source.enabledCookieJar);
      expect(r.concurrentRate, source.concurrentRate);
      expect(r.header, source.header);
      expect(r.loginUrl, source.loginUrl);
      expect(r.loginUi, source.loginUi);
      expect(r.loginCheckJs, source.loginCheckJs);
      expect(r.coverDecodeJs, source.coverDecodeJs);
      expect(r.sortUrl, source.sortUrl);
      expect(r.singleUrl, source.singleUrl);
      expect(r.articleStyle, source.articleStyle);
      expect(r.ruleArticles, source.ruleArticles);
      expect(r.ruleNextPage, source.ruleNextPage);
      expect(r.ruleTitle, source.ruleTitle);
      expect(r.rulePubDate, source.rulePubDate);
      expect(r.ruleDescription, source.ruleDescription);
      expect(r.ruleImage, source.ruleImage);
      expect(r.ruleLink, source.ruleLink);
      expect(r.ruleContent, source.ruleContent);
      expect(r.contentWhitelist, source.contentWhitelist);
      expect(r.contentBlacklist, source.contentBlacklist);
      expect(r.shouldOverrideUrlLoading, source.shouldOverrideUrlLoading);
      expect(r.style, source.style);
      expect(r.startStyle, source.startStyle);
      expect(r.startHtml, source.startHtml);
      expect(r.startJs, source.startJs);
      expect(r.preloadJs, source.preloadJs);
      expect(r.searchUrl, source.searchUrl);
      expect(r.nextContentUrl, source.nextContentUrl);
      expect(r.type, source.type);
      expect(r.cacheFirst, source.cacheFirst);
      expect(r.enableJs, source.enableJs);
      expect(r.loadWithBaseUrl, source.loadWithBaseUrl);
      expect(r.injectJs, source.injectJs);
      expect(r.lastUpdateTime, source.lastUpdateTime);
      expect(r.customOrder, source.customOrder);
    });

    test('preserves jsLib through updateRssSource', () async {
      final source = _createRssSource(sourceUrl: 'https://update.com');
      await rssSourceDao.insertRssSource(rssSource: source);

      final updated = source
        ..jsLib = 'function bhost() { return "https://a"; }'
        ..enableJs = false
        ..loadWithBaseUrl = false
        ..injectJs = 'java.log("updated")'
        ..enabledCookieJar = false
        ..lastUpdateTime = 123;
      await rssSourceDao.updateRssSource(rssSource: updated);

      final result = await rssSourceDao.getByKey('https://update.com');
      expect(result, isNotNull);
      expect(result!.jsLib, updated.jsLib);
      expect(result.enableJs, isFalse);
      expect(result.loadWithBaseUrl, isFalse);
      expect(result.injectJs, updated.injectJs);
      expect(result.enabledCookieJar, isFalse);
      expect(result.lastUpdateTime, 123);
    });
  });
}
