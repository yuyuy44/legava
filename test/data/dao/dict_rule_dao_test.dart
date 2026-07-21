import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/data/app_database_schema.dart' hide DictRule;
import 'package:legava_flutter/data/dao/dict_rule_dao.dart';
import 'package:legava_flutter/data/entities/dict_rule.dart';

AppDatabase createTestDb() {
  return AppDatabase(NativeDatabase.memory());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late DictRuleDao dao;

  setUp(() {
    db = createTestDb();
    dao = DictRuleDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  // Helper to create a DictRule with sensible defaults
  DictRule createRule({
    String name = 'TestRule',
    String urlRule = 'https://example.com/dict?q=',
    String showRule = '@css:.result',
    bool enabled = true,
    int sortNumber = 0,
  }) {
    return DictRule(
      name: name,
      urlRule: urlRule,
      showRule: showRule,
      enabled: enabled,
      sortNumber: sortNumber,
    );
  }

  group('DictRuleDao - Insert and Get', () {
    test('insert single rule and retrieve via all', () async {
      final rule = createRule(name: 'Dict1');
      await dao.insertDictRule(dictRule: rule);

      final all = await dao.all;
      expect(all.length, equals(1));
      expect(all.first.name, equals('Dict1'));
      expect(all.first.urlRule, equals('https://example.com/dict?q='));
      expect(all.first.showRule, equals('@css:.result'));
      expect(all.first.enabled, isTrue);
      expect(all.first.sortNumber, equals(0));
    });

    test('insert multiple rules via list', () async {
      final rules = <DictRule>[
        createRule(name: 'Dict1', sortNumber: 2),
        createRule(name: 'Dict2', sortNumber: 1),
        createRule(name: 'Dict3', sortNumber: 3),
      ];
      await dao.insertDictRule(dictRuleList: rules);

      final all = await dao.all;
      expect(all.length, equals(3));
      // Ordered by sortNumber ASC
      expect(all[0].name, equals('Dict2'));
      expect(all[1].name, equals('Dict1'));
      expect(all[2].name, equals('Dict3'));
    });

    test('insert with both single and list inserts all', () async {
      final single = createRule(name: 'Single');
      final list = <DictRule>[
        createRule(name: 'List1'),
        createRule(name: 'List2'),
      ];
      await dao.insertDictRule(dictRule: single, dictRuleList: list);

      final all = await dao.all;
      expect(all.length, equals(3));
    });

    test('insert with null arguments does nothing', () async {
      await dao.insertDictRule();
      final all = await dao.all;
      expect(all, isEmpty);
    });

    test('insert with empty list does nothing extra', () async {
      await dao.insertDictRule(
        dictRule: createRule(name: 'Only'),
        dictRuleList: <DictRule>[],
      );
      final all = await dao.all;
      expect(all.length, equals(1));
    });

    test('insert replaces existing rule with same name', () async {
      await dao.insertDictRule(
        dictRule: createRule(name: 'Dict1', urlRule: 'url1'),
      );
      await dao.insertDictRule(
        dictRule: createRule(name: 'Dict1', urlRule: 'url2'),
      );

      final all = await dao.all;
      expect(all.length, equals(1));
      expect(all.first.urlRule, equals('url2'));
    });
  });

  group('DictRuleDao - Query Methods', () {
    test('all returns empty list when no rules exist', () async {
      final all = await dao.all;
      expect(all, isEmpty);
    });

    test('all returns rules ordered by sortNumber', () async {
      await dao.insertDictRule(
        dictRuleList: <DictRule>[
          createRule(name: 'C', sortNumber: 30),
          createRule(name: 'A', sortNumber: 10),
          createRule(name: 'B', sortNumber: 20),
        ],
      );

      final all = await dao.all;
      expect(all[0].name, equals('A'));
      expect(all[1].name, equals('B'));
      expect(all[2].name, equals('C'));
    });

    test('enabled returns only enabled rules', () async {
      await dao.insertDictRule(
        dictRuleList: <DictRule>[
          createRule(name: 'Enabled1', enabled: true),
          createRule(name: 'Disabled1', enabled: false),
          createRule(name: 'Enabled2', enabled: true),
        ],
      );

      final enabled = await dao.enabled;
      expect(enabled.length, equals(2));
      expect(enabled.every((r) => r.enabled), isTrue);
    });

    test('enabled returns empty when all rules are disabled', () async {
      await dao.insertDictRule(
        dictRuleList: <DictRule>[
          createRule(name: 'D1', enabled: false),
          createRule(name: 'D2', enabled: false),
        ],
      );

      final enabled = await dao.enabled;
      expect(enabled, isEmpty);
    });

    test('enabled returns rules ordered by sortNumber', () async {
      await dao.insertDictRule(
        dictRuleList: <DictRule>[
          createRule(name: 'E2', enabled: true, sortNumber: 20),
          createRule(name: 'E1', enabled: true, sortNumber: 10),
          createRule(name: 'D1', enabled: false, sortNumber: 5),
        ],
      );

      final enabled = await dao.enabled;
      expect(enabled.length, equals(2));
      expect(enabled[0].name, equals('E1'));
      expect(enabled[1].name, equals('E2'));
    });

    test('getByName returns matching rule', () async {
      await dao.insertDictRule(
        dictRule: createRule(name: 'MyDict', urlRule: 'myurl'),
      );

      final found = await dao.getByName('MyDict');
      expect(found, isNotNull);
      expect(found!.name, equals('MyDict'));
      expect(found.urlRule, equals('myurl'));
    });

    test('getByName returns null for non-existent name', () async {
      await dao.insertDictRule(dictRule: createRule(name: 'Existing'));

      final found = await dao.getByName('NonExistent');
      expect(found, isNull);
    });

    test('getByName returns null when no rules exist', () async {
      final found = await dao.getByName('Anything');
      expect(found, isNull);
    });
  });

  group('DictRuleDao - Update', () {
    test('update single rule', () async {
      await dao.insertDictRule(
        dictRule: createRule(name: 'Dict1', urlRule: 'old'),
      );
      final updated = createRule(name: 'Dict1', urlRule: 'new');
      await dao.updateDictRule(dictRule: updated);

      final found = await dao.getByName('Dict1');
      expect(found, isNotNull);
      expect(found!.urlRule, equals('new'));
    });

    test('update multiple rules via list', () async {
      await dao.insertDictRule(
        dictRuleList: <DictRule>[
          createRule(name: 'R1', urlRule: 'old1'),
          createRule(name: 'R2', urlRule: 'old2'),
        ],
      );

      await dao.updateDictRule(
        dictRuleList: <DictRule>[
          createRule(name: 'R1', urlRule: 'new1'),
          createRule(name: 'R2', urlRule: 'new2'),
        ],
      );

      final found1 = await dao.getByName('R1');
      final found2 = await dao.getByName('R2');
      expect(found1!.urlRule, equals('new1'));
      expect(found2!.urlRule, equals('new2'));
    });

    test('update with both single and list updates all', () async {
      await dao.insertDictRule(
        dictRuleList: <DictRule>[
          createRule(name: 'R1', urlRule: 'old1'),
          createRule(name: 'R2', urlRule: 'old2'),
          createRule(name: 'R3', urlRule: 'old3'),
        ],
      );

      await dao.updateDictRule(
        dictRule: createRule(name: 'R1', urlRule: 'new1'),
        dictRuleList: <DictRule>[createRule(name: 'R2', urlRule: 'new2')],
      );

      final found1 = await dao.getByName('R1');
      final found2 = await dao.getByName('R2');
      final found3 = await dao.getByName('R3');
      expect(found1!.urlRule, equals('new1'));
      expect(found2!.urlRule, equals('new2'));
      expect(found3!.urlRule, equals('old3'));
    });

    test('update with null arguments does nothing', () async {
      await dao.insertDictRule(dictRule: createRule(name: 'R1'));
      await dao.updateDictRule();

      final all = await dao.all;
      expect(all.length, equals(1));
    });

    test('update can change enabled and sortNumber', () async {
      await dao.insertDictRule(
        dictRule: createRule(name: 'R1', enabled: true, sortNumber: 1),
      );
      await dao.updateDictRule(
        dictRule: createRule(name: 'R1', enabled: false, sortNumber: 99),
      );

      final found = await dao.getByName('R1');
      expect(found!.enabled, isFalse);
      expect(found.sortNumber, equals(99));
    });
  });

  group('DictRuleDao - Delete', () {
    test('delete single rule', () async {
      await dao.insertDictRule(dictRule: createRule(name: 'R1'));
      await dao.deleteDictRule(dictRule: createRule(name: 'R1'));

      final all = await dao.all;
      expect(all, isEmpty);
    });

    test('delete multiple rules via list', () async {
      await dao.insertDictRule(
        dictRuleList: <DictRule>[
          createRule(name: 'R1'),
          createRule(name: 'R2'),
          createRule(name: 'R3'),
        ],
      );
      await dao.deleteDictRule(
        dictRuleList: <DictRule>[
          createRule(name: 'R1'),
          createRule(name: 'R3'),
        ],
      );

      final all = await dao.all;
      expect(all.length, equals(1));
      expect(all.first.name, equals('R2'));
    });

    test('delete with both single and list deletes all specified', () async {
      await dao.insertDictRule(
        dictRuleList: <DictRule>[
          createRule(name: 'R1'),
          createRule(name: 'R2'),
          createRule(name: 'R3'),
        ],
      );
      await dao.deleteDictRule(
        dictRule: createRule(name: 'R1'),
        dictRuleList: <DictRule>[createRule(name: 'R2')],
      );

      final all = await dao.all;
      expect(all.length, equals(1));
      expect(all.first.name, equals('R3'));
    });

    test('delete with null arguments does nothing', () async {
      await dao.insertDictRule(dictRule: createRule(name: 'R1'));
      await dao.deleteDictRule();

      final all = await dao.all;
      expect(all.length, equals(1));
    });

    test('delete non-existent rule does not throw', () async {
      await dao.insertDictRule(dictRule: createRule(name: 'R1'));
      await dao.deleteDictRule(dictRule: createRule(name: 'NonExistent'));

      final all = await dao.all;
      expect(all.length, equals(1));
    });
  });

  group('DictRuleDao - Stream Methods', () {
    test('flowAll emits list of rules ordered by sortNumber', () async {
      final stream = dao.flowAll();

      await dao.insertDictRule(
        dictRuleList: <DictRule>[
          createRule(name: 'B', sortNumber: 2),
          createRule(name: 'A', sortNumber: 1),
        ],
      );

      final emitted = await stream.first;
      expect(emitted.length, equals(2));
      expect(emitted[0].name, equals('A'));
      expect(emitted[1].name, equals('B'));
    });

    test('flowAll emits empty list when no rules exist', () async {
      final stream = dao.flowAll();
      final emitted = await stream.first;
      expect(emitted, isEmpty);
    });
  });
}
