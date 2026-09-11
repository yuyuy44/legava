import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/data/app_database_schema.dart' hide RssStar;
import 'package:legava_flutter/data/dao/rss_star_dao.dart';
import 'package:legava_flutter/data/entities/rss_star.dart';
import 'package:legava_flutter/data/repository/rss_star_repository.dart';

AppDatabase createTestDb() => AppDatabase(NativeDatabase.memory());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late RssStarRepository repo;

  setUp(() {
    db = createTestDb();
    repo = RssStarRepository(dao: RssStarDao(db));
  });

  tearDown(() async {
    await db.close();
  });

  RssStar st(
    String origin,
    String link, {
    String title = 't',
    String group = '默认分组',
  }) =>
      RssStar(origin: origin, link: link, title: title, group: group);

  group('查询', () {
    test('all / find 按 源+链接 命中', () async {
      await repo.insert(star: st('o1', 'l1', title: 'hi'));
      expect(await repo.all(), hasLength(1));
      expect((await repo.find('o1', 'l1'))?.title, 'hi');
      expect(await repo.find('o1', 'missing'), isNull);
    });

    test('watchAll 在数据变更后推送', () async {
      final emitted = <int>[];
      final sub = repo.watchAll().listen((list) => emitted.add(list.length));

      await repo.insert(star: st('o1', 'l1'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await sub.cancel();

      expect(emitted, contains(1));
    });

    test('watchGroups 推送分组名', () async {
      final emitted = <List<String>>[];
      final sub = repo.watchGroups().listen(emitted.add);

      await repo.insert(star: st('o1', 'l1', group: 'G'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await sub.cancel();

      expect(emitted.last, contains('G'));
    });
  });

  group('写入', () {
    test('insert 单条与批量', () async {
      await repo.insert(star: st('o1', 'l1'));
      await repo.insert(starList: [st('o1', 'l2'), st('o2', 'l1')]);
      expect(await repo.all(), hasLength(3));
    });

    test('update 修改分组', () async {
      await repo.insert(star: st('o1', 'l1', group: 'old'));
      await repo.update(star: st('o1', 'l1', group: 'new'));
      expect((await repo.find('o1', 'l1'))?.group, 'new');
    });

    test('remove 按链接删除', () async {
      await repo.insert(star: st('o1', 'l1'));
      await repo.remove(origin: 'o1', link: 'l1');
      expect(await repo.all(), isEmpty);
    });

    test('removeByGroup 删除整组', () async {
      await repo.insert(starList: [
        st('o1', 'l1', group: 'G'),
        st('o1', 'l2', group: 'G'),
      ]);
      await repo.removeByGroup('G');
      expect(await repo.all(), isEmpty);
    });

    test('deleteAll 清空全部', () async {
      await repo.insert(star: st('o1', 'l1'));
      await repo.deleteAll();
      expect(await repo.all(), isEmpty);
    });
  });
}
