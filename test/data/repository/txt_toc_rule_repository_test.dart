import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/data/app_database_schema.dart' hide TxtTocRule;
import 'package:legava_flutter/data/dao/txt_toc_rule_dao.dart';
import 'package:legava_flutter/data/entities/txt_toc_rule.dart';
import 'package:legava_flutter/data/repository/txt_toc_rule_repository.dart';

AppDatabase createTestDb() => AppDatabase(NativeDatabase.memory());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late TxtTocRuleRepository repo;

  setUp(() {
    db = createTestDb();
    repo = TxtTocRuleRepository(dao: TxtTocRuleDao(db));
  });

  tearDown(() async {
    await db.close();
  });

  // 显式传入 id：实体默认 id 由 DateTime.now() 生成，批量构造同毫秒会主键碰撞。
  TxtTocRule tr(
    int id, {
    String name = 'n',
    bool enable = true,
    int serial = -1,
  }) =>
      TxtTocRule(id: id, name: name, enable: enable, serialNumber: serial);

  group('查询', () {
    test('all / count / findById', () async {
      await repo.insert(rule: tr(1, name: 'a'));
      expect(await repo.count(), 1);
      expect((await repo.findById(1))?.name, 'a');
      expect(await repo.findById(999), isNull);
    });

    test('enabled / disabled 按启用状态过滤', () async {
      await repo.insert(ruleList: [tr(2, enable: true), tr(3, enable: false)]);
      expect(await repo.enabled(), hasLength(1));
      expect(await repo.disabled(), hasLength(1));
    });

    test('watchAll 在数据变更后推送新值', () async {
      final emitted = <int>[];
      final sub = repo.watchAll().listen((list) => emitted.add(list.length));

      await repo.insert(rule: tr(4, name: 'a'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await sub.cancel();

      expect(emitted, contains(1));
    });
  });

  group('写入', () {
    test('insert 单条与批量', () async {
      await repo.insert(rule: tr(5));
      await repo.insert(ruleList: [tr(6, name: 'b'), tr(7, name: 'c')]);
      expect(await repo.count(), 3);
    });

    test('update 修改规则', () async {
      await repo.insert(rule: tr(8, name: 'a'));
      await repo.update(rule: tr(8).copyWith(name: 'renamed', rule: 'x'));
      expect((await repo.findById(8))?.name, 'renamed');
    });

    test('remove 删除规则', () async {
      await repo.insert(rule: tr(9, name: 'a'));
      await repo.remove(rule: tr(9).copyWith(id: 9));
      expect(await repo.count(), 0);
    });

    test('deleteDefault 仅删除 id < 0 的记录', () async {
      await repo.insert(ruleList: [tr(-1, name: 'def'), tr(10, name: 'keep')]);
      await repo.deleteDefault();
      expect(await repo.count(), 1);
      expect((await repo.findById(10))?.name, 'keep');
    });
  });
}
