import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/app_database_schema.dart';
import 'package:legava/data/dao/book_source_dao.dart';
import 'package:legava/data/entities/book_source.dart' as bs;
import 'package:legava/data/entities/book_source_part.dart';

AppDatabase createTestDb() {
  return AppDatabase(NativeDatabase.memory());
}

/// Helper to create a [bs.BookSource] with sensible defaults.
bs.BookSource createTestSource({
  String url = 'https://example.com',
  String name = 'TestSource',
  String? group,
  int type = 0,
  int customOrder = 0,
  bool enabled = true,
  bool enabledExplore = true,
  String? loginUrl,
  String? exploreUrl,
  String? bookUrlPattern,
  String? bookSourceComment,
  int lastUpdateTime = 0,
  int respondTime = 180000,
  int weight = 0,
}) {
  return bs.BookSource(
    bookSourceUrl: url,
    bookSourceName: name,
    bookSourceGroup: group,
    bookSourceType: type,
    customOrder: customOrder,
    enabled: enabled,
    enabledExplore: enabledExplore,
    loginUrl: loginUrl,
    exploreUrl: exploreUrl,
    bookUrlPattern: bookUrlPattern,
    bookSourceComment: bookSourceComment,
    lastUpdateTime: lastUpdateTime,
    respondTime: respondTime,
    weight: weight,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late BookSourceDao dao;

  setUp(() {
    db = createTestDb();
    dao = BookSourceDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  // ==================== all / allCount ====================

  group('all and allCount', () {
    test('returns empty list when no sources exist', () async {
      final all = await dao.all;
      expect(all, isEmpty);
    });

    test('allCount returns 0 when no sources exist', () async {
      final count = await dao.allCount();
      expect(count, 0);
    });

    test('returns all inserted sources ordered by customOrder', () async {
      await dao.insertBookSource(
        bookSourcesList: [
          createTestSource(url: 'a', name: 'A', customOrder: 2),
          createTestSource(url: 'b', name: 'B', customOrder: 1),
          createTestSource(url: 'c', name: 'C', customOrder: 3),
        ],
      );
      final all = await dao.all;
      expect(all.length, 3);
      expect(all[0].bookSourceUrl, 'b');
      expect(all[1].bookSourceUrl, 'a');
      expect(all[2].bookSourceUrl, 'c');
      final count = await dao.allCount();
      expect(count, 3);
    });
  });

  // ==================== allEnabled / allDisabled ====================

  group('allEnabled and allDisabled', () {
    test('allEnabled returns only enabled sources', () async {
      await dao.insertBookSource(
        bookSourcesList: [
          createTestSource(url: 'a', name: 'A'),
          createTestSource(url: 'b', name: 'B', enabled: false),
          createTestSource(url: 'c', name: 'C'),
        ],
      );
      final enabled = await dao.allEnabled;
      expect(enabled.length, 2);
      expect(enabled.every((s) => s.enabled), isTrue);
    });

    test('allDisabled returns only disabled sources', () async {
      await dao.insertBookSource(
        bookSourcesList: [
          createTestSource(url: 'a', name: 'A'),
          createTestSource(url: 'b', name: 'B', enabled: false),
        ],
      );
      final disabled = await dao.allDisabled;
      expect(disabled.length, 1);
      expect(disabled.every((s) => !s.enabled), isTrue);
    });
  });

  // ==================== getBookSource ====================

  group('getBookSource', () {
    test('returns source by URL', () async {
      await dao.insertBookSource(
        bookSource: createTestSource(url: 'https://test.com', name: 'Found'),
      );
      final source = await dao.getBookSource('https://test.com');
      expect(source, isNotNull);
      expect(source!.bookSourceName, 'Found');
    });

    test('returns null for non-existent URL', () async {
      final source = await dao.getBookSource('https://nope.com');
      expect(source, isNull);
    });
  });

  // ==================== getBookSourcePart ====================

  group('getBookSourcePart', () {
    test('returns BookSourcePart by URL', () async {
      await dao.insertBookSource(
        bookSource: createTestSource(
          url: 'https://part.com',
          name: 'PartSource',
          loginUrl: 'https://login.com',
          exploreUrl: 'explore::url',
        ),
      );
      final part = await dao.getBookSourcePart('https://part.com');
      expect(part, isNotNull);
      expect(part!.bookSourceName, 'PartSource');
      expect(part.hasLoginUrl, isTrue);
      expect(part.hasExploreUrl, isTrue);
    });

    test('returns null for non-existent URL', () async {
      final part = await dao.getBookSourcePart('https://nope.com');
      expect(part, isNull);
    });
  });

  // ==================== has ====================

  group('has', () {
    test('returns true when source exists', () async {
      await dao.insertBookSource(
        bookSource: createTestSource(url: 'https://exists.com'),
      );
      expect(await dao.has('https://exists.com'), isTrue);
    });

    test('returns false when source does not exist', () async {
      expect(await dao.has('https://nope.com'), isFalse);
    });
  });

  // ==================== search ====================

  group('search', () {
    test('searches by name', () async {
      await dao.insertBookSource(
        bookSourcesList: [
          createTestSource(url: 'a', name: 'Alpha'),
          createTestSource(url: 'b', name: 'Beta'),
        ],
      );
      final results = await dao.search('Alpha');
      expect(results.length, 1);
      expect(results.first.bookSourceName, 'Alpha');
    });

    test('searches by group', () async {
      await dao.insertBookSource(
        bookSourcesList: [
          createTestSource(url: 'a', name: 'A', group: 'Fantasy'),
          createTestSource(url: 'b', name: 'B', group: 'SciFi'),
        ],
      );
      final results = await dao.search('Fantasy');
      expect(results.length, 1);
      expect(results.first.bookSourceGroup, 'Fantasy');
    });

    test('searches by comment', () async {
      await dao.insertBookSource(
        bookSourcesList: [
          createTestSource(
            url: 'a',
            name: 'A',
            bookSourceComment: 'A good source',
          ),
          createTestSource(
            url: 'b',
            name: 'B',
            bookSourceComment: 'Another one',
          ),
        ],
      );
      final results = await dao.search('good');
      expect(results.length, 1);
    });
  });

  // ==================== getByGroup / getEnabledByGroup / groupSearch ====================

  group('getByGroup and getEnabledByGroup', () {
    test('getByGroup returns sources matching group substring', () async {
      await dao.insertBookSource(
        bookSourcesList: [
          createTestSource(url: 'a', name: 'A', group: 'Fantasy,SciFi'),
          createTestSource(url: 'b', name: 'B', group: 'SciFi'),
          createTestSource(url: 'c', name: 'C', group: 'Horror'),
        ],
      );
      final results = await dao.getByGroup('SciFi');
      expect(results.length, 2);
    });

    test(
      'getEnabledByGroup returns only enabled sources in exact group match',
      () async {
        await dao.insertBookSource(
          bookSourcesList: [
            createTestSource(url: 'a', name: 'A', group: 'Fantasy'),
            createTestSource(
              url: 'b',
              name: 'B',
              group: 'Fantasy',
              enabled: false,
            ),
            createTestSource(url: 'c', name: 'C', group: 'Fantasy,Other'),
          ],
        );
        final results = await dao.getEnabledByGroup('Fantasy');
        expect(results.length, 2);
        expect(results.every((s) => s.enabled), isTrue);
      },
    );
  });

  group('groupSearch', () {
    test('matches exact group and prefix pattern', () async {
      await dao.insertBookSource(
        bookSourcesList: [
          createTestSource(url: 'a', name: 'A', group: 'Fantasy'),
          createTestSource(url: 'b', name: 'B', group: 'Fantasy,SciFi'),
          createTestSource(url: 'c', name: 'C', group: 'SciFi,Fantasy'),
          createTestSource(url: 'd', name: 'D', group: 'SciFi,Fantasy,Horror'),
          createTestSource(url: 'e', name: 'E', group: 'Horror'),
        ],
      );
      final results = await dao.groupSearch('Fantasy');
      // Exact match and prefix (group at start) always work
      final urls = results.map((s) => s.bookSourceUrl).toSet();
      expect(urls, containsAll(['a', 'b']));
      expect(urls, isNot(contains('e')));
    });
  });

  // ==================== insert / update / delete ====================

  group('insertBookSource', () {
    test('insert single source', () async {
      await dao.insertBookSource(
        bookSource: createTestSource(url: 'https://single.com', name: 'Single'),
      );
      final source = await dao.getBookSource('https://single.com');
      expect(source, isNotNull);
      expect(source!.bookSourceName, 'Single');
    });

    test('insert multiple sources', () async {
      await dao.insertBookSource(
        bookSourcesList: [
          createTestSource(url: 'a', name: 'A'),
          createTestSource(url: 'b', name: 'B'),
        ],
      );
      final all = await dao.all;
      expect(all.length, 2);
    });

    test('insert replaces existing source with same URL', () async {
      await dao.insertBookSource(
        bookSource: createTestSource(url: 'a', name: 'Original'),
      );
      await dao.insertBookSource(
        bookSource: createTestSource(url: 'a', name: 'Replaced'),
      );
      final source = await dao.getBookSource('a');
      expect(source!.bookSourceName, 'Replaced');
    });
  });

  group('updateBookSource', () {
    test('updates an existing source', () async {
      await dao.insertBookSource(
        bookSource: createTestSource(url: 'a', name: 'Before'),
      );
      await dao.updateBookSource(createTestSource(url: 'a', name: 'After'));
      final source = await dao.getBookSource('a');
      expect(source!.bookSourceName, 'After');
    });
  });

  group('deleteBookSource', () {
    test('deletes a source', () async {
      await dao.insertBookSource(
        bookSource: createTestSource(url: 'a', name: 'A'),
      );
      expect(await dao.has('a'), isTrue);
      await dao.deleteBookSource(createTestSource(url: 'a', name: 'A'));
      expect(await dao.has('a'), isFalse);
    });
  });

  group('deleteByUrl', () {
    test('deletes by single URL', () async {
      await dao.insertBookSource(
        bookSourcesList: [
          createTestSource(url: 'a', name: 'A'),
          createTestSource(url: 'b', name: 'B'),
        ],
      );
      await dao.deleteByUrl(key: 'a');
      expect(await dao.has('a'), isFalse);
      expect(await dao.has('b'), isTrue);
    });

    test('deletes by list of sources', () async {
      await dao.insertBookSource(
        bookSourcesList: [
          createTestSource(url: 'a', name: 'A'),
          createTestSource(url: 'b', name: 'B'),
          createTestSource(url: 'c', name: 'C'),
        ],
      );
      await dao.deleteByUrl(
        bookSourcesList: [
          createTestSource(url: 'a', name: 'A'),
          createTestSource(url: 'b', name: 'B'),
        ],
      );
      final all = await dao.all;
      expect(all.length, 1);
      expect(all.first.bookSourceUrl, 'c');
    });
  });

  group('deleteBookSources', () {
    test('deletes list of BookSourcePart', () async {
      await dao.insertBookSource(
        bookSourcesList: [
          createTestSource(url: 'a', name: 'A'),
          createTestSource(url: 'b', name: 'B'),
        ],
      );
      await dao.deleteBookSources([
        BookSourcePart(bookSourceUrl: 'a', bookSourceName: 'A'),
        BookSourcePart(bookSourceUrl: 'b', bookSourceName: 'B'),
      ]);
      final all = await dao.all;
      expect(all, isEmpty);
    });
  });

  // ==================== enable / enableExplore ====================

  group('enable', () {
    test('enables a source by URL', () async {
      await dao.insertBookSource(
        bookSource: createTestSource(url: 'a', name: 'A', enabled: false),
      );
      await dao.enable(bookSourceUrl: 'a', enable: true);
      final source = await dao.getBookSource('a');
      expect(source!.enabled, isTrue);
    });

    test('disables a source by URL', () async {
      await dao.insertBookSource(
        bookSource: createTestSource(url: 'a', name: 'A'),
      );
      await dao.enable(bookSourceUrl: 'a', enable: false);
      final source = await dao.getBookSource('a');
      expect(source!.enabled, isFalse);
    });

    test('batch enable sources', () async {
      await dao.insertBookSource(
        bookSourcesList: [
          createTestSource(url: 'a', name: 'A', enabled: false),
          createTestSource(url: 'b', name: 'B', enabled: false),
        ],
      );
      await dao.enable(
        enable: true,
        bookSourcesList: [
          createTestSource(url: 'a', name: 'A'),
          createTestSource(url: 'b', name: 'B'),
        ],
      );
      final enabled = await dao.allEnabled;
      expect(enabled.length, 2);
    });
  });

  group('enableExplore', () {
    test('enables explore for a source by URL', () async {
      await dao.insertBookSource(
        bookSource: createTestSource(
          url: 'a',
          name: 'A',
          enabledExplore: false,
        ),
      );
      await dao.enableExplore(bookSourceUrl: 'a', enable: true);
      final source = await dao.getBookSource('a');
      expect(source!.enabledExplore, isTrue);
    });

    test('disables explore for a source by URL', () async {
      await dao.insertBookSource(
        bookSource: createTestSource(url: 'a', name: 'A'),
      );
      await dao.enableExplore(bookSourceUrl: 'a', enable: false);
      final source = await dao.getBookSource('a');
      expect(source!.enabledExplore, isFalse);
    });
  });

  // ==================== upOrder / upGroup ====================

  group('upOrder', () {
    test('updates order by URL and value', () async {
      await dao.insertBookSource(
        bookSource: createTestSource(url: 'a', name: 'A'),
      );
      await dao.upOrder(bookSourceUrl: 'a', customOrder: 99);
      final source = await dao.getBookSource('a');
      expect(source!.customOrder, 99);
    });

    test('updates order by single source object', () async {
      await dao.insertBookSource(
        bookSource: createTestSource(url: 'a', name: 'A'),
      );
      await dao.upOrder(
        bookSource: createTestSource(url: 'a', name: 'A', customOrder: 50),
      );
      final source = await dao.getBookSource('a');
      expect(source!.customOrder, 50);
    });

    test('updates order by list of sources', () async {
      await dao.insertBookSource(
        bookSourcesList: [
          createTestSource(url: 'a', name: 'A'),
          createTestSource(url: 'b', name: 'B'),
        ],
      );
      await dao.upOrder(
        bookSourcesList: [
          createTestSource(url: 'a', name: 'A', customOrder: 10),
          createTestSource(url: 'b', name: 'B', customOrder: 20),
        ],
      );
      final sourceA = await dao.getBookSource('a');
      final sourceB = await dao.getBookSource('b');
      expect(sourceA!.customOrder, 10);
      expect(sourceB!.customOrder, 20);
    });
  });

  group('upGroup', () {
    test('updates group by URL', () async {
      await dao.insertBookSource(
        bookSource: createTestSource(url: 'a', name: 'A', group: 'Old'),
      );
      await dao.upGroup(bookSourceUrl: 'a', bookSourceGroup: 'New');
      final source = await dao.getBookSource('a');
      expect(source!.bookSourceGroup, 'New');
    });

    test('updates group by list of sources', () async {
      await dao.insertBookSource(
        bookSourcesList: [
          createTestSource(url: 'a', name: 'A', group: 'Old'),
          createTestSource(url: 'b', name: 'B', group: 'Old'),
        ],
      );
      await dao.upGroup(
        bookSourcesList: [
          createTestSource(url: 'a', name: 'A', group: 'UpdatedA'),
          createTestSource(url: 'b', name: 'B', group: 'UpdatedB'),
        ],
      );
      final sourceA = await dao.getBookSource('a');
      final sourceB = await dao.getBookSource('b');
      expect(sourceA!.bookSourceGroup, 'UpdatedA');
      expect(sourceB!.bookSourceGroup, 'UpdatedB');
    });
  });

  // ==================== minOrder / maxOrder / hasDuplicateOrder ====================

  group('minOrder and maxOrder', () {
    test('returns 0 when no sources exist', () async {
      expect(await dao.minOrder, 0);
      expect(await dao.maxOrder, 0);
    });

    test('returns correct min and max order values', () async {
      await dao.insertBookSource(
        bookSourcesList: [
          createTestSource(url: 'a', name: 'A', customOrder: 5),
          createTestSource(url: 'b', name: 'B', customOrder: 1),
          createTestSource(url: 'c', name: 'C', customOrder: 10),
        ],
      );
      expect(await dao.minOrder, 1);
      expect(await dao.maxOrder, 10);
    });
  });

  group('hasDuplicateOrder', () {
    test('returns false when no sources exist', () async {
      expect(await dao.hasDuplicateOrder(), isFalse);
    });

    test('returns false when all orders are unique', () async {
      await dao.insertBookSource(
        bookSourcesList: [
          createTestSource(url: 'a', name: 'A', customOrder: 1),
          createTestSource(url: 'b', name: 'B', customOrder: 2),
        ],
      );
      expect(await dao.hasDuplicateOrder(), isFalse);
    });

    test('returns true when duplicate orders exist', () async {
      await dao.insertBookSource(
        bookSourcesList: [
          createTestSource(url: 'a', name: 'A', customOrder: 1),
          createTestSource(url: 'b', name: 'B', customOrder: 1),
        ],
      );
      expect(await dao.hasDuplicateOrder(), isTrue);
    });
  });

  // ==================== getEnabledByType / getBookSourceAddBook ====================

  group('getEnabledByType', () {
    test('returns sources of given type with non-NONE bookUrlPattern', () async {
      await dao.insertBookSource(
        bookSourcesList: [
          createTestSource(url: 'a', name: 'A', bookUrlPattern: 'https://'),
          createTestSource(url: 'b', name: 'B', bookUrlPattern: 'NONE'),
          createTestSource(
            url: 'c',
            name: 'C',
            type: 1,
            bookUrlPattern: 'https://',
          ),
          createTestSource(
            url: 'd',
            name: 'D',
            enabled: false,
            bookUrlPattern: 'https://',
          ),
        ],
      );
      final results = await dao.getEnabledByType(0);
      // getEnabledByType filters by type and bookUrlPattern (not NONE),
      // but does NOT filter by enabled flag (matches original Android project)
      expect(results.length, 2);
      expect(results.every((s) => s.bookSourceType == 0), isTrue);
      expect(results.every((s) => s.bookUrlPattern != 'NONE'), isTrue);
    });
  });

  group('getBookSourceAddBook', () {
    test('returns enabled source matching URL', () async {
      await dao.insertBookSource(
        bookSource: createTestSource(url: 'a', name: 'A'),
      );
      final source = await dao.getBookSourceAddBook('a');
      expect(source, isNotNull);
      expect(source!.bookSourceName, 'A');
    });

    test('returns null for disabled source', () async {
      await dao.insertBookSource(
        bookSource: createTestSource(url: 'a', name: 'A', enabled: false),
      );
      final source = await dao.getBookSourceAddBook('a');
      expect(source, isNull);
    });
  });

  // ==================== noGroup / allNoGroup ====================

  group('noGroup and allNoGroup', () {
    test('noGroup returns sources with null or empty group', () async {
      await dao.insertBookSource(
        bookSourcesList: [
          createTestSource(url: 'a', name: 'A'),
          createTestSource(url: 'b', name: 'B', group: ''),
          createTestSource(url: 'c', name: 'C', group: 'Fantasy'),
        ],
      );
      final noGroup = await dao.noGroup;
      expect(noGroup.length, 2);
    });

    test('allNoGroup also includes sources with 未分组 in group', () async {
      await dao.insertBookSource(
        bookSourcesList: [
          createTestSource(url: 'a', name: 'A'),
          createTestSource(url: 'b', name: 'B', group: '未分组'),
          createTestSource(url: 'c', name: 'C', group: 'Fantasy'),
        ],
      );
      final allNoGroup = await dao.allNoGroup;
      expect(allNoGroup.length, 2);
    });
  });

  // ==================== allEnabledExplore / allDisabledExplore / allLogin ====================

  group('allEnabledExplore and allDisabledExplore', () {
    test(
      'allEnabledExplore returns sources with enabledExplore=true',
      () async {
        await dao.insertBookSource(
          bookSourcesList: [
            createTestSource(url: 'a', name: 'A'),
            createTestSource(url: 'b', name: 'B', enabledExplore: false),
          ],
        );
        final enabled = await dao.allEnabledExplore;
        expect(enabled.length, 1);
        expect(enabled.first.enabledExplore, isTrue);
      },
    );

    test(
      'allDisabledExplore returns sources with enabledExplore=false',
      () async {
        await dao.insertBookSource(
          bookSourcesList: [
            createTestSource(url: 'a', name: 'A'),
            createTestSource(url: 'b', name: 'B', enabledExplore: false),
          ],
        );
        final disabled = await dao.allDisabledExplore;
        expect(disabled.length, 1);
        expect(disabled.first.enabledExplore, isFalse);
      },
    );
  });

  group('allLogin', () {
    test('returns sources with non-empty loginUrl', () async {
      await dao.insertBookSource(
        bookSourcesList: [
          createTestSource(url: 'a', name: 'A', loginUrl: 'https://login.com'),
          createTestSource(url: 'b', name: 'B'),
          createTestSource(url: 'c', name: 'C', loginUrl: ''),
        ],
      );
      final login = await dao.allLogin;
      expect(login.length, 1);
      expect(login.first.bookSourceUrl, 'a');
    });
  });

  // ==================== allGroups / allEnabledGroups ====================

  group('allGroups and allEnabledGroups', () {
    test('allGroups returns distinct groups split and sorted', () async {
      await dao.insertBookSource(
        bookSourcesList: [
          createTestSource(url: 'a', name: 'A', group: 'Fantasy,SciFi'),
          createTestSource(url: 'b', name: 'B', group: 'SciFi,Horror'),
        ],
      );
      final groups = await dao.allGroups();
      expect(groups, containsAll(['Fantasy', 'SciFi', 'Horror']));
    });

    test('allEnabledGroups returns groups from enabled sources only', () async {
      await dao.insertBookSource(
        bookSourcesList: [
          createTestSource(url: 'a', name: 'A', group: 'Fantasy'),
          createTestSource(
            url: 'b',
            name: 'B',
            group: 'Horror',
            enabled: false,
          ),
        ],
      );
      final groups = await dao.allEnabledGroups();
      expect(groups, ['Fantasy']);
    });
  });

  // ==================== allPart / allEnabledPart ====================

  group('allPart and allEnabledPart', () {
    test('allPart returns all sources as BookSourcePart', () async {
      await dao.insertBookSource(
        bookSourcesList: [
          createTestSource(url: 'a', name: 'A'),
          createTestSource(url: 'b', name: 'B'),
        ],
      );
      final parts = await dao.allPart;
      expect(parts.length, 2);
    });

    test(
      'allEnabledPart returns only enabled sources as BookSourcePart',
      () async {
        await dao.insertBookSource(
          bookSourcesList: [
            createTestSource(url: 'a', name: 'A'),
            createTestSource(url: 'b', name: 'B', enabled: false),
          ],
        );
        final parts = await dao.allEnabledPart;
        expect(parts.length, 1);
        expect(parts.first.enabled, isTrue);
      },
    );
  });
  group('flowSearchWithCheckDetail', () {
    test('按校验详情筛选并携带 JOIN 字段', () async {
      await dao.insertBookSource(
        bookSource: createTestSource(
          url: 'https://a',
          name: '源A',
          bookSourceComment: '普通',
        ),
      );
      await dao.insertBookSource(
        bookSource: createTestSource(
          url: 'https://b',
          name: '源B',
          bookSourceComment: '普通',
        ),
      );
      await db.customStatement(
        "INSERT INTO book_source_check_states "
        "(book_source_url, revision, source_revision, status, checked_at, detail) "
        "VALUES ('https://a', 'rev-1', 'src-1', 'FAILED', 123, '搜索失效')",
      );

      final matched = await dao.flowSearchWithCheckDetail('失效').first;
      expect(matched.map((source) => source.bookSourceUrl), ['https://a']);
      expect(matched.single.checkStatus, 'FAILED');
      expect(matched.single.checkRevision, 'rev-1');
      expect(matched.single.sourceRevision, 'src-1');
      expect(matched.single.checkedAt, 123);
      expect(matched.single.checkDetail, '搜索失效');

      final all = await dao.flowSearchWithCheckDetail('源').first;
      final b = all.singleWhere(
        (source) => source.bookSourceUrl == 'https://b',
      );
      expect(b.checkStatus, 'NEEDS_CHECK');
      expect(b.checkDetail, '');
    });
  });
}
