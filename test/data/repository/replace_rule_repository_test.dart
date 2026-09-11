import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/data/app_database_schema.dart' hide ReplaceRule;
import 'package:legava_flutter/data/dao/replace_rule_dao.dart';
import 'package:legava_flutter/data/entities/replace_rule.dart';
import 'package:legava_flutter/data/repository/replace_rule_repository.dart';

AppDatabase createTestDb() => AppDatabase(NativeDatabase.memory());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late ReplaceRuleRepository repo;

  setUp(() {
    db = createTestDb();
    repo = ReplaceRuleRepository(dao: ReplaceRuleDao(db));
  });

  tearDown(() async {
    await db.close();
  });

  ReplaceRule rule({
    required int id,
    String name = 'rule',
    String? group,
    int order = 0,
    bool enabled = true,
  }) =>
      ReplaceRule(
        id: id,
        name: '$name-$id',
        group: group,
        pattern: 'old',
        replacement: 'new',
        order: order,
        isEnabled: enabled,
      );

  /// 按 order 升序取回全部规则，便于断言排序结果
  Future<List<ReplaceRule>> sorted() async {
    final all = await repo.all();
    all.sort((a, b) => a.order.compareTo(b.order));
    return all;
  }

  Future<List<int>> sortedIds() async =>
      (await sorted()).map((r) => r.id).toList();

  group('置顶 / 置底', () {
    test('moveToTop 把规则置到最小 order 之前', () async {
      await repo.insertAll([
        rule(id: 1, order: 5),
        rule(id: 2, order: 10),
        rule(id: 3, order: 15),
      ]);

      final target = (await repo.all()).firstWhere((r) => r.id == 3);
      await repo.moveToTop(target);

      expect(await repo.minOrder, 4);
      expect((await sortedIds()).first, 3);
    });

    test('moveToBottom 把规则置到最大 order 之后', () async {
      await repo.insertAll([
        rule(id: 1, order: 5),
        rule(id: 2, order: 10),
      ]);

      final target = (await repo.all()).firstWhere((r) => r.id == 1);
      await repo.moveToBottom(target);

      expect(await repo.maxOrder, 11);
      expect((await sortedIds()).last, 1);
    });

    test('moveSelectionToTop 批量置顶并保持传入顺序', () async {
      await repo.insertAll([
        rule(id: 1, order: 10),
        rule(id: 2, order: 20),
        rule(id: 3, order: 30),
      ]);

      final all = await repo.all();
      final selected = [all.firstWhere((r) => r.id == 2), all.firstWhere((r) => r.id == 3)];
      await repo.moveSelectionToTop(selected);

      // 选中项置顶，且相对顺序不变：2 在 3 之前
      final ids = await sortedIds();
      expect(ids.take(2).toList(), [2, 3]);
      expect(ids.last, 1);
    });

    test('moveSelectionToBottom 批量置底并保持传入顺序', () async {
      await repo.insertAll([
        rule(id: 1, order: 10),
        rule(id: 2, order: 20),
        rule(id: 3, order: 30),
      ]);

      final all = await repo.all();
      final selected = [all.firstWhere((r) => r.id == 1), all.firstWhere((r) => r.id == 2)];
      await repo.moveSelectionToBottom(selected);

      final ids = await sortedIds();
      expect(ids.first, 3);
      expect(ids.skip(1).toList(), [1, 2]);
    });

    test('空列表的批量置顶/置底不报错', () async {
      await repo.insertAll([rule(id: 1, order: 5)]);
      await repo.moveSelectionToTop([]);
      await repo.moveSelectionToBottom([]);
      expect((await repo.all()).length, 1);
    });
  });

  group('排序维护', () {
    test('normalizeOrder 把 order 重排为 1..N', () async {
      await repo.insertAll([
        rule(id: 1, order: 100),
        rule(id: 2, order: 50),
        rule(id: 3, order: 7),
      ]);

      await repo.normalizeOrder();

      final sortedList = await sorted();
      expect(sortedList.map((r) => r.order).toList(), [1, 2, 3]);
    });

    test('reorder 移动元素并重排 order', () async {
      await repo.insertAll([
        rule(id: 1, order: 1),
        rule(id: 2, order: 2),
        rule(id: 3, order: 3),
      ]);

      // 把第 0 个（id=1）移到末尾（index 2）
      await repo.reorder(0, 2);

      expect(await sortedIds(), [2, 3, 1]);
    });

    test('reorder 遇到越界索引时安全返回', () async {
      await repo.insertAll([
        rule(id: 1, order: 1),
        rule(id: 2, order: 2),
      ]);

      await repo.reorder(0, 99);

      // 不应改动任何数据
      expect(await sortedIds(), [1, 2]);
    });
  });

  group('启用 / 禁用', () {
    test('setEnabled 批量启用与禁用', () async {
      await repo.insertAll([
        rule(id: 1, enabled: true),
        rule(id: 2, enabled: true),
      ]);

      await repo.setEnabled(await repo.all(), enabled: false);
      expect((await repo.all()).every((r) => !r.isEnabled), isTrue);

      await repo.setEnabled(await repo.all(), enabled: true);
      expect((await repo.all()).every((r) => r.isEnabled), isTrue);
    });

    test('setEnabled 传入空列表不报错', () async {
      await repo.setEnabled([], enabled: true);
      expect((await repo.all()).length, 0);
    });
  });

  group('分组维护', () {
    test('renameGroup 替换分组标签', () async {
      await repo.insertAll([
        rule(id: 1, group: 'A'),
        rule(id: 2, group: 'A,B'),
      ]);

      await repo.renameGroup('A', 'C');

      final all = await repo.all();
      final g1 = all.firstWhere((r) => r.id == 1).group;
      final g2 = all.firstWhere((r) => r.id == 2).group;
      expect(g1, 'C');
      expect(g2, 'B,C'); // A 被移除，C 被加入
    });

    test('removeGroup 摘掉该分组标签但保留规则', () async {
      await repo.insertAll([
        rule(id: 1, group: 'A'),
        rule(id: 2, group: 'A,B'),
      ]);

      await repo.removeGroup('A');

      final all = await repo.all();
      expect(all, hasLength(2)); // 规则本身保留
      expect(all.firstWhere((r) => r.id == 1).group, isEmpty);
      expect(all.firstWhere((r) => r.id == 2).group, 'B');
    });

    test('assignGroupToNoGroup 把未分组规则归入指定分组', () async {
      await repo.insertAll([
        rule(id: 1), // group = null
        rule(id: 2, group: 'X'),
      ]);

      await repo.assignGroupToNoGroup('New');

      final all = await repo.all();
      expect(all.firstWhere((r) => r.id == 1).group, 'New');
      expect(all.firstWhere((r) => r.id == 2).group, 'X'); // 已分组的不受影响
    });
  });
}
