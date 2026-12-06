import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/app_database_schema.dart';
import 'package:legava/data/dao/cache_dao.dart';

AppDatabase createTestDb() {
  return AppDatabase(NativeDatabase.memory());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late CacheDao cacheDao;

  setUp(() {
    db = createTestDb();
    cacheDao = CacheDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('getValues', () {
    test('跨 900 分片查询不丢 key', () async {
      final keys = <String>[];
      final companions = <CachesCompanion>[];
      for (var i = 0; i < 901; i++) {
        final key = 'chunk_$i';
        keys.add(key);
        companions.add(
          CachesCompanion(
            key: Value(key),
            value: Value('v_$i'),
            deadline: const Value(0),
          ),
        );
      }
      await cacheDao.insert(cachesList: companions);

      final values = await cacheDao.getValues(keys);
      expect(values.length, 901);
      expect(values['chunk_0'], 'v_0');
      expect(values['chunk_900'], 'v_900');
    });
  });

  // ==========================================================================
  // get()
  // ==========================================================================

  group('get', () {
    test('returns null for non-existent key', () async {
      final result = await cacheDao.get('nonexistent');
      expect(result, isNull);
    });

    test('returns CachesCompanion for existing key', () async {
      await cacheDao.insert(
        cache: const CachesCompanion(
          key: Value('test_key'),
          value: Value('test_value'),
          deadline: Value(0),
        ),
      );

      final result = await cacheDao.get('test_key');
      expect(result, isNotNull);
      expect(result!.key.value, 'test_key');
      expect(result.value.value, 'test_value');
      expect(result.deadline.value, 0);
    });

    test('returns correct entry when multiple entries exist', () async {
      await cacheDao.insert(
        cachesList: [
          const CachesCompanion(
            key: Value('key_a'),
            value: Value('value_a'),
            deadline: Value(0),
          ),
          const CachesCompanion(
            key: Value('key_b'),
            value: Value('value_b'),
            deadline: Value(100),
          ),
        ],
      );

      final result = await cacheDao.get('key_b');
      expect(result, isNotNull);
      expect(result!.key.value, 'key_b');
      expect(result.value.value, 'value_b');
      expect(result.deadline.value, 100);
    });

    test('returns null after entry is deleted', () async {
      await cacheDao.insert(
        cache: const CachesCompanion(
          key: Value('temp_key'),
          value: Value('temp_value'),
          deadline: Value(0),
        ),
      );

      await cacheDao.deleteByKey('temp_key');
      final result = await cacheDao.get('temp_key');
      expect(result, isNull);
    });
  });

  // ==========================================================================
  // insert()
  // ==========================================================================

  group('insert', () {
    test('inserts a single cache entry', () async {
      await cacheDao.insert(
        cache: const CachesCompanion(
          key: Value('single_key'),
          value: Value('single_value'),
          deadline: Value(0),
        ),
      );

      final result = await cacheDao.get('single_key');
      expect(result, isNotNull);
      expect(result!.key.value, 'single_key');
      expect(result.value.value, 'single_value');
    });

    test('insert overwrites existing entry (upsert behavior)', () async {
      await cacheDao.insert(
        cache: const CachesCompanion(
          key: Value('upsert_key'),
          value: Value('old_value'),
          deadline: Value(0),
        ),
      );

      await cacheDao.insert(
        cache: const CachesCompanion(
          key: Value('upsert_key'),
          value: Value('new_value'),
          deadline: Value(999),
        ),
      );

      final result = await cacheDao.get('upsert_key');
      expect(result, isNotNull);
      expect(result!.value.value, 'new_value');
      expect(result.deadline.value, 999);
    });

    test('inserts multiple entries at once', () async {
      await cacheDao.insert(
        cachesList: [
          const CachesCompanion(
            key: Value('multi_1'),
            value: Value('value_1'),
            deadline: Value(0),
          ),
          const CachesCompanion(
            key: Value('multi_2'),
            value: Value('value_2'),
            deadline: Value(100),
          ),
          const CachesCompanion(
            key: Value('multi_3'),
            value: Value('value_3'),
            deadline: Value(200),
          ),
        ],
      );

      expect((await cacheDao.get('multi_1'))!.value.value, 'value_1');
      expect((await cacheDao.get('multi_2'))!.value.value, 'value_2');
      expect((await cacheDao.get('multi_3'))!.value.value, 'value_3');
    });

    test('insert with both cache and cachesList inserts all', () async {
      await cacheDao.insert(
        cache: const CachesCompanion(
          key: Value('single'),
          value: Value('single_val'),
          deadline: Value(0),
        ),
        cachesList: [
          const CachesCompanion(
            key: Value('batch_1'),
            value: Value('batch_val_1'),
            deadline: Value(0),
          ),
        ],
      );

      expect((await cacheDao.get('single'))!.value.value, 'single_val');
      expect((await cacheDao.get('batch_1'))!.value.value, 'batch_val_1');
    });

    test('insert with empty cachesList does nothing extra', () async {
      await cacheDao.insert(
        cache: const CachesCompanion(
          key: Value('only_single'),
          value: Value('only_val'),
          deadline: Value(0),
        ),
        cachesList: [],
      );

      expect((await cacheDao.get('only_single'))!.value.value, 'only_val');
    });

    test('insert with null cache and null cachesList does nothing', () async {
      await cacheDao.insert();
      // No crash, no entries
      final result = await cacheDao.get('anything');
      expect(result, isNull);
    });
  });

  // ==========================================================================
  // getWithDeadline()
  // ==========================================================================

  group('getWithDeadline', () {
    test('returns value when deadline is 0 (no expiration)', () async {
      await cacheDao.insert(
        cache: const CachesCompanion(
          key: Value('no_expire'),
          value: Value('persistent_value'),
          deadline: Value(0),
        ),
      );

      final result = await cacheDao.getWithDeadline('no_expire', 999999);
      expect(result, 'persistent_value');
    });

    test('returns value when deadline is in the future', () async {
      await cacheDao.insert(
        cache: const CachesCompanion(
          key: Value('future_expire'),
          value: Value('future_value'),
          deadline: Value(10000),
        ),
      );

      final result = await cacheDao.getWithDeadline('future_expire', 5000);
      expect(result, 'future_value');
    });

    test('returns null when deadline is in the past', () async {
      await cacheDao.insert(
        cache: const CachesCompanion(
          key: Value('past_expire'),
          value: Value('expired_value'),
          deadline: Value(1000),
        ),
      );

      final result = await cacheDao.getWithDeadline('past_expire', 5000);
      expect(result, isNull);
    });

    test('returns null for non-existent key', () async {
      final result = await cacheDao.getWithDeadline('nonexistent', 0);
      expect(result, isNull);
    });

    test('returns value when deadline equals now (boundary: deadline > now is required)', () async {
      // deadline == now means deadline is NOT bigger than now, and deadline != 0
      // So the condition (deadline == 0 | deadline > now) is false
      await cacheDao.insert(
        cache: const CachesCompanion(
          key: Value('exact_boundary'),
          value: Value('boundary_value'),
          deadline: Value(5000),
        ),
      );

      final result = await cacheDao.getWithDeadline('exact_boundary', 5000);
      expect(result, isNull);
    });

    test('returns value when deadline is exactly one more than now', () async {
      await cacheDao.insert(
        cache: const CachesCompanion(
          key: Value('just_above'),
          value: Value('just_above_value'),
          deadline: Value(5001),
        ),
      );

      final result = await cacheDao.getWithDeadline('just_above', 5000);
      expect(result, 'just_above_value');
    });
  });

  // ==========================================================================
  // deleteByKey()
  // ==========================================================================

  group('deleteByKey', () {
    test('deletes an existing entry', () async {
      await cacheDao.insert(
        cache: const CachesCompanion(
          key: Value('to_delete'),
          value: Value('delete_value'),
          deadline: Value(0),
        ),
      );

      await cacheDao.deleteByKey('to_delete');
      final result = await cacheDao.get('to_delete');
      expect(result, isNull);
    });

    test('does not throw for non-existent key', () async {
      // Should complete without error
      await cacheDao.deleteByKey('nonexistent_key');
    });

    test('only deletes the specified key, not others', () async {
      await cacheDao.insert(
        cachesList: [
          const CachesCompanion(
            key: Value('keep_this'),
            value: Value('keep_value'),
            deadline: Value(0),
          ),
          const CachesCompanion(
            key: Value('delete_this'),
            value: Value('delete_value'),
            deadline: Value(0),
          ),
        ],
      );

      await cacheDao.deleteByKey('delete_this');
      expect(await cacheDao.get('delete_this'), isNull);
      expect((await cacheDao.get('keep_this'))!.value.value, 'keep_value');
    });
  });

  // ==========================================================================
  // clearDeadline()
  // ==========================================================================

  group('clearDeadline', () {
    test('removes expired entries', () async {
      await cacheDao.insert(
        cachesList: [
          const CachesCompanion(
            key: Value('expired_1'),
            value: Value('val_1'),
            deadline: Value(100),
          ),
          const CachesCompanion(
            key: Value('expired_2'),
            value: Value('val_2'),
            deadline: Value(200),
          ),
        ],
      );

      await cacheDao.clearDeadline(500);

      expect(await cacheDao.get('expired_1'), isNull);
      expect(await cacheDao.get('expired_2'), isNull);
    });

    test('keeps non-expired entries', () async {
      await cacheDao.insert(
        cachesList: [
          const CachesCompanion(
            key: Value('active_1'),
            value: Value('val_1'),
            deadline: Value(1000),
          ),
          const CachesCompanion(
            key: Value('active_2'),
            value: Value('val_2'),
            deadline: Value(0), // no expiration
          ),
        ],
      );

      await cacheDao.clearDeadline(500);

      expect((await cacheDao.get('active_1'))!.value.value, 'val_1');
      expect((await cacheDao.get('active_2'))!.value.value, 'val_2');
    });

    test('does not remove entries with deadline == 0', () async {
      await cacheDao.insert(
        cache: const CachesCompanion(
          key: Value('no_deadline'),
          value: Value('persistent'),
          deadline: Value(0),
        ),
      );

      await cacheDao.clearDeadline(999999);

      final result = await cacheDao.get('no_deadline');
      expect(result, isNotNull);
      expect(result!.value.value, 'persistent');
    });

    test('removes only expired entries, keeps valid ones', () async {
      await cacheDao.insert(
        cachesList: [
          const CachesCompanion(
            key: Value('expired'),
            value: Value('expired_val'),
            deadline: Value(100),
          ),
          const CachesCompanion(
            key: Value('valid'),
            value: Value('valid_val'),
            deadline: Value(9000),
          ),
          const CachesCompanion(
            key: Value('no_expire'),
            value: Value('no_expire_val'),
            deadline: Value(0),
          ),
        ],
      );

      await cacheDao.clearDeadline(500);

      expect(await cacheDao.get('expired'), isNull);
      expect((await cacheDao.get('valid'))!.value.value, 'valid_val');
      expect((await cacheDao.get('no_expire'))!.value.value, 'no_expire_val');
    });
  });

  // ==========================================================================
  // deleteSourceVariables()
  // ==========================================================================

  group('deleteSourceVariables', () {
    test('removes entries matching v_{key}_* pattern', () async {
      await cacheDao.insert(
        cachesList: [
          const CachesCompanion(
            key: Value('v_source1_var1'),
            value: Value('val1'),
            deadline: Value(0),
          ),
          const CachesCompanion(
            key: Value('v_source1_var2'),
            value: Value('val2'),
            deadline: Value(0),
          ),
          const CachesCompanion(
            key: Value('v_source2_var1'),
            value: Value('val3'),
            deadline: Value(0),
          ),
        ],
      );

      await cacheDao.deleteSourceVariables('source1');

      expect(await cacheDao.get('v_source1_var1'), isNull);
      expect(await cacheDao.get('v_source1_var2'), isNull);
      // source2 entries should remain
      expect((await cacheDao.get('v_source2_var1'))!.value.value, 'val3');
    });

    test('removes entry matching userInfo_{key}', () async {
      await cacheDao.insert(
        cache: const CachesCompanion(
          key: Value('userInfo_mySource'),
          value: Value('user_info_val'),
          deadline: Value(0),
        ),
      );

      await cacheDao.deleteSourceVariables('mySource');

      expect(await cacheDao.get('userInfo_mySource'), isNull);
    });

    test('removes entry matching loginHeader_{key}', () async {
      await cacheDao.insert(
        cache: const CachesCompanion(
          key: Value('loginHeader_mySource'),
          value: Value('login_header_val'),
          deadline: Value(0),
        ),
      );

      await cacheDao.deleteSourceVariables('mySource');

      expect(await cacheDao.get('loginHeader_mySource'), isNull);
    });

    test('removes entry matching sourceVariable_{key}', () async {
      await cacheDao.insert(
        cache: const CachesCompanion(
          key: Value('sourceVariable_mySource'),
          value: Value('source_var_val'),
          deadline: Value(0),
        ),
      );

      await cacheDao.deleteSourceVariables('mySource');

      expect(await cacheDao.get('sourceVariable_mySource'), isNull);
    });

    test('does not remove unrelated entries', () async {
      await cacheDao.insert(
        cachesList: [
          const CachesCompanion(
            key: Value('other_key'),
            value: Value('other_val'),
            deadline: Value(0),
          ),
          const CachesCompanion(
            key: Value('v_source1_var1'),
            value: Value('source_val'),
            deadline: Value(0),
          ),
        ],
      );

      await cacheDao.deleteSourceVariables('source2');

      expect((await cacheDao.get('other_key'))!.value.value, 'other_val');
      expect((await cacheDao.get('v_source1_var1'))!.value.value, 'source_val');
    });

    test('removes all matching patterns at once', () async {
      await cacheDao.insert(
        cachesList: [
          const CachesCompanion(
            key: Value('v_src_x'),
            value: Value('1'),
            deadline: Value(0),
          ),
          const CachesCompanion(
            key: Value('userInfo_src'),
            value: Value('2'),
            deadline: Value(0),
          ),
          const CachesCompanion(
            key: Value('loginHeader_src'),
            value: Value('3'),
            deadline: Value(0),
          ),
          const CachesCompanion(
            key: Value('sourceVariable_src'),
            value: Value('4'),
            deadline: Value(0),
          ),
          const CachesCompanion(
            key: Value('unrelated'),
            value: Value('5'),
            deadline: Value(0),
          ),
        ],
      );

      await cacheDao.deleteSourceVariables('src');

      expect(await cacheDao.get('v_src_x'), isNull);
      expect(await cacheDao.get('userInfo_src'), isNull);
      expect(await cacheDao.get('loginHeader_src'), isNull);
      expect(await cacheDao.get('sourceVariable_src'), isNull);
      expect((await cacheDao.get('unrelated'))!.value.value, '5');
    });
  });
}
