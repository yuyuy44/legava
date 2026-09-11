import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/data/app_database_schema.dart' hide DictRule;
import 'package:legava_flutter/data/dao/dict_rule_dao.dart';
import 'package:legava_flutter/data/entities/dict_rule.dart';
import 'package:legava_flutter/data/repository/dict_rule_repository.dart';

AppDatabase createTestDb() => AppDatabase(NativeDatabase.memory());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late DictRuleRepository repo;

  setUp(() {
    db = createTestDb();
    repo = DictRuleRepository(dao: DictRuleDao(db));
  });

  tearDown(() async {
    await db.close();
  });

  DictRule r(String name, {bool enabled = true}) =>
      DictRule(name: name, enabled: enabled);

  group('查询', () {
    test('all / findByName', () async {
      await repo.insert(dictRule: r('a'));
      await repo.insert(dictRule: r('b'));

      expect(await repo.all(), hasLength(2));
      expect((await repo.findByName('a'))?.name, 'a');
      expect(await repo.findByName('missing'), isNull);
    });

    test('enabled 仅返回已启用规则', () async {
      await repo.insert(dictRuleList: [r('a', enabled: true), r('b', enabled: false)]);
      expect(await repo.enabled(), hasLength(1));
    });

    test('watchAll 在数据变更后推送新值', () async {
      final emitted = <int>[];
      final sub = repo.watchAll().listen((list) => emitted.add(list.length));

      await repo.insert(dictRule: r('a'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await sub.cancel();

      expect(emitted, contains(1));
    });
  });

  group('写入', () {
    test('insert 单条与批量', () async {
      await repo.insert(dictRule: r('a'));
      await repo.insert(dictRuleList: [r('b'), r('c')]);
      expect(await repo.all(), hasLength(3));
    });

    test('update 修改规则', () async {
      await repo.insert(dictRule: r('a'));
      await repo.update(dictRule: r('a').copyWith(urlRule: 'x'));
      expect((await repo.findByName('a'))?.urlRule, 'x');
    });

    test('remove 删除规则', () async {
      await repo.insert(dictRule: r('a'));
      await repo.remove(dictRule: r('a'));
      expect(await repo.all(), isEmpty);
    });
  });
}
