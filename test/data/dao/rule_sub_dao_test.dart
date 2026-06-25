import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_flutter/data/app_database_schema.dart';
import 'package:legado_flutter/data/dao/rule_sub_dao.dart';
import 'package:legado_flutter/data/entities/rule_sub.dart' as rs;

AppDatabase createTestDb() {
  return AppDatabase(NativeDatabase.memory());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late RuleSubDao ruleSubDao;

  setUp(() {
    db = createTestDb();
    ruleSubDao = RuleSubDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  // ==========================================================================
  // Helper: create a RuleSub with deterministic values
  // ==========================================================================

  rs.RuleSub makeRuleSub({
    int? id,
    String name = 'test',
    String url = 'http://example.com',
    int type = 0,
    int customOrder = 0,
    bool autoUpdate = false,
    int? update,
  }) {
    return rs.RuleSub(
      id: id ?? DateTime.now().millisecondsSinceEpoch,
      name: name,
      url: url,
      type: type,
      customOrder: customOrder,
      autoUpdate: autoUpdate,
      update: update ?? 1000,
    );
  }

  // ==========================================================================
  // all
  // ==========================================================================

  group('all', () {
    test('returns empty list when no entries exist', () async {
      final result = await ruleSubDao.all;
      expect(result, isEmpty);
    });

    test('returns all inserted entries', () async {
      final rs1 = makeRuleSub(id: 1, name: 'sub1', url: 'http://a.com');
      final rs2 = makeRuleSub(id: 2, name: 'sub2', url: 'http://b.com');
      await ruleSubDao.insertRuleSub(ruleSubList: [rs1, rs2]);

      final result = await ruleSubDao.all;
      expect(result.length, 2);
    });

    test('returns entries ordered by customOrder ascending', () async {
      final rs1 = makeRuleSub(id: 1, name: 'first', customOrder: 10);
      final rs2 = makeRuleSub(id: 2, name: 'second', customOrder: 5);
      final rs3 = makeRuleSub(id: 3, name: 'third', customOrder: 20);
      await ruleSubDao.insertRuleSub(ruleSubList: [rs1, rs2, rs3]);

      final result = await ruleSubDao.all;
      expect(result[0].name, 'second');
      expect(result[1].name, 'first');
      expect(result[2].name, 'third');
    });
  });

  // ==========================================================================
  // flowAll
  // ==========================================================================

  group('flowAll', () {
    test('emits empty list initially', () async {
      final stream = ruleSubDao.flowAll();
      final emitted = await stream.first;
      expect(emitted, isEmpty);
    });

    test('emits updated list after insert', () async {
      final rs1 = makeRuleSub(id: 100, name: 'stream_sub');
      await ruleSubDao.insertRuleSub(ruleSub: rs1);

      final emitted = await ruleSubDao.flowAll().first;
      expect(emitted.length, 1);
      expect(emitted[0].name, 'stream_sub');
    });
  });

  // ==========================================================================
  // maxOrder
  // ==========================================================================

  group('maxOrder', () {
    test('returns 0 when no entries exist', () async {
      final result = await ruleSubDao.maxOrder;
      expect(result, 0);
    });

    test(
      'returns the first customOrder value (ORDER BY custom_order ASC LIMIT 1)',
      () async {
        await ruleSubDao.insertRuleSub(
          ruleSubList: [
            makeRuleSub(id: 1, customOrder: 3),
            makeRuleSub(id: 2, customOrder: 7),
            makeRuleSub(id: 3, customOrder: 5),
          ],
        );

        // The SQL is: SELECT custom_order FROM rule_subs ORDER BY custom_order LIMIT 1
        // This returns the smallest customOrder (ASC order, first row)
        final result = await ruleSubDao.maxOrder;
        expect(result, 3);
      },
    );

    test('returns single entry customOrder', () async {
      await ruleSubDao.insertRuleSub(
        ruleSub: makeRuleSub(id: 1, customOrder: 42),
      );

      final result = await ruleSubDao.maxOrder;
      expect(result, 42);
    });
  });

  // ==========================================================================
  // findByUrl
  // ==========================================================================

  group('findByUrl', () {
    test('returns null for non-existent URL', () async {
      final result = await ruleSubDao.findByUrl('http://nonexistent.com');
      expect(result, isNull);
    });

    test('returns RuleSub matching the URL', () async {
      final rs1 = makeRuleSub(id: 1, name: 'found', url: 'http://findme.com');
      await ruleSubDao.insertRuleSub(ruleSub: rs1);

      final result = await ruleSubDao.findByUrl('http://findme.com');
      expect(result, isNotNull);
      expect(result!.name, 'found');
      expect(result.url, 'http://findme.com');
    });

    test('returns null after entry is deleted', () async {
      final rs1 = makeRuleSub(id: 1, url: 'http://todelete.com');
      await ruleSubDao.insertRuleSub(ruleSub: rs1);
      await ruleSubDao.deleteRuleSub(ruleSub: rs1);

      final result = await ruleSubDao.findByUrl('http://todelete.com');
      expect(result, isNull);
    });
  });

  // ==========================================================================
  // insertRuleSub
  // ==========================================================================

  group('insertRuleSub', () {
    test('inserts a single RuleSub', () async {
      final rs1 = makeRuleSub(id: 1, name: 'single');
      await ruleSubDao.insertRuleSub(ruleSub: rs1);

      final all = await ruleSubDao.all;
      expect(all.length, 1);
      expect(all[0].name, 'single');
    });

    test('inserts a list of RuleSubs', () async {
      final List<rs.RuleSub> list = [
        makeRuleSub(id: 1, name: 'a'),
        makeRuleSub(id: 2, name: 'b'),
        makeRuleSub(id: 3, name: 'c'),
      ];
      await ruleSubDao.insertRuleSub(ruleSubList: list);

      final all = await ruleSubDao.all;
      expect(all.length, 3);
    });

    test('inserts both single and list when both provided', () async {
      await ruleSubDao.insertRuleSub(
        ruleSub: makeRuleSub(id: 1, name: 'single'),
        ruleSubList: [
          makeRuleSub(id: 2, name: 'batch1'),
          makeRuleSub(id: 3, name: 'batch2'),
        ],
      );

      final all = await ruleSubDao.all;
      expect(all.length, 3);
    });

    test('replaces on conflict (same id)', () async {
      final rs1 = makeRuleSub(id: 1, name: 'original', url: 'http://a.com');
      await ruleSubDao.insertRuleSub(ruleSub: rs1);

      final rs1Updated = makeRuleSub(
        id: 1,
        name: 'updated',
        url: 'http://a.com',
      );
      await ruleSubDao.insertRuleSub(ruleSub: rs1Updated);

      final all = await ruleSubDao.all;
      expect(all.length, 1);
      expect(all[0].name, 'updated');
    });

    test('does nothing when both parameters are null', () async {
      await ruleSubDao.insertRuleSub();
      final all = await ruleSubDao.all;
      expect(all, isEmpty);
    });

    test('does nothing when ruleSubList is empty', () async {
      await ruleSubDao.insertRuleSub(ruleSubList: []);
      final all = await ruleSubDao.all;
      expect(all, isEmpty);
    });
  });

  // ==========================================================================
  // deleteRuleSub
  // ==========================================================================

  group('deleteRuleSub', () {
    test('deletes a single RuleSub', () async {
      final rs1 = makeRuleSub(id: 1, name: 'to_delete');
      await ruleSubDao.insertRuleSub(ruleSub: rs1);

      await ruleSubDao.deleteRuleSub(ruleSub: rs1);
      final all = await ruleSubDao.all;
      expect(all, isEmpty);
    });

    test('deletes a list of RuleSubs', () async {
      final List<rs.RuleSub> list = [
        makeRuleSub(id: 1, name: 'a'),
        makeRuleSub(id: 2, name: 'b'),
      ];
      await ruleSubDao.insertRuleSub(ruleSubList: list);

      await ruleSubDao.deleteRuleSub(ruleSubList: list);
      final all = await ruleSubDao.all;
      expect(all, isEmpty);
    });

    test('deletes both single and list when both provided', () async {
      final rs1 = makeRuleSub(id: 1, name: 'single');
      final rs2 = makeRuleSub(id: 2, name: 'batch1');
      final rs3 = makeRuleSub(id: 3, name: 'batch2');
      await ruleSubDao.insertRuleSub(ruleSubList: [rs1, rs2, rs3]);

      await ruleSubDao.deleteRuleSub(ruleSub: rs1, ruleSubList: [rs2, rs3]);
      final all = await ruleSubDao.all;
      expect(all, isEmpty);
    });

    test('only deletes specified entries, keeps others', () async {
      final rs1 = makeRuleSub(id: 1, name: 'keep');
      final rs2 = makeRuleSub(id: 2, name: 'remove');
      await ruleSubDao.insertRuleSub(ruleSubList: [rs1, rs2]);

      await ruleSubDao.deleteRuleSub(ruleSub: rs2);
      final all = await ruleSubDao.all;
      expect(all.length, 1);
      expect(all[0].name, 'keep');
    });
  });

  // ==========================================================================
  // updateRuleSub
  // ==========================================================================

  group('updateRuleSub', () {
    test('updates a single RuleSub', () async {
      final rs1 = makeRuleSub(id: 1, name: 'original', url: 'http://a.com');
      await ruleSubDao.insertRuleSub(ruleSub: rs1);

      final updated = rs1.copyWith(name: 'updated_name');
      await ruleSubDao.updateRuleSub(ruleSub: updated);

      final all = await ruleSubDao.all;
      expect(all.length, 1);
      expect(all[0].name, 'updated_name');
    });

    test('updates a list of RuleSubs', () async {
      final rs1 = makeRuleSub(id: 1, name: 'a', url: 'http://a.com');
      final rs2 = makeRuleSub(id: 2, name: 'b', url: 'http://b.com');
      await ruleSubDao.insertRuleSub(ruleSubList: [rs1, rs2]);

      await ruleSubDao.updateRuleSub(
        ruleSubList: [
          rs1.copyWith(name: 'a_updated'),
          rs2.copyWith(name: 'b_updated'),
        ],
      );

      final all = await ruleSubDao.all;
      expect(all.length, 2);
      final names = all.map((e) => e.name).toSet();
      expect(names, containsAll(['a_updated', 'b_updated']));
    });

    test('updates both single and list when both provided', () async {
      final rs1 = makeRuleSub(id: 1, name: 'single', url: 'http://s.com');
      final rs2 = makeRuleSub(id: 2, name: 'batch', url: 'http://b.com');
      await ruleSubDao.insertRuleSub(ruleSubList: [rs1, rs2]);

      await ruleSubDao.updateRuleSub(
        ruleSub: rs1.copyWith(name: 'single_updated'),
        ruleSubList: [rs2.copyWith(name: 'batch_updated')],
      );

      final all = await ruleSubDao.all;
      final names = all.map((e) => e.name).toSet();
      expect(names, containsAll(['single_updated', 'batch_updated']));
    });

    test('preserves autoUpdate field after update', () async {
      final rs1 = makeRuleSub(
        id: 1,
        name: 'auto',
        url: 'http://auto.com',
        autoUpdate: true,
      );
      await ruleSubDao.insertRuleSub(ruleSub: rs1);

      final updated = rs1.copyWith(name: 'auto_updated');
      await ruleSubDao.updateRuleSub(ruleSub: updated);

      final result = await ruleSubDao.findByUrl('http://auto.com');
      expect(result, isNotNull);
      expect(result!.autoUpdate, isTrue);
    });
  });
}
