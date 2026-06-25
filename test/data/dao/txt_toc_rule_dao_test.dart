import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_flutter/data/app_database_schema.dart' hide TxtTocRule;
import 'package:legado_flutter/data/dao/txt_toc_rule_dao.dart';
import 'package:legado_flutter/data/entities/txt_toc_rule.dart';

AppDatabase createTestDb() {
  return AppDatabase(NativeDatabase.memory());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late TxtTocRuleDao dao;

  setUp(() {
    db = createTestDb();
    dao = TxtTocRuleDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  // Helper to create a TxtTocRule with sensible defaults
  TxtTocRule createRule({
    int? id,
    String name = 'Test Rule',
    String rule = 'chapter\\s+\\d+',
    String? example,
    int serialNumber = 0,
    bool enable = true,
  }) {
    return TxtTocRule(
      id: id,
      name: name,
      rule: rule,
      example: example,
      serialNumber: serialNumber,
      enable: enable,
    );
  }

  group('TxtTocRuleDao - Insert and Get', () {
    test('insert single rule and get by id', () async {
      final rule = createRule(id: 1, name: 'Rule1');
      await dao.insertTxtTocRule(rule: rule);

      final found = await dao.get(1);
      expect(found, isNotNull);
      expect(found!.id, equals(1));
      expect(found.name, equals('Rule1'));
      expect(found.rule, equals('chapter\\s+\\d+'));
    });

    test('get returns null for non-existent id', () async {
      final found = await dao.get(999);
      expect(found, isNull);
    });

    test('insert multiple rules via list', () async {
      final List<TxtTocRule> rules = [
        createRule(id: 10, name: 'Rule10', serialNumber: 2),
        createRule(id: 20, name: 'Rule20', serialNumber: 1),
        createRule(id: 30, name: 'Rule30', serialNumber: 3),
      ];
      await dao.insertTxtTocRule(ruleList: rules);

      final all = await dao.all;
      expect(all.length, equals(3));
      // Ordered by serialNumber ASC
      expect(all[0].name, equals('Rule20'));
      expect(all[1].name, equals('Rule10'));
      expect(all[2].name, equals('Rule30'));
    });

    test('insert with both single and list inserts all', () async {
      final single = createRule(id: 1, name: 'Single');
      final List<TxtTocRule> list = [
        createRule(id: 2, name: 'List1'),
        createRule(id: 3, name: 'List2'),
      ];
      await dao.insertTxtTocRule(rule: single, ruleList: list);

      final all = await dao.all;
      expect(all.length, equals(3));
    });

    test('insert with replace on conflict', () async {
      final rule = createRule(id: 1, name: 'Original');
      await dao.insertTxtTocRule(rule: rule);

      final updated = createRule(id: 1, name: 'Replaced');
      await dao.insertTxtTocRule(rule: updated);

      final found = await dao.get(1);
      expect(found, isNotNull);
      expect(found!.name, equals('Replaced'));
    });
  });

  group('TxtTocRuleDao - Query Methods', () {
    test('all returns rules ordered by serialNumber', () async {
      await dao.insertTxtTocRule(
        ruleList: <TxtTocRule>[
          createRule(id: 1, name: 'R1', serialNumber: 10),
          createRule(id: 2, name: 'R2', serialNumber: 5),
          createRule(id: 3, name: 'R3', serialNumber: 15),
        ],
      );

      final all = await dao.all;
      expect(all.length, equals(3));
      expect(all[0].name, equals('R2'));
      expect(all[1].name, equals('R1'));
      expect(all[2].name, equals('R3'));
    });

    test('enabled returns only enabled rules', () async {
      await dao.insertTxtTocRule(
        ruleList: <TxtTocRule>[
          createRule(id: 1, name: 'Enabled1', enable: true),
          createRule(id: 2, name: 'Disabled1', enable: false),
          createRule(id: 3, name: 'Enabled2', enable: true),
        ],
      );

      final enabled = await dao.enabled;
      expect(enabled.length, equals(2));
      expect(enabled.every((r) => r.enable), isTrue);
    });

    test('disabled returns only disabled rules', () async {
      await dao.insertTxtTocRule(
        ruleList: <TxtTocRule>[
          createRule(id: 1, name: 'Enabled1', enable: true),
          createRule(id: 2, name: 'Disabled1', enable: false),
          createRule(id: 3, name: 'Disabled2', enable: false),
        ],
      );

      final disabled = await dao.disabled;
      expect(disabled.length, equals(2));
      expect(disabled.every((r) => !r.enable), isTrue);
    });

    test('count returns total number of rules', () async {
      expect(await dao.count, equals(0));

      await dao.insertTxtTocRule(
        ruleList: <TxtTocRule>[
          createRule(id: 1),
          createRule(id: 2),
          createRule(id: 3),
        ],
      );

      expect(await dao.count, equals(3));
    });

    test('minOrder returns minimum serialNumber', () async {
      await dao.insertTxtTocRule(
        ruleList: <TxtTocRule>[
          createRule(id: 1, serialNumber: 5),
          createRule(id: 2, serialNumber: -3),
          createRule(id: 3, serialNumber: 10),
        ],
      );
      final min = await dao.minOrder;
      expect(min, equals(-3));
    });

    test('minOrder returns 0 when no rules exist', () async {
      final min = await dao.minOrder;
      expect(min, equals(0));
    });

    test('maxOrder returns maximum serialNumber', () async {
      await dao.insertTxtTocRule(
        ruleList: <TxtTocRule>[
          createRule(id: 1, serialNumber: 5),
          createRule(id: 2, serialNumber: -3),
          createRule(id: 3, serialNumber: 10),
        ],
      );
      final max = await dao.maxOrder;
      expect(max, equals(10));
    });

    test('maxOrder returns 0 when no rules exist', () async {
      final max = await dao.maxOrder;
      expect(max, equals(0));
    });
  });

  group('TxtTocRuleDao - Update', () {
    test('update single rule', () async {
      final rule = createRule(id: 1, name: 'Original');
      await dao.insertTxtTocRule(rule: rule);

      final updated = rule.copyWith(name: 'Updated');
      await dao.updateTxtTocRule(rule: updated);

      final found = await dao.get(1);
      expect(found, isNotNull);
      expect(found!.name, equals('Updated'));
    });

    test('update multiple rules via list', () async {
      final List<TxtTocRule> rules = [
        createRule(id: 1, name: 'R1'),
        createRule(id: 2, name: 'R2'),
      ];
      await dao.insertTxtTocRule(ruleList: rules);

      final List<TxtTocRule> updatedRules = [
        rules[0].copyWith(name: 'U1'),
        rules[1].copyWith(name: 'U2'),
      ];
      await dao.updateTxtTocRule(ruleList: updatedRules);

      final found1 = await dao.get(1);
      final found2 = await dao.get(2);
      expect(found1!.name, equals('U1'));
      expect(found2!.name, equals('U2'));
    });

    test('update with both single and list updates all', () async {
      await dao.insertTxtTocRule(
        ruleList: <TxtTocRule>[
          createRule(id: 1, name: 'R1'),
          createRule(id: 2, name: 'R2'),
          createRule(id: 3, name: 'R3'),
        ],
      );

      await dao.updateTxtTocRule(
        rule: createRule(id: 1, name: 'U1'),
        ruleList: <TxtTocRule>[createRule(id: 2, name: 'U2')],
      );

      final found1 = await dao.get(1);
      final found2 = await dao.get(2);
      final found3 = await dao.get(3);
      expect(found1!.name, equals('U1'));
      expect(found2!.name, equals('U2'));
      expect(found3!.name, equals('R3'));
    });
  });

  group('TxtTocRuleDao - Delete', () {
    test('delete single rule', () async {
      final rule = createRule(id: 1);
      await dao.insertTxtTocRule(rule: rule);
      await dao.deleteTxtTocRule(rule: rule);

      final found = await dao.get(1);
      expect(found, isNull);
    });

    test('delete multiple rules via list', () async {
      await dao.insertTxtTocRule(
        ruleList: <TxtTocRule>[
          createRule(id: 1),
          createRule(id: 2),
          createRule(id: 3),
        ],
      );
      await dao.deleteTxtTocRule(
        ruleList: <TxtTocRule>[createRule(id: 1), createRule(id: 3)],
      );

      final all = await dao.all;
      expect(all.length, equals(1));
      expect(all.first.id, equals(2));
    });

    test('delete with both single and list deletes all specified', () async {
      await dao.insertTxtTocRule(
        ruleList: <TxtTocRule>[
          createRule(id: 1),
          createRule(id: 2),
          createRule(id: 3),
        ],
      );
      await dao.deleteTxtTocRule(
        rule: createRule(id: 1),
        ruleList: <TxtTocRule>[createRule(id: 2)],
      );

      final all = await dao.all;
      expect(all.length, equals(1));
      expect(all.first.id, equals(3));
    });

    test('deleteDefault removes rules with id < 0', () async {
      await dao.insertTxtTocRule(
        ruleList: <TxtTocRule>[
          createRule(id: -1, name: 'Default1'),
          createRule(id: -2, name: 'Default2'),
          createRule(id: 1, name: 'Custom1'),
        ],
      );
      await dao.deleteDefault();

      final all = await dao.all;
      expect(all.length, equals(1));
      expect(all.first.id, equals(1));
      expect(all.first.name, equals('Custom1'));
    });

    test('deleteDefault does nothing when no default rules exist', () async {
      await dao.insertTxtTocRule(
        ruleList: <TxtTocRule>[
          createRule(id: 1, name: 'Rule1'),
          createRule(id: 2, name: 'Rule2'),
        ],
      );
      await dao.deleteDefault();

      final all = await dao.all;
      expect(all.length, equals(2));
    });
  });

  group('TxtTocRuleDao - observeAll Stream', () {
    test('observeAll emits rules ordered by serialNumber', () async {
      final stream = dao.observeAll();

      await dao.insertTxtTocRule(
        ruleList: <TxtTocRule>[
          createRule(id: 1, name: 'R1', serialNumber: 2),
          createRule(id: 2, name: 'R2', serialNumber: 1),
        ],
      );

      final emitted = await stream.first;
      expect(emitted.length, equals(2));
      expect(emitted[0].name, equals('R2'));
      expect(emitted[1].name, equals('R1'));
    });

    test('observeAll emits empty list when no rules exist', () async {
      final stream = dao.observeAll();
      final emitted = await stream.first;
      expect(emitted, isEmpty);
    });
  });
}
