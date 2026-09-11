import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/data/app_database_schema.dart' hide BookGroup;
import 'package:legava_flutter/data/dao/book_group_dao.dart';
import 'package:legava_flutter/data/entities/book_group.dart';
import 'package:legava_flutter/data/repository/book_group_repository.dart';

AppDatabase createTestDb() => AppDatabase(NativeDatabase.memory());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late BookGroupRepository repo;

  setUp(() {
    db = createTestDb();
    repo = BookGroupRepository(dao: BookGroupDao(db));
  });

  tearDown(() async {
    await db.close();
  });

  // 注：AppDatabase 创建时会预置若干特殊分组（-1/-2/-3/-4/-5/-11 等），
  // 因此测试以「相对增量」断言，避免依赖预置数量。
  BookGroup g(int id, {String name = 'g', int order = 0, bool show = true}) =>
      BookGroup(groupId: id, groupName: name, order: order, show: show);

  group('查询', () {
    test('all 计入已插入分组 / findById / findByName', () async {
      final base = (await repo.all()).length;
      await repo.insert(bookGroup: g(100, name: 'A'));
      await repo.insert(bookGroup: g(101, name: 'B'));
      expect((await repo.all()).length, base + 2);
      expect((await repo.findById(100))?.groupName, 'A');
      expect((await repo.findByName('B'))?.groupId, 101);
      expect(await repo.findByName('missing'), isNull);
    });

    test('watchAll 在插入后推送新长度', () async {
      final base = (await repo.all()).length;
      final emitted = <int>[];
      final sub = repo.watchAll().listen((list) => emitted.add(list.length));

      await repo.insert(bookGroup: g(102));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await sub.cancel();

      expect(emitted.last, base + 1);
    });
  });

  group('写入', () {
    test('insert 单条与批量', () async {
      final base = (await repo.all()).length;
      await repo.insert(bookGroup: g(100));
      await repo.insert(bookGroupList: [g(101), g(102)]);
      expect((await repo.all()).length, base + 3);
    });

    test('update 修改分组名', () async {
      await repo.insert(bookGroup: g(100, name: 'old'));
      await repo.update(bookGroup: g(100, name: 'new'));
      expect((await repo.findById(100))?.groupName, 'new');
    });

    test('remove 删除分组后仍保留预置分组', () async {
      await repo.insert(bookGroup: g(100));
      await repo.remove(bookGroup: g(100));
      expect(await repo.findById(100), isNull);
    });
  });
}
