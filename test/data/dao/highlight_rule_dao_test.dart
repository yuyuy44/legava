import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/app_database_schema.dart';
import 'package:legava/data/database_migrations.dart';
import 'package:legava/data/dao/highlight_rule_dao.dart';
import 'package:legava/data/entities/highlight_rule.dart' as hr;

AppDatabase createTestDb() => AppDatabase(NativeDatabase.memory());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late HighlightRuleDao dao;

  setUp(() {
    db = createTestDb();
    dao = HighlightRuleDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  /// 造一条规则；uuid 必须合法，否则导入合并会拒绝
  hr.HighlightRule rule({
    int id = 0,
    String uuid = '00000000-0000-4000-8000-000000000001',
    String name = 'n',
    String pattern = 'p',
    int order = 0,
    bool enabled = true,
    String? group,
    String? scope,
  }) =>
      hr.HighlightRule(
        id: id,
        uuid: uuid,
        name: name,
        pattern: pattern,
        order: order,
        isEnabled: enabled,
        group: group,
        scope: scope,
      );

  group('批量插入（恢复备份用）', () {
    test('空列表不报错', () async {
      await dao.insertRules(const []);
      expect(await dao.all, isEmpty);
    });

    test('同 uuid 重复恢复按 uuid 覆盖，不产生重复项', () async {
      const uuid = '00000000-0000-4000-8000-000000000002';
      await dao.insertRules([rule(uuid: uuid, name: '旧', pattern: '旧')]);
      await dao.insertRules([rule(uuid: uuid, name: '新', pattern: '新')]);

      final all = await dao.all;
      expect(all.length, 1, reason: 'uuid 唯一，重复恢复必须覆盖而不是累积');
      expect(all.single.name, '新');
      expect(all.single.pattern, '新');
    });

    test('不同 uuid 正常共存', () async {
      await dao.insertRules([
        rule(uuid: '00000000-0000-4000-8000-00000000000a', name: 'a'),
        rule(uuid: '00000000-0000-4000-8000-00000000000b', name: 'b'),
      ]);
      final all = await dao.all;
      expect(all.length, 2);
      expect(all.map((e) => e.name).toSet(), {'a', 'b'});
    });
  });

  group('分组管理', () {
    /// 建三条规则：a 组两条、b 组一条、一条无分组
    Future<void> seed() => dao.insertRules([
          rule(
            uuid: '00000000-0000-4000-8000-000000000101',
            name: 'a1',
            group: 'a',
          ),
          rule(
            uuid: '00000000-0000-4000-8000-000000000102',
            name: 'a2',
            group: 'a',
          ),
          rule(
            uuid: '00000000-0000-4000-8000-000000000103',
            name: 'b1',
            group: 'b',
          ),
          rule(
            uuid: '00000000-0000-4000-8000-000000000104',
            name: 'none',
          ),
        ]);

    test('groups 去重且不含空分组', () async {
      await seed();
      final groups = await dao.groups();
      expect(groups..sort(), ['a', 'b']);
    });

    test('moveGroup 改名只影响该分组', () async {
      await seed();
      await dao.moveGroup('a', 'c');
      final names = {
        for (final r in await dao.all) '${r.name}:${r.group}',
      };
      expect(names, {'a1:c', 'a2:c', 'b1:b', 'none:null'});
    });

    test('moveGroup 到 null 表示移入「未分组」', () async {
      await seed();
      await dao.moveGroup('a', null);
      expect((await dao.groups())..sort(), ['b']);
      final a1 = (await dao.all).firstWhere((e) => e.name == 'a1');
      expect(a1.group, isNull);
    });

    test('deleteGroup 删掉该分组下的规则，其余保留', () async {
      await seed();
      await dao.deleteGroup('a');
      final names = [for (final r in await dao.all) r.name]..sort();
      expect(names, ['b1', 'none']);
    });
  });

  group('迁移 78→79', () {
    test('在空表上跑迁移后 DAO 可正常读写', () async {
      // 先删掉 drift 按当前版本建好的表，强制走手写 SQL 的建表路径。
      // 这一步能抓出「迁移 SQL 的列名与 drift 推导的列名不一致」这类问题
      // （例如 sort_order 写成 sortOrder），否则测试永远不会发现。
      await db.customStatement('DROP TABLE IF EXISTS highlightRules');
      await db.customStatement('DROP TABLE IF EXISTS highlights');
      await DatabaseMigrations.migrate(db, 78, 79);

      final id = await dao.insertRule(rule(pattern: '迁移验证'));
      expect(id, greaterThan(0));

      final read = await dao.all;
      expect(read.single.pattern, '迁移验证');
      expect(read.single.applyToBody, isTrue);
      expect(read.single.applyToTitle, isFalse);
      expect(read.single.timeoutMillisecond, 3000);

      // 建表语句里的 DEFAULT 只能绕过 DAO 才验得到：DAO 的 Companion.insert
      // 总是显式带上每个字段，默认值没有生效的机会。
      await db.customStatement(
        "INSERT INTO highlightRules (uuid, name, pattern) "
        "VALUES ('00000000-0000-4000-8000-0000000000ff', 'd', 'd')",
      );
      final defaults =
          (await dao.all).firstWhere((e) => e.uuid.endsWith('ff'));
      expect(defaults.order, -2147483648);
      expect(defaults.isEnabled, isTrue);
      expect(defaults.applyToBody, isTrue);
      expect(defaults.applyToTitle, isFalse);
      expect(defaults.timeoutMillisecond, 3000);
    });

    test('迁移可重复执行（IF NOT EXISTS）', () async {
      await db.customStatement('DROP TABLE IF EXISTS highlightRules');
      await DatabaseMigrations.migrate(db, 78, 79);
      await DatabaseMigrations.migrate(db, 78, 79);
      await dao.insertRule(rule());
      expect((await dao.all).length, 1);
    });
  });

  group('增删改查', () {
    test('按 sortOrder 再按 id 升序', () async {
      await dao.insertRule(rule(id: 0, uuid: _uuid(1), order: 5));
      await dao.insertRule(rule(id: 0, uuid: _uuid(2), order: 1));
      await dao.insertRule(rule(id: 0, uuid: _uuid(3), order: 5));
      final list = await dao.all;
      // order=1 的在前；同为 5 的两条按 id 升序
      expect(list.first.order, 1);
      expect(list[1].id, lessThan(list[2].id));
    });

    test('findById 命中与未命中', () async {
      final id = await dao.insertRule(rule(uuid: _uuid(9)));
      expect(await dao.findById(id), isNotNull);
      expect(await dao.findById(999999), isNull);
    });

    test('更新与删除', () async {
      final id = await dao.insertRule(rule(uuid: _uuid(4), pattern: '旧'));
      final inserted = (await dao.findById(id))!;
      await dao.updateRule(inserted.copyWith(pattern: '新'));
      expect((await dao.findById(id))!.pattern, '新');

      await dao.deleteRule(inserted);
      expect(await dao.findById(id), isNull);
    });

    test('清空', () async {
      await dao.insertRule(rule(uuid: _uuid(5)));
      await dao.insertRule(rule(uuid: _uuid(6)));
      await dao.deleteAll();
      expect(await dao.all, isEmpty);
    });
  });

  group('findEnabledByBook', () {
    test('scope 为空的规则对任何书生效', () async {
      await dao.insertRule(rule(uuid: _uuid(1)));
      expect((await dao.findEnabledByBook('某书', '某源')).length, 1);
    });

    test('scope 命中书名或书源才生效', () async {
      await dao.insertRule(rule(uuid: _uuid(1), scope: '某书'));
      await dao.insertRule(rule(uuid: _uuid(2), scope: '别的'));
      final matched = await dao.findEnabledByBook('某书', '某源');
      expect(matched.length, 1);
      expect(matched.single.scope, '某书');
    });

    test('停用规则被排除', () async {
      await dao.insertRule(rule(uuid: _uuid(1), enabled: false));
      expect(await dao.findEnabledByBook('某书', '某源'), isEmpty);
    });
  });

  group('分组', () {
    test('列出非空分组并排序', () async {
      await dao.insertRule(rule(uuid: _uuid(1), group: 'b组'));
      await dao.insertRule(rule(uuid: _uuid(2), group: 'a组'));
      await dao.insertRule(rule(uuid: _uuid(3), group: '  ')); // 空白视为空
      expect(await dao.groups(), ['a组', 'b组']);
    });

    test('重命名分组', () async {
      await dao.insertRule(rule(uuid: _uuid(1), group: '旧组'));
      await dao.moveGroup('旧组', '新组');
      expect((await dao.all).single.group, '新组');
    });

    test('删除分组', () async {
      await dao.insertRule(rule(uuid: _uuid(1), group: '待删'));
      await dao.insertRule(rule(uuid: _uuid(2), group: '保留'));
      await dao.deleteGroup('待删');
      final left = await dao.all;
      expect(left.length, 1);
      expect(left.single.group, '保留');
    });
  });

  group('导入与排序', () {
    test('uuid 相同的覆盖并保留本地 id', () async {
      final localId = await dao.insertRule(
        rule(id: 0, uuid: _uuid(1), pattern: '本地', order: 0),
      );
      await dao.importRules([
        rule(id: 0, uuid: _uuid(1), pattern: '导入'),
      ]);
      final list = await dao.all;
      expect(list.length, 1);
      expect(list.single.pattern, '导入');
      expect(list.single.id, localId, reason: '必须复用本地 id，否则会插入重复行');
    });

    test('新 uuid 被插入', () async {
      await dao.insertRule(rule(id: 0, uuid: _uuid(1), order: 0));
      await dao.importRules([rule(id: 0, uuid: _uuid(2), pattern: '新')]);
      expect((await dao.all).length, 2);
    });

    test('导入后 order 重新连续编号', () async {
      await dao.importRules([
        rule(id: 0, uuid: _uuid(1)),
        rule(id: 0, uuid: _uuid(2)),
        rule(id: 0, uuid: _uuid(3)),
      ]);
      final list = await dao.all;
      expect(list.map((e) => e.order).toList(), [0, 1, 2]);
    });

    test('移到最前 / 最后', () async {
      await dao.insertRule(rule(id: 0, uuid: _uuid(1), order: 0));
      await dao.insertRule(rule(id: 0, uuid: _uuid(2), order: 1));
      await dao.move({_uuid(2)}, true);
      expect((await dao.all).first.uuid, _uuid(2));
      await dao.move({_uuid(2)}, false);
      expect((await dao.all).last.uuid, _uuid(2));
    });

    test('全量替换', () async {
      await dao.insertRule(rule(id: 0, uuid: _uuid(1), order: 0));
      await dao.replaceAll([
        rule(id: 0, uuid: _uuid(8)),
        rule(id: 0, uuid: _uuid(9)),
      ]);
      final list = await dao.all;
      expect(list.map((e) => e.uuid).toSet(), {_uuid(8), _uuid(9)});
    });

    test('uuid 重复会抛错', () async {
      expect(
        () => dao.importRules([
          rule(id: 0, uuid: _uuid(1)),
          rule(id: 0, uuid: _uuid(1)),
        ]),
        throwsA(isA<ArgumentError>()),
      );
    });
  });
}

/// 生成稳定的 uuid，便于断言
String _uuid(int n) =>
    '00000000-0000-4000-8000-${n.toString().padLeft(12, '0')}';
