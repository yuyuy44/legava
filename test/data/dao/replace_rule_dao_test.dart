import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/data/app_database_schema.dart' hide ReplaceRule;
import 'package:legava_flutter/data/dao/replace_rule_dao.dart';
import 'package:legava_flutter/data/entities/replace_rule.dart';

AppDatabase createTestDb() {
  return AppDatabase(NativeDatabase.memory());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late ReplaceRuleDao dao;

  setUp(() {
    db = createTestDb();
    dao = ReplaceRuleDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  // Helper to create a ReplaceRule with sensible defaults
  ReplaceRule createRule({
    int? id,
    String name = 'Test Rule',
    String? group,
    String pattern = 'old',
    String replacement = 'new',
    String? scope,
    bool scopeTitle = false,
    bool scopeContent = true,
    String? excludeScope,
    bool isEnabled = true,
    bool isRegex = true,
    int timeoutMillisecond = 3000,
    int order = 0,
  }) {
    return ReplaceRule(
      id: id,
      name: name,
      group: group,
      pattern: pattern,
      replacement: replacement,
      scope: scope,
      scopeTitle: scopeTitle,
      scopeContent: scopeContent,
      excludeScope: excludeScope,
      isEnabled: isEnabled,
      isRegex: isRegex,
      timeoutMillisecond: timeoutMillisecond,
      order: order,
    );
  }

  group('ReplaceRuleDao - Insert and Get', () {
    test('insert single rule and findById', () async {
      final rule = createRule(id: 1, name: 'Rule1');
      await dao.insertReplaceRule(replaceRule: rule);

      final found = await dao.findById(1);
      expect(found, isNotNull);
      expect(found!.id, equals(1));
      expect(found.name, equals('Rule1'));
      expect(found.pattern, equals('old'));
      expect(found.replacement, equals('new'));
    });

    test('findById returns null for non-existent id', () async {
      final found = await dao.findById(999);
      expect(found, isNull);
    });

    test('insert multiple rules and get all', () async {
      final List<ReplaceRule> rules = [
        createRule(id: 10, name: 'Rule10', order: 2),
        createRule(id: 20, name: 'Rule20', order: 1),
        createRule(id: 30, name: 'Rule30', order: 3),
      ];
      await dao.insertReplaceRule(replaceRulesList: rules);

      final all = await dao.all;
      expect(all.length, equals(3));
      // Ordered by sortOrder ASC
      expect(all[0].name, equals('Rule20'));
      expect(all[1].name, equals('Rule10'));
      expect(all[2].name, equals('Rule30'));
    });

    test('insert with both single and list inserts all', () async {
      final single = createRule(id: 1, name: 'Single');
      final List<ReplaceRule> list = [
        createRule(id: 2, name: 'List1'),
        createRule(id: 3, name: 'List2'),
      ];
      await dao.insertReplaceRule(replaceRule: single, replaceRulesList: list);

      final all = await dao.all;
      expect(all.length, equals(3));
    });
  });

  group('ReplaceRuleDao - Query Methods', () {
    test('allEnabled returns only enabled rules', () async {
      await dao.insertReplaceRule(
        replaceRulesList: <ReplaceRule>[
          createRule(id: 1, name: 'Enabled1', isEnabled: true),
          createRule(id: 2, name: 'Disabled1', isEnabled: false),
          createRule(id: 3, name: 'Enabled2', isEnabled: true),
        ],
      );

      final enabled = await dao.allEnabled;
      expect(enabled.length, equals(2));
      expect(enabled.every((r) => r.isEnabled), isTrue);
    });

    test('findByIds returns matching rules', () async {
      await dao.insertReplaceRule(
        replaceRulesList: <ReplaceRule>[
          createRule(id: 1, name: 'Rule1'),
          createRule(id: 2, name: 'Rule2'),
          createRule(id: 3, name: 'Rule3'),
        ],
      );

      final found = await dao.findByIds([1, 3]);
      expect(found.length, equals(2));
      expect(found.any((r) => r.id == 1), isTrue);
      expect(found.any((r) => r.id == 3), isTrue);
    });

    test('findByIds with empty list returns empty', () async {
      await dao.insertReplaceRule(replaceRule: createRule(id: 1));
      final found = await dao.findByIds([]);
      expect(found, isEmpty);
    });

    test('getByGroup returns rules matching group', () async {
      await dao.insertReplaceRule(
        replaceRulesList: <ReplaceRule>[
          createRule(id: 1, name: 'R1', group: 'GroupA'),
          createRule(id: 2, name: 'R2', group: 'GroupB'),
          createRule(id: 3, name: 'R3', group: 'GroupA_Sub'),
        ],
      );

      final result = await dao.getByGroup('GroupA');
      expect(result.length, equals(2));
      expect(result.any((r) => r.name == 'R1'), isTrue);
      expect(result.any((r) => r.name == 'R3'), isTrue);
    });

    test('noGroup returns rules with null or empty group', () async {
      await dao.insertReplaceRule(
        replaceRulesList: <ReplaceRule>[
          createRule(id: 1, name: 'R1', group: null),
          createRule(id: 2, name: 'R2', group: ''),
          createRule(id: 3, name: 'R3', group: 'GroupA'),
        ],
      );

      final result = await dao.noGroup;
      expect(result.length, equals(2));
      expect(result.any((r) => r.name == 'R1'), isTrue);
      expect(result.any((r) => r.name == 'R2'), isTrue);
    });

    test(
      'findEnabledByContentScope returns matching enabled content rules',
      () async {
        await dao.insertReplaceRule(
          replaceRulesList: <ReplaceRule>[
            createRule(
              id: 1,
              name: 'ContentMatch',
              isEnabled: true,
              scopeContent: true,
              scope: 'myBook',
            ),
            createRule(
              id: 2,
              name: 'DisabledRule',
              isEnabled: false,
              scopeContent: true,
              scope: 'myBook',
            ),
            createRule(
              id: 3,
              name: 'NoScopeContent',
              isEnabled: true,
              scopeContent: false,
              scope: 'myBook',
            ),
            createRule(
              id: 4,
              name: 'ContentNoScope',
              isEnabled: true,
              scopeContent: true,
              scope: null,
            ),
          ],
        );

        final result = await dao.findEnabledByContentScope('myBook', 'origin1');
        expect(result.length, equals(2));
        expect(result.any((r) => r.name == 'ContentMatch'), isTrue);
        expect(result.any((r) => r.name == 'ContentNoScope'), isTrue);
      },
    );

    test(
      'findEnabledByContentScope excludes rules with matching excludeScope',
      () async {
        await dao.insertReplaceRule(
          replaceRulesList: <ReplaceRule>[
            createRule(
              id: 1,
              name: 'Excluded',
              isEnabled: true,
              scopeContent: true,
              scope: null,
              excludeScope: 'myBook',
            ),
            createRule(
              id: 2,
              name: 'NotExcluded',
              isEnabled: true,
              scopeContent: true,
              scope: null,
              excludeScope: 'otherBook',
            ),
          ],
        );

        final result = await dao.findEnabledByContentScope('myBook', 'origin1');
        expect(result.length, equals(1));
        expect(result.first.name, equals('NotExcluded'));
      },
    );

    test(
      'findEnabledByTitleScope returns matching enabled title rules',
      () async {
        await dao.insertReplaceRule(
          replaceRulesList: <ReplaceRule>[
            createRule(
              id: 1,
              name: 'TitleMatch',
              isEnabled: true,
              scopeTitle: true,
              scope: 'myBook',
            ),
            createRule(
              id: 2,
              name: 'ContentOnly',
              isEnabled: true,
              scopeTitle: false,
              scopeContent: true,
              scope: 'myBook',
            ),
          ],
        );

        final result = await dao.findEnabledByTitleScope('myBook', 'origin1');
        expect(result.length, equals(1));
        expect(result.first.name, equals('TitleMatch'));
      },
    );
  });

  group('ReplaceRuleDao - Update', () {
    test('update single rule', () async {
      final rule = createRule(id: 1, name: 'Original');
      await dao.insertReplaceRule(replaceRule: rule);

      final updated = rule.copyWith(name: 'Updated');
      await dao.updateReplaceRule(replaceRule: updated);

      final found = await dao.findById(1);
      expect(found, isNotNull);
      expect(found!.name, equals('Updated'));
    });

    test('update multiple rules', () async {
      final List<ReplaceRule> rules = [
        createRule(id: 1, name: 'R1'),
        createRule(id: 2, name: 'R2'),
      ];
      await dao.insertReplaceRule(replaceRulesList: rules);

      final List<ReplaceRule> updatedRules = [
        rules[0].copyWith(name: 'U1'),
        rules[1].copyWith(name: 'U2'),
      ];
      await dao.updateReplaceRule(replaceRulesList: updatedRules);

      final found1 = await dao.findById(1);
      final found2 = await dao.findById(2);
      expect(found1!.name, equals('U1'));
      expect(found2!.name, equals('U2'));
    });

    test('update with both single and list updates all', () async {
      await dao.insertReplaceRule(
        replaceRulesList: <ReplaceRule>[
          createRule(id: 1, name: 'R1'),
          createRule(id: 2, name: 'R2'),
          createRule(id: 3, name: 'R3'),
        ],
      );

      await dao.updateReplaceRule(
        replaceRule: createRule(id: 1, name: 'U1'),
        replaceRulesList: <ReplaceRule>[createRule(id: 2, name: 'U2')],
      );

      final found1 = await dao.findById(1);
      final found2 = await dao.findById(2);
      final found3 = await dao.findById(3);
      expect(found1!.name, equals('U1'));
      expect(found2!.name, equals('U2'));
      expect(found3!.name, equals('R3'));
    });
  });

  group('ReplaceRuleDao - Delete', () {
    test('delete single rule', () async {
      await dao.insertReplaceRule(replaceRule: createRule(id: 1));
      await dao.deleteReplaceRule(replaceRule: createRule(id: 1));

      final found = await dao.findById(1);
      expect(found, isNull);
    });

    test('delete multiple rules', () async {
      await dao.insertReplaceRule(
        replaceRulesList: <ReplaceRule>[
          createRule(id: 1),
          createRule(id: 2),
          createRule(id: 3),
        ],
      );
      await dao.deleteReplaceRule(
        replaceRulesList: <ReplaceRule>[createRule(id: 1), createRule(id: 3)],
      );

      final all = await dao.all;
      expect(all.length, equals(1));
      expect(all.first.id, equals(2));
    });

    test('delete with both single and list deletes all', () async {
      await dao.insertReplaceRule(
        replaceRulesList: <ReplaceRule>[
          createRule(id: 1),
          createRule(id: 2),
          createRule(id: 3),
        ],
      );
      await dao.deleteReplaceRule(
        replaceRule: createRule(id: 1),
        replaceRulesList: <ReplaceRule>[createRule(id: 2)],
      );

      final all = await dao.all;
      expect(all.length, equals(1));
      expect(all.first.id, equals(3));
    });
  });

  group('ReplaceRuleDao - Enable All', () {
    test('enableAll(true) enables all rules', () async {
      await dao.insertReplaceRule(
        replaceRulesList: <ReplaceRule>[
          createRule(id: 1, isEnabled: false),
          createRule(id: 2, isEnabled: false),
        ],
      );
      await dao.enableAll(true);

      final enabled = await dao.allEnabled;
      expect(enabled.length, equals(2));
    });

    test('enableAll(false) disables all rules', () async {
      await dao.insertReplaceRule(
        replaceRulesList: <ReplaceRule>[
          createRule(id: 1, isEnabled: true),
          createRule(id: 2, isEnabled: true),
        ],
      );
      await dao.enableAll(false);

      final enabled = await dao.allEnabled;
      expect(enabled, isEmpty);
    });
  });

  group('ReplaceRuleDao - Aggregate Properties', () {
    test('minOrder returns minimum sortOrder', () async {
      await dao.insertReplaceRule(
        replaceRulesList: <ReplaceRule>[
          createRule(id: 1, order: 5),
          createRule(id: 2, order: -3),
          createRule(id: 3, order: 10),
        ],
      );
      final min = await dao.minOrder;
      expect(min, equals(-3));
    });

    test('minOrder returns null when no rules exist', () async {
      final min = await dao.minOrder;
      expect(min, isNull);
    });

    test('summary returns count of disabled rules', () async {
      await dao.insertReplaceRule(
        replaceRulesList: <ReplaceRule>[
          createRule(id: 1, isEnabled: true),
          createRule(id: 2, isEnabled: false),
          createRule(id: 3, isEnabled: false),
        ],
      );
      final sum = await dao.summary;
      expect(sum, equals(2));
    });

    test('summary returns 0 when no rules exist', () async {
      final sum = await dao.summary;
      expect(sum, equals(0));
    });
  });

  group('ReplaceRuleDao - Groups', () {
    test('getAllGroups returns deduplicated and split groups', () async {
      await dao.insertReplaceRule(
        replaceRulesList: <ReplaceRule>[
          createRule(id: 1, group: 'GroupA,GroupB'),
          createRule(id: 2, group: 'GroupB；GroupC'),
          createRule(id: 3, group: 'GroupA'),
        ],
      );
      final groups = await dao.getAllGroups();
      // Groups should be deduplicated and sorted
      expect(groups, containsAll(['GroupA', 'GroupB', 'GroupC']));
      expect(groups.length, equals(3));
    });

    test('allGroupsUnProcessed returns raw group strings', () async {
      await dao.insertReplaceRule(
        replaceRulesList: <ReplaceRule>[
          createRule(id: 1, group: 'GroupA,GroupB'),
          createRule(id: 2, group: null),
          createRule(id: 3, group: ''),
        ],
      );
      final groups = await dao.allGroupsUnProcessed;
      // Should contain the raw group strings (non-null, non-empty)
      expect(groups.length, equals(1));
      expect(groups, contains('GroupA,GroupB'));
    });
  });

  group('ReplaceRuleDao - Stream Methods', () {
    test('flowAll emits list of rules ordered by sortOrder', () async {
      final stream = dao.flowAll();

      await dao.insertReplaceRule(
        replaceRulesList: <ReplaceRule>[
          createRule(id: 1, name: 'R1', order: 2),
          createRule(id: 2, name: 'R2', order: 1),
        ],
      );

      final emitted = await stream.first;
      expect(emitted.length, equals(2));
      expect(emitted[0].name, equals('R2'));
      expect(emitted[1].name, equals('R1'));
    });

    test('flowSearch filters by group and name', () async {
      final stream = dao.flowSearch('Alpha');

      await dao.insertReplaceRule(
        replaceRulesList: <ReplaceRule>[
          createRule(id: 1, name: 'AlphaRule', group: 'GroupX'),
          createRule(id: 2, name: 'BetaRule', group: 'AlphaGroup'),
          createRule(id: 3, name: 'GammaRule', group: 'GroupZ'),
        ],
      );

      final emitted = await stream.first;
      expect(emitted.length, equals(2));
      expect(emitted.any((r) => r.name == 'AlphaRule'), isTrue);
      expect(emitted.any((r) => r.name == 'BetaRule'), isTrue);
    });

    test('flowEnabled emits only enabled rules', () async {
      final stream = dao.flowEnabled();

      await dao.insertReplaceRule(
        replaceRulesList: <ReplaceRule>[
          createRule(id: 1, name: 'Enabled', isEnabled: true),
          createRule(id: 2, name: 'Disabled', isEnabled: false),
        ],
      );

      final emitted = await stream.first;
      expect(emitted.length, equals(1));
      expect(emitted.first.name, equals('Enabled'));
    });

    test('flowDisabled emits only disabled rules', () async {
      final stream = dao.flowDisabled();

      await dao.insertReplaceRule(
        replaceRulesList: <ReplaceRule>[
          createRule(id: 1, name: 'Enabled', isEnabled: true),
          createRule(id: 2, name: 'Disabled', isEnabled: false),
        ],
      );

      final emitted = await stream.first;
      expect(emitted.length, equals(1));
      expect(emitted.first.name, equals('Disabled'));
    });

    test(
      'flowNoGroup emits rules with null, empty, or ungrouped group',
      () async {
        final stream = dao.flowNoGroup();

        await dao.insertReplaceRule(
          replaceRulesList: <ReplaceRule>[
            createRule(id: 1, name: 'NoGroup1', group: null),
            createRule(id: 2, name: 'NoGroup2', group: ''),
            createRule(id: 3, name: 'Ungrouped', group: '未分组'),
            createRule(id: 4, name: 'HasGroup', group: 'GroupA'),
          ],
        );

        final emitted = await stream.first;
        expect(emitted.length, equals(3));
        expect(emitted.any((r) => r.name == 'NoGroup1'), isTrue);
        expect(emitted.any((r) => r.name == 'NoGroup2'), isTrue);
        expect(emitted.any((r) => r.name == 'Ungrouped'), isTrue);
      },
    );
  });
}
