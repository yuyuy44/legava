import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/data/app_database_schema.dart' hide RssSource;
import 'package:legava_flutter/data/dao/rss_source_dao.dart';
import 'package:legava_flutter/data/entities/rss_source.dart';
import 'package:legava_flutter/data/repository/rss_source_repository.dart';

AppDatabase createTestDb() => AppDatabase(NativeDatabase.memory());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late RssSourceRepository repo;

  setUp(() {
    db = createTestDb();
    repo = RssSourceRepository(dao: RssSourceDao(db));
  });

  tearDown(() async {
    await db.close();
  });

  RssSource s(
    String url, {
    String name = 'n',
    String? group,
    bool enabled = true,
    int order = 0,
  }) =>
      RssSource(
        sourceUrl: url,
        sourceName: name,
        sourceGroup: group,
        enabled: enabled,
        customOrder: order,
      );

  group('查询', () {
    test('all / findByKey / exists / count', () async {
      await repo.insert(rssSource: s('u1'));
      expect(await repo.all(), hasLength(1));
      expect((await repo.findByKey('u1'))?.sourceName, 'n');
      expect(await repo.exists('u1'), isTrue);
      expect(await repo.exists('missing'), isFalse);
      expect(await repo.count(), 1);
    });

    test('getByGroup / noGroup 按分组过滤', () async {
      await repo.insert(rssSourcesList: [
        s('u1', group: 'A'),
        s('u2', group: 'B'),
        s('u3'),
      ]);
      expect(await repo.getByGroup('A'), hasLength(1));
      expect(await repo.noGroup(), hasLength(1));
    });

    test('allGroups / minOrder / maxOrder', () async {
      await repo.insert(rssSourcesList: [
        s('u1', group: 'A', order: 5),
        s('u2', group: 'A', order: 15),
      ]);
      expect(await repo.allGroups(), contains('A'));
      expect(await repo.minOrder, 5);
      expect(await repo.maxOrder, 15);
    });

    test('watchAll 在数据变更后推送新值', () async {
      final emitted = <int>[];
      final sub = repo.watchAll().listen((list) => emitted.add(list.length));

      await repo.insert(rssSource: s('u1'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await sub.cancel();

      expect(emitted, contains(1));
    });
  });

  group('写入', () {
    test('update 修改名称', () async {
      await repo.insert(rssSource: s('u1'));
      await repo.update(rssSource: s('u1').copyWith(sourceName: 'renamed'));
      expect((await repo.findByKey('u1'))?.sourceName, 'renamed');
    });

    test('setEnabled 切换启用状态', () async {
      await repo.insert(rssSource: s('u1', enabled: true));
      await repo.setEnabled(sourceUrl: 'u1', enable: false);
      expect((await repo.findByKey('u1'))?.enabled, isFalse);
    });

    test('updateGroup 变更分组', () async {
      await repo.insert(rssSource: s('u1', group: 'A'));
      await repo.updateGroup(sourceUrl: 'u1', sourceGroup: 'C');
      expect((await repo.findByKey('u1'))?.sourceGroup, 'C');
    });

    test('updateOrder 变更排序', () async {
      await repo.insert(rssSource: s('u1', order: 0));
      await repo.updateOrder(sourceUrl: 'u1', customOrder: 7);
      expect((await repo.findByKey('u1'))?.customOrder, 7);
    });

    test('remove 按 URL 删除', () async {
      await repo.insert(rssSource: s('u1'));
      await repo.remove(url: 'u1');
      expect(await repo.findByKey('u1'), isNull);
    });
  });
}
