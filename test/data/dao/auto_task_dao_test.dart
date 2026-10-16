import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/app_database_schema.dart';
import 'package:legava/data/dao/auto_task_dao.dart';
import 'package:legava/data/entities/auto_task_rule.dart';

/// AutoTaskDao 测试（对应上游 AutoTaskDao 行为）
void main() {
  // beforeOpen 迁移会读默认数据 asset，需先初始化 Flutter binding
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late AutoTaskDao dao;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    dao = AutoTaskDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  AutoTaskRule buildRule({
    String? id,
    String name = '任务',
    bool enable = true,
    String cron = '*/30 * * * *',
    String script = '({"type":"cacheBook","bookUrl":"https://a.com/1"})',
    int customOrder = 0,
    int lastRunAt = 0,
    String? comment,
  }) {
    return AutoTaskRule(
      id: id,
      name: name,
      enable: enable,
      cron: cron,
      script: script,
      customOrder: customOrder,
      lastRunAt: lastRunAt,
      comment: comment,
    );
  }

  group('AutoTaskDao 基本读写', () {
    test('save 后可按 ID 读回，字段一致', () async {
      final rule = buildRule(name: '更新任务', comment: '备注');
      await dao.save(rule);

      final loaded = await dao.getById(rule.id);
      expect(loaded, isNotNull);
      expect(loaded!.id, rule.id);
      expect(loaded.name, '更新任务');
      expect(loaded.enable, true);
      expect(loaded.cron, '*/30 * * * *');
      expect(loaded.script, rule.script);
      expect(loaded.comment, '备注');
      expect(loaded.enabledCookieJar, true);
      expect(loaded.customOrder, 0);
    });

    test('save 同 ID 为 upsert', () async {
      final rule = buildRule(name: '原名');
      await dao.save(rule);
      await dao.save(rule.copyWith(name: '新名'));
      expect(await dao.count(), 1);
      expect((await dao.getById(rule.id))!.name, '新名');
    });

    test('deleteById 删除后读不到', () async {
      final rule = buildRule();
      await dao.save(rule);
      await dao.deleteById(rule.id);
      expect(await dao.getById(rule.id), isNull);
      expect(await dao.count(), 0);
    });

    test('deleteRule 与 deleteAll', () async {
      final a = buildRule(name: 'A');
      final b = buildRule(name: 'B');
      await dao.insertAll([a, b]);
      await dao.deleteRule(a);
      expect(await dao.count(), 1);
      await dao.deleteAll([b]);
      expect(await dao.count(), 0);
    });

    test('all 按 customOrder 升序', () async {
      await dao.save(buildRule(name: 'C', customOrder: 2));
      await dao.save(buildRule(name: 'A', customOrder: 0));
      await dao.save(buildRule(name: 'B', customOrder: 1));
      final all = await dao.all;
      expect(all.map((r) => r.name).toList(), ['A', 'B', 'C']);
    });

    test('getEnabled 只返回启用任务', () async {
      await dao.save(buildRule(name: '启用'));
      await dao.save(buildRule(name: '禁用', enable: false));
      final enabled = await dao.getEnabled();
      expect(enabled.length, 1);
      expect(enabled.first.name, '启用');
    });

    test('search 匹配名称/注释/脚本', () async {
      await dao.save(buildRule(name: 'Alpha任务', comment: '评论甲'));
      await dao.save(buildRule(name: 'Beta'));
      await dao.save(
        buildRule(name: 'Gamma', script: '({"type":"refreshToc"}))'),
      );
      expect((await dao.search('Alpha')).length, 1);
      expect((await dao.search('评论甲')).length, 1);
      expect((await dao.search('refreshToc')).length, 1);
      expect((await dao.search('不存在的关键字')).length, 0);
      expect((await dao.search('')).length, 3);
    });

    test('updateOrders 更新排序', () async {
      final a = buildRule(name: 'A', customOrder: 0);
      final b = buildRule(name: 'B', customOrder: 1);
      await dao.insertAll([a, b]);
      await dao.updateOrders([b.copyWith(customOrder: 0), a.copyWith(customOrder: 1)]);
      final all = await dao.all;
      expect(all.map((r) => r.name).toList(), ['B', 'A']);
    });

    test('minOrder 返回最小值', () async {
      await dao.save(buildRule(customOrder: 5));
      await dao.save(buildRule(customOrder: -3));
      expect(await dao.minOrder(), -3);
    });

    test('flowAll 推送更新', () async {
      final stream = dao.flowAll();
      final future = expectLater(
        stream,
        emitsThrough(
          isA<List<AutoTaskRule>>()
              .having((l) => l.length, 'length', 1)
              .having((l) => l.first.name, 'name', '流式任务'),
        ),
      );
      await dao.save(buildRule(name: '流式任务'));
      await future;
    });
  });

  group('AutoTaskRule 实体', () {
    test('ID 自动生成且唯一', () {
      final a = AutoTaskRule();
      final b = AutoTaskRule();
      expect(a.id, isNotEmpty);
      expect(b.id, isNotEmpty);
      expect(a.id, isNot(b.id));
    });

    test('默认值：启用、默认 Cron、空脚本', () {
      final rule = AutoTaskRule();
      expect(rule.enable, true);
      expect(rule.cron, '*/30 * * * *');
      expect(rule.script, '');
      expect(rule.lastRunAt, 0);
      expect(rule.enabledCookieJar, true);
    });

    test('fromJson/toJson 往返（camelCase 与 snake_case 均可）', () {
      final rule = buildRule(name: '序列化', comment: '备注');
      final json = rule.toJson();
      final fromCamel = AutoTaskRule.fromJson({
        'id': rule.id,
        'name': '序列化',
        'enable': true,
        'cron': '*/30 * * * *',
        'script': rule.script,
        'comment': '备注',
      });
      expect(fromCamel.name, '序列化');
      expect(fromCamel.comment, '备注');
      final fromSnake = AutoTaskRule.fromJson({
        'id': rule.id,
        'name': '序列化',
        'enable': true,
        'cron': '*/30 * * * *',
        'script': rule.script,
        'custom_order': 7,
      });
      expect(fromSnake.customOrder, 7);
      // toJson 输出 snake_case 键（对齐数据库）
      expect(json.containsKey('custom_order'), true);
      expect(json.containsKey('cron'), true);
    });

    test('equal 深比较', () {
      final a = buildRule(name: 'X', comment: 'C');
      final b = buildRule(id: a.id, name: 'X', comment: 'C');
      expect(a.equal(b), true);
      expect(a.equal(b.copyWith(name: 'Y')), false);
      expect(a.equal(b.copyWith(comment: 'D')), false);
    });

    test('copyWith 保留未传字段', () {
      final a = buildRule(name: '原名', customOrder: 3);
      final b = a.copyWith(name: '新名');
      expect(b.name, '新名');
      expect(b.customOrder, 3);
      expect(b.id, a.id);
    });
  });
}
