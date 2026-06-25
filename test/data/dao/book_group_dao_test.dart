import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_flutter/data/app_database_schema.dart' hide BookGroup;
import 'package:legado_flutter/data/dao/book_group_dao.dart';
import 'package:legado_flutter/data/entities/book_group.dart';

AppDatabase createTestDb() {
  return AppDatabase(NativeDatabase.memory());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late BookGroupDao dao;

  setUp(() {
    db = createTestDb();
    dao = BookGroupDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  // ==================== isInRules (pure logic, no DB) ====================

  group('isInRules', () {
    test('negative id returns true', () {
      expect(dao.isInRules(-1), isTrue);
      expect(dao.isInRules(-2), isTrue);
      expect(dao.isInRules(-3), isTrue);
      expect(dao.isInRules(-11), isTrue);
      expect(dao.isInRules(-100), isTrue);
    });

    test('zero returns true (0 is a power of 2 by bit trick)', () {
      // 0 & (0-1) = 0 & -1 = 0, so returns true
      expect(dao.isInRules(0), isTrue);
    });

    test('power of 2 returns true', () {
      expect(dao.isInRules(1), isTrue);
      expect(dao.isInRules(2), isTrue);
      expect(dao.isInRules(4), isTrue);
      expect(dao.isInRules(8), isTrue);
      expect(dao.isInRules(16), isTrue);
      expect(dao.isInRules(32), isTrue);
      expect(dao.isInRules(64), isTrue);
      expect(dao.isInRules(128), isTrue);
      expect(dao.isInRules(256), isTrue);
      expect(dao.isInRules(512), isTrue);
      expect(dao.isInRules(1024), isTrue);
    });

    test('non-power-of-2 positive returns false', () {
      expect(dao.isInRules(3), isFalse);
      expect(dao.isInRules(5), isFalse);
      expect(dao.isInRules(6), isFalse);
      expect(dao.isInRules(7), isFalse);
      expect(dao.isInRules(9), isFalse);
      expect(dao.isInRules(10), isFalse);
      expect(dao.isInRules(12), isFalse);
      expect(dao.isInRules(15), isFalse);
      expect(dao.isInRules(100), isFalse);
    });
  });

  // ==================== Default groups (inserted by beforeOpen) ====================

  group('default groups', () {
    test('database has 6 default groups after opening', () async {
      final all = await dao.all;
      expect(all.length, 6);
    });

    test('default group IDs are -1, -2, -3, -4, -5, -11', () async {
      final all = await dao.all;
      final ids = all.map((g) => g.groupId).toSet();
      expect(ids, containsAll([-1, -2, -3, -4, -5, -11]));
    });
  });

  // ==================== getByID ====================

  group('getByID', () {
    test('returns existing default group', () async {
      final group = await dao.getByID(-1);
      expect(group, isNotNull);
      expect(group!.groupId, -1);
      expect(group.groupName, '全部');
    });

    test('returns null for non-existent group', () async {
      final group = await dao.getByID(999);
      expect(group, isNull);
    });

    test('returns inserted group by ID', () async {
      final testGroup = BookGroup(groupId: 1, groupName: 'TestGroup', order: 0);
      await dao.insertBookGroup(bookGroup: testGroup);
      final group = await dao.getByID(1);
      expect(group, isNotNull);
      expect(group!.groupId, 1);
      expect(group.groupName, 'TestGroup');
    });
  });

  // ==================== getByName ====================

  group('getByName', () {
    test('returns default group by name', () async {
      final group = await dao.getByName('全部');
      expect(group, isNotNull);
      expect(group!.groupId, -1);
    });

    test('returns null for non-existent name', () async {
      final group = await dao.getByName('NonExistent');
      expect(group, isNull);
    });

    test('returns inserted group by name', () async {
      final testGroup = BookGroup(groupId: 2, groupName: 'MyGroup', order: 1);
      await dao.insertBookGroup(bookGroup: testGroup);
      final group = await dao.getByName('MyGroup');
      expect(group, isNotNull);
      expect(group!.groupId, 2);
    });
  });

  // ==================== all ====================

  group('all', () {
    test('returns default groups plus inserted groups', () async {
      await dao.insertBookGroup(
        bookGroupList: [
          BookGroup(groupId: 1, groupName: 'Group1', order: 0),
          BookGroup(groupId: 2, groupName: 'Group2', order: 1),
        ],
      );
      final all = await dao.all;
      expect(all.length, 8); // 6 default + 2 inserted
    });

    test('groups are ordered by order field', () async {
      final all = await dao.all;
      for (int i = 1; i < all.length; i++) {
        expect(all[i].order >= all[i - 1].order, isTrue);
      }
    });
  });

  // ==================== idsSum ====================

  group('idsSum', () {
    test('returns 0 with only default groups (all negative IDs)', () async {
      final sum = await dao.idsSum;
      expect(sum, 0);
    });

    test('returns sum of non-negative group IDs', () async {
      await dao.insertBookGroup(
        bookGroupList: [
          BookGroup(groupId: 1, groupName: 'G1', order: 0),
          BookGroup(groupId: 2, groupName: 'G2', order: 1),
          BookGroup(groupId: 4, groupName: 'G4', order: 2),
        ],
      );
      final sum = await dao.idsSum;
      expect(sum, 1 + 2 + 4); // 7
    });
  });

  // ==================== maxOrder ====================

  group('maxOrder', () {
    test(
      'returns null when only default groups exist (all negative IDs)',
      () async {
        final max = await dao.maxOrder;
        expect(max, isNull);
      },
    );

    test('returns max order among non-negative groups', () async {
      await dao.insertBookGroup(
        bookGroupList: [
          BookGroup(groupId: 1, groupName: 'G1', order: 5),
          BookGroup(groupId: 2, groupName: 'G2', order: 10),
          BookGroup(groupId: 4, groupName: 'G4', order: 3),
        ],
      );
      final max = await dao.maxOrder;
      expect(max, 10);
    });
  });

  // ==================== canAddGroup ====================

  group('canAddGroup', () {
    test('returns true when fewer than 64 groups', () async {
      final canAdd = await dao.canAddGroup;
      expect(canAdd, isTrue);
    });
  });

  // ==================== enableGroup ====================

  group('enableGroup', () {
    test('sets show to true for a group', () async {
      final testGroup = BookGroup(
        groupId: 1,
        groupName: 'HiddenGroup',
        order: 0,
        show: false,
      );
      await dao.insertBookGroup(bookGroup: testGroup);

      var group = await dao.getByID(1);
      expect(group!.show, isFalse);

      await dao.enableGroup(1);

      group = await dao.getByID(1);
      expect(group!.show, isTrue);
    });

    test('enableGroup on default group sets show to true', () async {
      // Default group -5 has show=0
      var group = await dao.getByID(-5);
      expect(group!.show, isFalse);

      await dao.enableGroup(-5);

      group = await dao.getByID(-5);
      expect(group!.show, isTrue);
    });
  });

  // ==================== getGroupNames ====================

  group('getGroupNames', () {
    test('returns empty list when no matching groups', () async {
      final names = await dao.getGroupNames(1);
      expect(names, isEmpty);
    });

    test('returns names of groups whose IDs match the bitmask', () async {
      await dao.insertBookGroup(
        bookGroupList: [
          BookGroup(groupId: 1, groupName: 'GroupA', order: 0),
          BookGroup(groupId: 2, groupName: 'GroupB', order: 1),
          BookGroup(groupId: 4, groupName: 'GroupC', order: 2),
        ],
      );
      // id=3 (binary 011) matches groupId 1 and 2
      final names = await dao.getGroupNames(3);
      expect(names, containsAll(['GroupA', 'GroupB']));
      expect(names, isNot(contains('GroupC')));
    });

    test('returns only groups with groupId > 0', () async {
      // id=-1 (all bits set) should only match groups with groupId > 0
      await dao.insertBookGroup(
        bookGroupList: [BookGroup(groupId: 1, groupName: 'GroupA', order: 0)],
      );
      final names = await dao.getGroupNames(-1);
      expect(names, contains('GroupA'));
    });
  });

  // ==================== insertBookGroup ====================

  group('insertBookGroup', () {
    test('insert single book group', () async {
      final testGroup = BookGroup(
        groupId: 8,
        groupName: 'InsertedGroup',
        order: 0,
      );
      await dao.insertBookGroup(bookGroup: testGroup);
      final group = await dao.getByID(8);
      expect(group, isNotNull);
      expect(group!.groupName, 'InsertedGroup');
    });

    test('insert multiple book groups', () async {
      await dao.insertBookGroup(
        bookGroupList: [
          BookGroup(groupId: 16, groupName: 'Batch1', order: 0),
          BookGroup(groupId: 32, groupName: 'Batch2', order: 1),
        ],
      );
      final g1 = await dao.getByID(16);
      final g2 = await dao.getByID(32);
      expect(g1, isNotNull);
      expect(g1!.groupName, 'Batch1');
      expect(g2, isNotNull);
      expect(g2!.groupName, 'Batch2');
    });

    test('insert with both single and list parameters', () async {
      await dao.insertBookGroup(
        bookGroup: BookGroup(groupId: 64, groupName: 'Single', order: 0),
        bookGroupList: [BookGroup(groupId: 128, groupName: 'List1', order: 1)],
      );
      final g1 = await dao.getByID(64);
      final g2 = await dao.getByID(128);
      expect(g1, isNotNull);
      expect(g2, isNotNull);
    });

    test('insert replaces existing group with same ID', () async {
      await dao.insertBookGroup(
        bookGroup: BookGroup(groupId: 1, groupName: 'Original', order: 0),
      );
      await dao.insertBookGroup(
        bookGroup: BookGroup(groupId: 1, groupName: 'Replaced', order: 0),
      );
      final group = await dao.getByID(1);
      expect(group!.groupName, 'Replaced');
    });
  });

  // ==================== updateBookGroup ====================

  group('updateBookGroup', () {
    test('update single book group', () async {
      await dao.insertBookGroup(
        bookGroup: BookGroup(groupId: 1, groupName: 'Before', order: 0),
      );
      await dao.updateBookGroup(
        bookGroup: BookGroup(groupId: 1, groupName: 'After', order: 5),
      );
      final group = await dao.getByID(1);
      expect(group!.groupName, 'After');
      expect(group.order, 5);
    });

    test('update multiple book groups', () async {
      await dao.insertBookGroup(
        bookGroupList: [
          BookGroup(groupId: 1, groupName: 'A', order: 0),
          BookGroup(groupId: 2, groupName: 'B', order: 1),
        ],
      );
      await dao.updateBookGroup(
        bookGroupList: [
          BookGroup(groupId: 1, groupName: 'A_Updated', order: 10),
          BookGroup(groupId: 2, groupName: 'B_Updated', order: 20),
        ],
      );
      final g1 = await dao.getByID(1);
      final g2 = await dao.getByID(2);
      expect(g1!.groupName, 'A_Updated');
      expect(g2!.groupName, 'B_Updated');
    });
  });

  // ==================== deleteBookGroup ====================

  group('deleteBookGroup', () {
    test('delete single book group', () async {
      await dao.insertBookGroup(
        bookGroup: BookGroup(groupId: 1, groupName: 'ToDelete', order: 0),
      );
      expect(await dao.getByID(1), isNotNull);

      await dao.deleteBookGroup(
        bookGroup: BookGroup(groupId: 1, groupName: 'ToDelete', order: 0),
      );
      expect(await dao.getByID(1), isNull);
    });

    test('delete multiple book groups', () async {
      await dao.insertBookGroup(
        bookGroupList: [
          BookGroup(groupId: 1, groupName: 'A', order: 0),
          BookGroup(groupId: 2, groupName: 'B', order: 1),
        ],
      );
      await dao.deleteBookGroup(
        bookGroupList: [
          BookGroup(groupId: 1, groupName: 'A', order: 0),
          BookGroup(groupId: 2, groupName: 'B', order: 1),
        ],
      );
      expect(await dao.getByID(1), isNull);
      expect(await dao.getByID(2), isNull);
    });

    test('delete does not affect other groups', () async {
      await dao.insertBookGroup(
        bookGroupList: [
          BookGroup(groupId: 1, groupName: 'Keep', order: 0),
          BookGroup(groupId: 2, groupName: 'Remove', order: 1),
        ],
      );
      await dao.deleteBookGroup(
        bookGroup: BookGroup(groupId: 2, groupName: 'Remove', order: 1),
      );
      expect(await dao.getByID(1), isNotNull);
      expect(await dao.getByID(2), isNull);
    });
  });

  // ==================== getUnusedId ====================

  group('getUnusedId', () {
    test('returns 1 when no user groups exist', () async {
      final id = await dao.getUnusedId();
      expect(id, 1);
    });

    test('returns next unused power-of-2 ID', () async {
      await dao.insertBookGroup(
        bookGroup: BookGroup(groupId: 1, groupName: 'G1', order: 0),
      );
      final id = await dao.getUnusedId();
      expect(id, 2);
    });

    test('skips IDs already in use', () async {
      await dao.insertBookGroup(
        bookGroupList: [
          BookGroup(groupId: 1, groupName: 'G1', order: 0),
          BookGroup(groupId: 2, groupName: 'G2', order: 1),
        ],
      );
      final id = await dao.getUnusedId();
      expect(id, 4);
    });

    test('finds unused ID when gaps exist', () async {
      await dao.insertBookGroup(
        bookGroupList: [
          BookGroup(groupId: 1, groupName: 'G1', order: 0),
          BookGroup(groupId: 4, groupName: 'G4', order: 1),
        ],
      );
      // idsSum = 1 + 4 = 5 (binary 101)
      // id=1: 1 & 5 = 1 != 0 -> shift
      // id=2: 2 & 5 = 0 -> return 2
      final id = await dao.getUnusedId();
      expect(id, 2);
    });
  });
}
