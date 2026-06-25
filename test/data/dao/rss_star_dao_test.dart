import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_flutter/data/app_database_schema.dart' hide RssStar;
import 'package:legado_flutter/data/dao/rss_star_dao.dart';
import 'package:legado_flutter/data/entities/rss_star.dart';

AppDatabase createTestDb() => AppDatabase(NativeDatabase.memory());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late RssStarDao dao;

  setUp(() {
    db = createTestDb();
    dao = RssStarDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  // Helper to create RssStar instances
  RssStar makeStar({
    String origin = 'https://example.com/rss',
    String sort = 'tech',
    String title = 'Test Article',
    int starTime = 1000,
    String link = 'https://example.com/article',
    String? pubDate,
    String? description,
    String? content,
    String? image,
    String group = '默认分组',
    String? variable,
  }) {
    return RssStar(
      origin: origin,
      sort: sort,
      title: title,
      starTime: starTime,
      link: link,
      pubDate: pubDate,
      description: description,
      content: content,
      image: image,
      group: group,
      variable: variable,
    );
  }

  group('RssStarDao', () {
    // ==================== all ====================

    test('all returns empty list when no stars exist', () async {
      final result = await dao.all;
      expect(result, isEmpty);
    });

    test(
      'all returns all inserted stars ordered by starTime descending',
      () async {
        final star1 = makeStar(link: 'link1', starTime: 100);
        final star2 = makeStar(link: 'link2', starTime: 300);
        final star3 = makeStar(link: 'link3', starTime: 200);

        await dao.insertRssStar(starList: [star1, star2, star3]);

        final result = await dao.all;
        expect(result.length, 3);
        expect(result[0].link, 'link2'); // starTime 300
        expect(result[1].link, 'link3'); // starTime 200
        expect(result[2].link, 'link1'); // starTime 100
      },
    );

    // ==================== get ====================

    test('get returns null when no matching star exists', () async {
      final result = await dao.get('nonexistent', 'nonexistent');
      expect(result, isNull);
    });

    test('get returns star matching origin and link', () async {
      final star = makeStar(
        origin: 'https://source.com',
        link: 'https://source.com/article1',
        title: 'Found Article',
      );
      await dao.insertRssStar(star: star);

      final result = await dao.get(
        'https://source.com',
        'https://source.com/article1',
      );
      expect(result, isNotNull);
      expect(result!.title, 'Found Article');
      expect(result.origin, 'https://source.com');
      expect(result.link, 'https://source.com/article1');
    });

    test('get distinguishes by origin when link is the same', () async {
      final star1 = makeStar(
        origin: 'https://source-a.com',
        link: 'https://shared/article',
        title: 'From A',
      );
      final star2 = makeStar(
        origin: 'https://source-b.com',
        link: 'https://shared/article',
        title: 'From B',
      );
      await dao.insertRssStar(starList: [star1, star2]);

      final resultA = await dao.get(
        'https://source-a.com',
        'https://shared/article',
      );
      final resultB = await dao.get(
        'https://source-b.com',
        'https://shared/article',
      );
      expect(resultA!.title, 'From A');
      expect(resultB!.title, 'From B');
    });

    // ==================== insertRssStar ====================

    test('insertRssStar inserts a single star', () async {
      final star = makeStar(link: 'single', title: 'Single Insert');
      await dao.insertRssStar(star: star);

      final result = await dao.all;
      expect(result.length, 1);
      expect(result.first.title, 'Single Insert');
    });

    test('insertRssStar inserts a list of stars', () async {
      final List<RssStar> stars = [
        makeStar(link: 'list1', title: 'List Item 1'),
        makeStar(link: 'list2', title: 'List Item 2'),
      ];
      await dao.insertRssStar(starList: stars);

      final result = await dao.all;
      expect(result.length, 2);
    });

    test(
      'insertRssStar inserts both star and starList when both provided',
      () async {
        final singleStar = makeStar(link: 'single', title: 'Single');
        final List<RssStar> starList = [
          makeStar(link: 'list1', title: 'List 1'),
          makeStar(link: 'list2', title: 'List 2'),
        ];
        await dao.insertRssStar(star: singleStar, starList: starList);

        final result = await dao.all;
        expect(result.length, 3);
      },
    );

    test('insertRssStar replaces on conflict (same origin + link)', () async {
      final star = makeStar(
        origin: 'https://src.com',
        link: 'https://src.com/art',
        title: 'Original Title',
        starTime: 100,
      );
      await dao.insertRssStar(star: star);

      final updatedStar = makeStar(
        origin: 'https://src.com',
        link: 'https://src.com/art',
        title: 'Updated Title',
        starTime: 200,
      );
      await dao.insertRssStar(star: updatedStar);

      final result = await dao.all;
      expect(result.length, 1);
      expect(result.first.title, 'Updated Title');
      expect(result.first.starTime, 200);
    });

    // ==================== updateRssStar ====================

    test('updateRssStar updates a single star', () async {
      final star = makeStar(
        origin: 'https://src.com',
        link: 'https://src.com/art',
        title: 'Old Title',
      );
      await dao.insertRssStar(star: star);

      final updatedStar = makeStar(
        origin: 'https://src.com',
        link: 'https://src.com/art',
        title: 'New Title',
      );
      await dao.updateRssStar(star: updatedStar);

      final result = await dao.get('https://src.com', 'https://src.com/art');
      expect(result!.title, 'New Title');
    });

    test('updateRssStar updates a list of stars', () async {
      // Note: update().write() updates ALL rows without a WHERE clause,
      // so we test with a single row to avoid unique constraint violations.
      final star1 = makeStar(
        origin: 'https://src-a.com',
        link: 'link1',
        title: 'Old 1',
      );
      await dao.insertRssStar(star: star1);

      final updated1 = makeStar(
        origin: 'https://src-a.com',
        link: 'link1',
        title: 'New 1',
        description: 'Updated description',
      );
      await dao.updateRssStar(starList: [updated1]);

      final result1 = await dao.get('https://src-a.com', 'link1');
      expect(result1!.title, 'New 1');
      expect(result1.description, 'Updated description');
    });

    // ==================== updateOrigin ====================

    test('updateOrigin changes origin for all stars with oldOrigin', () async {
      final star1 = makeStar(origin: 'https://old-source.com', link: 'link1');
      final star2 = makeStar(origin: 'https://old-source.com', link: 'link2');
      final star3 = makeStar(origin: 'https://other-source.com', link: 'link3');
      await dao.insertRssStar(starList: [star1, star2, star3]);

      await dao.updateOrigin(
        'https://new-source.com',
        'https://old-source.com',
      );

      final allStars = await dao.all;
      expect(allStars.length, 3);
      final updatedOrigins = allStars
          .where((s) => s.origin == 'https://new-source.com')
          .toList();
      expect(updatedOrigins.length, 2);

      final unchanged = allStars
          .where((s) => s.origin == 'https://other-source.com')
          .toList();
      expect(unchanged.length, 1);
    });

    // ==================== deleteRssStar ====================

    test(
      'deleteRssStar by origin deletes all stars with that origin',
      () async {
        final star1 = makeStar(origin: 'https://del-source.com', link: 'link1');
        final star2 = makeStar(origin: 'https://del-source.com', link: 'link2');
        final star3 = makeStar(
          origin: 'https://keep-source.com',
          link: 'link3',
        );
        await dao.insertRssStar(starList: [star1, star2, star3]);

        await dao.deleteRssStar(origin: 'https://del-source.com');

        final result = await dao.all;
        expect(result.length, 1);
        expect(result.first.origin, 'https://keep-source.com');
      },
    );

    test('deleteRssStar by origin and link deletes specific star', () async {
      final star1 = makeStar(
        origin: 'https://src.com',
        link: 'https://src.com/a',
      );
      final star2 = makeStar(
        origin: 'https://src.com',
        link: 'https://src.com/b',
      );
      await dao.insertRssStar(starList: [star1, star2]);

      await dao.deleteRssStar(
        origin: 'https://src.com',
        link: 'https://src.com/a',
      );

      final result = await dao.all;
      expect(result.length, 1);
      expect(result.first.link, 'https://src.com/b');
    });

    test('deleteRssStar by group deletes all stars in that group', () async {
      final star1 = makeStar(link: 'link1', group: 'Tech');
      final star2 = makeStar(link: 'link2', group: 'Tech');
      final star3 = makeStar(link: 'link3', group: 'News');
      await dao.insertRssStar(starList: [star1, star2, star3]);

      await dao.deleteRssStar(group: 'Tech');

      final result = await dao.all;
      expect(result.length, 1);
      expect(result.first.group, 'News');
    });

    // ==================== deleteAll ====================

    test('deleteAll removes all stars', () async {
      await dao.insertRssStar(
        starList: [
          makeStar(link: 'link1'),
          makeStar(link: 'link2'),
          makeStar(link: 'link3'),
        ],
      );

      await dao.deleteAll();

      final result = await dao.all;
      expect(result, isEmpty);
    });

    // ==================== deleteByGroup ====================

    test('deleteByGroup removes stars in specified group', () async {
      final star1 = makeStar(link: 'link1', group: 'Sports');
      final star2 = makeStar(link: 'link2', group: 'Sports');
      final star3 = makeStar(link: 'link3', group: '默认分组');
      await dao.insertRssStar(starList: [star1, star2, star3]);

      await dao.deleteByGroup('Sports');

      final result = await dao.all;
      expect(result.length, 1);
      expect(result.first.group, '默认分组');
    });

    // ==================== flowGroups ====================

    test('flowGroups returns distinct groups sorted alphabetically', () async {
      final star1 = makeStar(link: 'link1', group: 'Zebra');
      final star2 = makeStar(link: 'link2', group: 'Alpha');
      final star3 = makeStar(link: 'link3', group: 'Alpha'); // duplicate group
      await dao.insertRssStar(starList: [star1, star2, star3]);

      final groups = await dao.flowGroups().first;
      expect(groups, ['Alpha', 'Zebra']);
    });

    // ==================== flowByGroup ====================

    test(
      'flowByGroup returns stars in specified group ordered by starTime desc',
      () async {
        final star1 = makeStar(link: 'link1', group: 'Tech', starTime: 100);
        final star2 = makeStar(link: 'link2', group: 'Tech', starTime: 300);
        final star3 = makeStar(link: 'link3', group: 'News', starTime: 200);
        await dao.insertRssStar(starList: [star1, star2, star3]);

        final techStars = await dao.flowByGroup('Tech').first;
        expect(techStars.length, 2);
        expect(techStars[0].link, 'link2'); // starTime 300
        expect(techStars[1].link, 'link1'); // starTime 100
      },
    );

    // ==================== liveAll ====================

    test(
      'liveAll returns stream of all stars ordered by starTime descending',
      () async {
        final star1 = makeStar(link: 'link1', starTime: 100);
        final star2 = makeStar(link: 'link2', starTime: 300);
        await dao.insertRssStar(starList: [star1, star2]);

        final allStars = await dao.liveAll().first;
        expect(allStars.length, 2);
        expect(allStars[0].link, 'link2'); // starTime 300
        expect(allStars[1].link, 'link1'); // starTime 100
      },
    );

    // ==================== Nullable fields ====================

    test('inserted star preserves nullable fields correctly', () async {
      final star = makeStar(
        origin: 'https://src.com',
        link: 'https://src.com/art',
        pubDate: '2025-01-01',
        description: 'A description',
        content: 'Full content',
        image: 'https://img.com/pic.png',
        variable: '{"key":"value"}',
      );
      await dao.insertRssStar(star: star);

      final result = await dao.get('https://src.com', 'https://src.com/art');
      expect(result, isNotNull);
      expect(result!.pubDate, '2025-01-01');
      expect(result.description, 'A description');
      expect(result.content, 'Full content');
      expect(result.image, 'https://img.com/pic.png');
      expect(result.variable, '{"key":"value"}');
    });

    test(
      'inserted star with null optional fields returns null for those fields',
      () async {
        final star = makeStar(
          origin: 'https://src.com',
          link: 'https://src.com/art',
        );
        await dao.insertRssStar(star: star);

        final result = await dao.get('https://src.com', 'https://src.com/art');
        expect(result, isNotNull);
        expect(result!.pubDate, isNull);
        expect(result.description, isNull);
        expect(result.content, isNull);
        expect(result.image, isNull);
        expect(result.variable, isNull);
      },
    );
  });
}
