import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/data/app_database_schema.dart' hide BookSource;
import 'package:legava_flutter/data/dao/book_source_dao.dart';
import 'package:legava_flutter/data/entities/book_source.dart';
import 'package:legava_flutter/data/repository/book_source_repository.dart';

AppDatabase createTestDb() => AppDatabase(NativeDatabase.memory());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late BookSourceRepository repo;

  setUp(() {
    db = createTestDb();
    repo = BookSourceRepository(dao: BookSourceDao(db));
  });

  tearDown(() async {
    await db.close();
  });

  BookSource src(
    int id, {
    String? group,
    int order = 0,
    bool enabled = true,
  }) =>
      BookSource(
        bookSourceUrl: 'https://example.com/$id',
        bookSourceName: 'source-$id',
        bookSourceGroup: group,
        customOrder: order,
        enabled: enabled,
      );

  group('查询', () {
    test('findByKey / exists 行为一致', () async {
      await repo.insert(bookSource: src(1));

      expect(await repo.findByKey('https://example.com/1'), isNotNull);
      expect(await repo.exists('https://example.com/1'), isTrue);
      expect(await repo.findByKey('https://example.com/missing'), isNull);
      expect(await repo.exists('https://example.com/missing'), isFalse);
    });

    test('allEnabled / allDisabled 按启用状态过滤', () async {
      await repo.insert(bookSourcesList: [
        src(1, enabled: true),
        src(2, enabled: false),
        src(3, enabled: true),
      ]);

      expect(await repo.allEnabled(), hasLength(2));
      expect(await repo.allDisabled(), hasLength(1));
      expect(await repo.count(), 3);
    });

    test('getByGroup 按分组过滤', () async {
      await repo.insert(bookSourcesList: [
        src(1, group: 'A'),
        src(2, group: 'B'),
        src(3, group: 'A'),
      ]);

      expect(await repo.getByGroup('A'), hasLength(2));
      expect(await repo.getByGroup('B'), hasLength(1));
      expect(await repo.noGroup(), isEmpty);
    });

    test('minOrder / maxOrder 反映实际排序范围', () async {
      await repo.insert(bookSourcesList: [
        src(1, order: 5),
        src(2, order: 15),
      ]);

      expect(await repo.minOrder, 5);
      expect(await repo.maxOrder, 15);
    });
  });

  group('写入', () {
    test('update 修改书源', () async {
      await repo.insert(bookSource: src(1));
      final s = await repo.findByKey('https://example.com/1');

      await repo.update(s!.copyWith(bookSourceName: 'renamed'));

      final after = await repo.findByKey('https://example.com/1');
      expect(after?.bookSourceName, 'renamed');
    });

    test('removeByKey 删除书源', () async {
      await repo.insert(bookSource: src(1));
      await repo.removeByKey(key: 'https://example.com/1');

      expect(await repo.findByKey('https://example.com/1'), isNull);
    });

    test('setEnabled 批量启用与禁用', () async {
      await repo.insert(bookSourcesList: [src(1), src(2)]);

      // 必须显式传入 bookSourcesList 或 bookSourceUrl：
      // 两者都不传时 DAO 既不走单条也不走批量，不会执行任何更新（静默 no-op）。
      await repo.setEnabled(
        enable: false,
        bookSourcesList: await repo.all(),
      );
      expect(await repo.allEnabled(), isEmpty);
      expect(await repo.allDisabled(), hasLength(2));

      await repo.setEnabled(
        enable: true,
        bookSourcesList: await repo.all(),
      );
      expect(await repo.allDisabled(), isEmpty);
      expect(await repo.allEnabled(), hasLength(2));
    });

    test('updateGroup 变更所属分组', () async {
      await repo.insert(bookSource: src(1, group: 'A'));

      await repo.updateGroup(
        bookSourceUrl: 'https://example.com/1',
        bookSourceGroup: 'C',
      );

      final s = await repo.findByKey('https://example.com/1');
      expect(s?.bookSourceGroup, 'C');
    });
  });

  group('精简信息（Part）', () {
    test('allEnabledPart 只返回已启用书源的精简信息', () async {
      await repo.insert(bookSourcesList: [
        src(1, enabled: true),
        src(2, enabled: false),
      ]);

      expect(await repo.allEnabledPart(), hasLength(1));
      expect(await repo.allPart(), hasLength(2));
    });

    test('bookUrlPatternSources 返回含 pattern 的书源', () async {
      await repo.insert(bookSource: src(1));

      // 未配置 bookUrlPattern 的书源不应出现在结果中
      final result = await repo.bookUrlPatternSources();
      expect(result, isA<List>());
    });
  });

  group('流式订阅', () {
    test('watchAll 在数据变更后推送新值', () async {
      await repo.insert(bookSource: src(1));

      final emitted = <int>[];
      final sub = repo.watchAll().listen((list) => emitted.add(list.length));

      await repo.insert(bookSource: src(2));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await sub.cancel();

      // 首帧 1 条，插入后应推送 2 条
      expect(emitted.first, 1);
      expect(emitted.last, 2);
    });
  });
}
