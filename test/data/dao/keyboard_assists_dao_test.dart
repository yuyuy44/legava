import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/data/app_database_schema.dart'
    hide KeyboardAssist;
import 'package:legava_flutter/data/dao/keyboard_assists_dao.dart';
import 'package:legava_flutter/data/entities/keyboard_assist.dart';

AppDatabase createTestDb() => AppDatabase(NativeDatabase.memory());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late KeyboardAssistsDao dao;

  setUp(() async {
    db = createTestDb();
    dao = KeyboardAssistsDao(db);
    // 清空 DB 迁移期间加载的默认 keyboardAssists 数据，确保测试从空表开始
    await db.customStatement('DELETE FROM keyboard_assists');
  });

  tearDown(() async {
    await db.close();
  });

  KeyboardAssist createAssist({
    int type = 0,
    String key = 'testKey',
    String value = 'testValue',
    int serialNo = 0,
  }) {
    return KeyboardAssist(
      type: type,
      key: key,
      value: value,
      serialNo: serialNo,
    );
  }

  group('KeyboardAssistsDao - Insert', () {
    test('insert single assist and retrieve via all', () async {
      final assist = createAssist(type: 0, key: 'k1', value: 'v1', serialNo: 1);
      await dao.insertKeyboardAssist(assist: assist);

      final all = await dao.all;
      expect(all.length, equals(1));
      expect(all[0].type, equals(0));
      expect(all[0].key, equals('k1'));
      expect(all[0].value, equals('v1'));
      expect(all[0].serialNo, equals(1));
    });

    test('insert multiple assists via assistList', () async {
      final assists = [
        createAssist(type: 0, key: 'k1', value: 'v1', serialNo: 2),
        createAssist(type: 1, key: 'k2', value: 'v2', serialNo: 1),
        createAssist(type: 0, key: 'k3', value: 'v3', serialNo: 3),
      ];
      await dao.insertKeyboardAssist(assistList: assists);

      final all = await dao.all;
      expect(all.length, equals(3));
    });

    test('insert with both single and list inserts all', () async {
      final single = createAssist(
        type: 0,
        key: 'single',
        value: 'vs',
        serialNo: 1,
      );
      final list = [
        createAssist(type: 1, key: 'list1', value: 'vl1', serialNo: 2),
        createAssist(type: 2, key: 'list2', value: 'vl2', serialNo: 3),
      ];
      await dao.insertKeyboardAssist(assist: single, assistList: list);

      final all = await dao.all;
      expect(all.length, equals(3));
    });

    test('insert with null assist and null assistList does nothing', () async {
      await dao.insertKeyboardAssist();
      final all = await dao.all;
      expect(all, isEmpty);
    });

    test('insert with empty assistList does nothing for list part', () async {
      final single = createAssist(type: 0, key: 'k1', value: 'v1', serialNo: 1);
      await dao.insertKeyboardAssist(assist: single, assistList: []);
      final all = await dao.all;
      expect(all.length, equals(1));
    });

    test('insert replaces existing record with same composite key', () async {
      await dao.insertKeyboardAssist(
        assist: createAssist(
          type: 0,
          key: 'k1',
          value: 'original',
          serialNo: 1,
        ),
      );
      await dao.insertKeyboardAssist(
        assist: createAssist(
          type: 0,
          key: 'k1',
          value: 'replaced',
          serialNo: 2,
        ),
      );

      final all = await dao.all;
      expect(all.length, equals(1));
      expect(all[0].value, equals('replaced'));
      expect(all[0].serialNo, equals(2));
    });
  });

  group('KeyboardAssistsDao - Query Methods', () {
    test('all returns items ordered by serialNo ascending', () async {
      await dao.insertKeyboardAssist(
        assistList: [
          createAssist(type: 0, key: 'k1', value: 'v1', serialNo: 30),
          createAssist(type: 0, key: 'k2', value: 'v2', serialNo: 10),
          createAssist(type: 0, key: 'k3', value: 'v3', serialNo: 20),
        ],
      );

      final all = await dao.all;
      expect(all.length, equals(3));
      expect(all[0].serialNo, equals(10));
      expect(all[1].serialNo, equals(20));
      expect(all[2].serialNo, equals(30));
    });

    test('all returns empty list when no data', () async {
      final all = await dao.all;
      expect(all, isEmpty);
    });

    test('getByType returns items matching type ordered by serialNo', () async {
      await dao.insertKeyboardAssist(
        assistList: [
          createAssist(type: 0, key: 'k1', value: 'v1', serialNo: 3),
          createAssist(type: 1, key: 'k2', value: 'v2', serialNo: 1),
          createAssist(type: 0, key: 'k3', value: 'v3', serialNo: 1),
          createAssist(type: 1, key: 'k4', value: 'v4', serialNo: 2),
        ],
      );

      final type0 = await dao.getByType(0);
      expect(type0.length, equals(2));
      expect(type0.every((a) => a.type == 0), isTrue);
      expect(type0[0].serialNo, lessThanOrEqualTo(type0[1].serialNo));

      final type1 = await dao.getByType(1);
      expect(type1.length, equals(2));
      expect(type1.every((a) => a.type == 1), isTrue);
    });

    test('getByType returns empty list for non-existent type', () async {
      await dao.insertKeyboardAssist(
        assist: createAssist(type: 0, key: 'k1', value: 'v1', serialNo: 1),
      );
      final result = await dao.getByType(99);
      expect(result, isEmpty);
    });

    test('maxSerialNo returns maximum serialNo value', () async {
      await dao.insertKeyboardAssist(
        assistList: [
          createAssist(type: 0, key: 'k1', value: 'v1', serialNo: 5),
          createAssist(type: 0, key: 'k2', value: 'v2', serialNo: 15),
          createAssist(type: 1, key: 'k3', value: 'v3', serialNo: 10),
        ],
      );

      final max = await dao.maxSerialNo;
      expect(max, equals(15));
    });

    test('maxSerialNo returns 0 when no data exists', () async {
      final max = await dao.maxSerialNo;
      expect(max, equals(0));
    });
  });

  group('KeyboardAssistsDao - Stream Methods', () {
    test('flowAll emits list ordered by serialNo', () async {
      await dao.insertKeyboardAssist(
        assistList: [
          createAssist(type: 0, key: 'k1', value: 'v1', serialNo: 20),
          createAssist(type: 0, key: 'k2', value: 'v2', serialNo: 10),
        ],
      );

      final emitted = await dao.flowAll().first;
      expect(emitted.length, equals(2));
      expect(emitted[0].serialNo, equals(10));
      expect(emitted[1].serialNo, equals(20));
    });

    test('flowAll emits empty list when no data', () async {
      final emitted = await dao.flowAll().first;
      expect(emitted, isEmpty);
    });

    test('flowByType emits items matching type ordered by serialNo', () async {
      await dao.insertKeyboardAssist(
        assistList: [
          createAssist(type: 0, key: 'k1', value: 'v1', serialNo: 5),
          createAssist(type: 1, key: 'k2', value: 'v2', serialNo: 1),
          createAssist(type: 0, key: 'k3', value: 'v3', serialNo: 2),
        ],
      );

      final emitted = await dao.flowByType(0).first;
      expect(emitted.length, equals(2));
      expect(emitted.every((a) => a.type == 0), isTrue);
      expect(emitted[0].serialNo, lessThanOrEqualTo(emitted[1].serialNo));
    });

    test('flowByType emits empty list for non-existent type', () async {
      await dao.insertKeyboardAssist(
        assist: createAssist(type: 0, key: 'k1', value: 'v1', serialNo: 1),
      );
      final emitted = await dao.flowByType(99).first;
      expect(emitted, isEmpty);
    });
  });

  group('KeyboardAssistsDao - Update', () {
    test('update single assist changes value and serialNo', () async {
      final assist = createAssist(
        type: 0,
        key: 'k1',
        value: 'original',
        serialNo: 1,
      );
      await dao.insertKeyboardAssist(assist: assist);

      final updated = assist.copyWith(value: 'updated', serialNo: 10);
      await dao.updateKeyboardAssist(assist: updated);

      final all = await dao.all;
      expect(all.length, equals(1));
      expect(all[0].value, equals('updated'));
      expect(all[0].serialNo, equals(10));
    });

    test('update multiple assists via assistList', () async {
      final assists = [
        createAssist(type: 0, key: 'k1', value: 'v1', serialNo: 1),
        createAssist(type: 1, key: 'k2', value: 'v2', serialNo: 2),
      ];
      await dao.insertKeyboardAssist(assistList: assists);

      final updated = [
        assists[0].copyWith(value: 'u1', serialNo: 10),
        assists[1].copyWith(value: 'u2', serialNo: 20),
      ];
      await dao.updateKeyboardAssist(assistList: updated);

      final all = await dao.all;
      expect(all.length, equals(2));
      expect(all.any((a) => a.value == 'u1' && a.serialNo == 10), isTrue);
      expect(all.any((a) => a.value == 'u2' && a.serialNo == 20), isTrue);
    });

    test('update with both single and list updates all', () async {
      await dao.insertKeyboardAssist(
        assistList: [
          createAssist(type: 0, key: 'k1', value: 'v1', serialNo: 1),
          createAssist(type: 1, key: 'k2', value: 'v2', serialNo: 2),
          createAssist(type: 2, key: 'k3', value: 'v3', serialNo: 3),
        ],
      );

      await dao.updateKeyboardAssist(
        assist: createAssist(type: 0, key: 'k1', value: 'u1', serialNo: 11),
        assistList: [
          createAssist(type: 1, key: 'k2', value: 'u2', serialNo: 22),
        ],
      );

      final all = await dao.all;
      expect(all.length, equals(3));
      final k1 = all.firstWhere((a) => a.key == 'k1');
      final k2 = all.firstWhere((a) => a.key == 'k2');
      final k3 = all.firstWhere((a) => a.key == 'k3');
      expect(k1.value, equals('u1'));
      expect(k2.value, equals('u2'));
      expect(k3.value, equals('v3'));
    });

    test('update non-existent assist does not insert new row', () async {
      await dao.updateKeyboardAssist(
        assist: createAssist(
          type: 99,
          key: 'nonexistent',
          value: 'val',
          serialNo: 1,
        ),
      );

      final all = await dao.all;
      expect(all, isEmpty);
    });
  });

  group('KeyboardAssistsDao - Delete', () {
    test('delete single assist removes it', () async {
      final assist = createAssist(type: 0, key: 'k1', value: 'v1', serialNo: 1);
      await dao.insertKeyboardAssist(assist: assist);
      expect((await dao.all).length, equals(1));

      await dao.deleteKeyboardAssist(assist: assist);
      expect((await dao.all), isEmpty);
    });

    test('delete multiple assists via assistList', () async {
      await dao.insertKeyboardAssist(
        assistList: [
          createAssist(type: 0, key: 'k1', value: 'v1', serialNo: 1),
          createAssist(type: 1, key: 'k2', value: 'v2', serialNo: 2),
          createAssist(type: 2, key: 'k3', value: 'v3', serialNo: 3),
        ],
      );

      await dao.deleteKeyboardAssist(
        assistList: [
          createAssist(type: 0, key: 'k1'),
          createAssist(type: 2, key: 'k3'),
        ],
      );

      final all = await dao.all;
      expect(all.length, equals(1));
      expect(all[0].key, equals('k2'));
    });

    test('delete with both single and list deletes all specified', () async {
      await dao.insertKeyboardAssist(
        assistList: [
          createAssist(type: 0, key: 'k1', value: 'v1', serialNo: 1),
          createAssist(type: 1, key: 'k2', value: 'v2', serialNo: 2),
          createAssist(type: 2, key: 'k3', value: 'v3', serialNo: 3),
        ],
      );

      await dao.deleteKeyboardAssist(
        assist: createAssist(type: 0, key: 'k1'),
        assistList: [createAssist(type: 1, key: 'k2')],
      );

      final all = await dao.all;
      expect(all.length, equals(1));
      expect(all[0].key, equals('k3'));
    });

    test('delete non-existent assist does not affect other records', () async {
      await dao.insertKeyboardAssist(
        assist: createAssist(type: 0, key: 'k1', value: 'v1', serialNo: 1),
      );

      await dao.deleteKeyboardAssist(
        assist: createAssist(type: 99, key: 'nonexistent'),
      );

      final all = await dao.all;
      expect(all.length, equals(1));
    });

    test('delete with null assist and null assistList does nothing', () async {
      await dao.insertKeyboardAssist(
        assist: createAssist(type: 0, key: 'k1', value: 'v1', serialNo: 1),
      );
      await dao.deleteKeyboardAssist();
      expect((await dao.all).length, equals(1));
    });
  });
}
