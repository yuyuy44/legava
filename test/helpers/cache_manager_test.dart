import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/helpers/cache_manager.dart';

/// Mock JS bridge that stores values in a map, simulating real bridge behavior.
class _MockJsBridge {
  final Map<String, dynamic> storage = {};

  dynamic call(String method, List<dynamic> args) {
    switch (method) {
      case 'cachePut':
        storage[args[0] as String] = args[1];
        return null;
      case 'cacheGet':
        final value = storage[args[0] as String];
        return value is String ? value : '';
      case 'cacheDelete':
        storage.remove(args[0] as String);
        return null;
      case 'cachePutFile':
        storage['file_${args[0]}'] = args[1];
        return null;
      case 'cacheGetFile':
        return storage['file_${args[0]}'];
      default:
        return null;
    }
  }
}

/// Mock JS bridge that throws on every call, for testing error fallback.
class _ThrowingJsBridge {
  dynamic call(String method, List<dynamic> args) {
    throw Exception('Bridge error');
  }
}

void main() {
  // Track keys used in tests so we can clean up the global memory cache.
  final usedKeys = <String>{};

  /// Fill the QueryTTF cache with 4 dummy entries to evict any stale data
  /// from previous tests.  The cache max size is 4, so this guarantees a
  /// known starting state.
  void resetQueryTTFCache() {
    for (var i = 0; i < 4; i++) {
      appCachePut('__test_reset_$i', '__dummy_$i');
    }
  }

  tearDown(() {
    for (final key in usedKeys.toList()) {
      cacheDeleteMemory(key);
    }
    usedKeys.clear();
  });

  // =========================================================================
  // Memory cache: cachePutMemory / cacheGetFromMemory
  // =========================================================================
  group('cachePutMemory / cacheGetFromMemory', () {
    test('basic set and get with string value', () {
      const key = 'mem_str_key';
      usedKeys.add(key);
      cachePutMemory(key, 'hello');
      expect(cacheGetFromMemory(key), 'hello');
    });

    test('basic set and get with int value', () {
      const key = 'mem_int_key';
      usedKeys.add(key);
      cachePutMemory(key, 42);
      expect(cacheGetFromMemory(key), 42);
    });

    test('basic set and get with list value', () {
      const key = 'mem_list_key';
      usedKeys.add(key);
      cachePutMemory(key, [1, 2, 3]);
      expect(cacheGetFromMemory(key), [1, 2, 3]);
    });

    test('basic set and get with map value', () {
      const key = 'mem_map_key';
      usedKeys.add(key);
      cachePutMemory(key, {'a': 1, 'b': 2});
      expect(cacheGetFromMemory(key), {'a': 1, 'b': 2});
    });

    test('basic set and get with bool value', () {
      const key = 'mem_bool_key';
      usedKeys.add(key);
      cachePutMemory(key, true);
      expect(cacheGetFromMemory(key), true);
    });

    test('overwrites existing value', () {
      const key = 'mem_overwrite_key';
      usedKeys.add(key);
      cachePutMemory(key, 'first');
      cachePutMemory(key, 'second');
      expect(cacheGetFromMemory(key), 'second');
    });

    test('returns null for non-existent key', () {
      expect(cacheGetFromMemory('non_existent_key_xyz'), isNull);
    });
  });

  // =========================================================================
  // Memory cache: cacheDeleteMemory
  // =========================================================================
  group('cacheDeleteMemory', () {
    test('removes entry', () {
      const key = 'mem_del_key';
      usedKeys.add(key);
      cachePutMemory(key, 'value');
      expect(cacheGetFromMemory(key), 'value');
      cacheDeleteMemory(key);
      expect(cacheGetFromMemory(key), isNull);
    });

    test('for non-existent key does not throw', () {
      expect(() => cacheDeleteMemory('non_existent_key_abc'), returnsNormally);
    });
  });

  // =========================================================================
  // QueryTTF cache: appCachePut / appCacheGetQueryTTF
  // =========================================================================
  group('appCachePut / appCacheGetQueryTTF', () {
    setUp(() {
      resetQueryTTFCache();
    });

    test('basic set and get', () {
      appCachePut('query1', 'result1');
      expect(appCacheGetQueryTTF('query1'), 'result1');
    });

    test('returns null for non-existent key', () {
      expect(appCacheGetQueryTTF('non_existent_query'), isNull);
    });

    test('evicts oldest when exceeding max size (4)', () {
      // After setUp the cache has 4 dummy entries.
      // Add 4 real entries, each evicting one dummy.
      appCachePut('q1', 'v1');
      appCachePut('q2', 'v2');
      appCachePut('q3', 'v3');
      appCachePut('q4', 'v4');
      // Now cache has q1..q4. Adding q5 evicts q1 (oldest).
      appCachePut('q5', 'v5');
      expect(appCacheGetQueryTTF('q1'), isNull);
      expect(appCacheGetQueryTTF('q2'), 'v2');
      expect(appCacheGetQueryTTF('q3'), 'v3');
      expect(appCacheGetQueryTTF('q4'), 'v4');
      expect(appCacheGetQueryTTF('q5'), 'v5');
    });

    test('overwrites existing value without eviction', () {
      // Add two entries (evicting two dummies), leaving 4 entries total.
      appCachePut('ow1', 'original');
      appCachePut('ow2', 'keep');
      // Overwrite ow1 — cache is at capacity so the oldest dummy is evicted,
      // but ow2 must still be present and ow1 updated.
      appCachePut('ow1', 'updated');
      expect(appCacheGetQueryTTF('ow1'), 'updated');
      expect(appCacheGetQueryTTF('ow2'), 'keep');
    });

    test('evicts in FIFO order across multiple insertions', () {
      // Fill with 4 real entries (evicting all dummies).
      appCachePut('f1', 'v1');
      appCachePut('f2', 'v2');
      appCachePut('f3', 'v3');
      appCachePut('f4', 'v4');
      // Add two more — should evict f1 and f2.
      appCachePut('f5', 'v5');
      appCachePut('f6', 'v6');
      expect(appCacheGetQueryTTF('f1'), isNull);
      expect(appCacheGetQueryTTF('f2'), isNull);
      expect(appCacheGetQueryTTF('f3'), 'v3');
      expect(appCacheGetQueryTTF('f4'), 'v4');
      expect(appCacheGetQueryTTF('f5'), 'v5');
      expect(appCacheGetQueryTTF('f6'), 'v6');
    });

    test('stores different value types', () {
      appCachePut('int_query', 42);
      expect(appCacheGetQueryTTF('int_query'), 42);
      appCachePut('list_query', [1, 2]);
      expect(appCacheGetQueryTTF('list_query'), [1, 2]);
      appCachePut('map_query', {'k': 'v'});
      expect(appCacheGetQueryTTF('map_query'), {'k': 'v'});
    });
  });

  // =========================================================================
  // CacheManager class — no JS bridge
  // =========================================================================
  group('CacheManager (no JS bridge)', () {
    test('put without JS bridge saves to memory', () {
      final manager = CacheManager();
      const key = 'cm_put_key';
      usedKeys.add(key);
      manager.put(key, 'test_value');
      expect(cacheGetFromMemory(key), 'test_value');
    });

    // 对齐原项目 CacheManager.kt L82-88: get() 返回 String?,
    // 未找到时返回 null(原项目 appDb.cacheDao.get(key) 同步查询数据库)
    test('get without JS bridge returns null when not found', () {
      final manager = CacheManager();
      expect(manager.get('any_key'), isNull);
    });

    test('getInt returns null when not found', () {
      final manager = CacheManager();
      expect(manager.getInt('any_key'), isNull);
    });

    test('getLong returns null when not found', () {
      final manager = CacheManager();
      expect(manager.getLong('any_key'), isNull);
    });

    test('getDouble returns null when not found', () {
      final manager = CacheManager();
      expect(manager.getDouble('any_key'), isNull);
    });

    test('getFloat returns null when not found', () {
      final manager = CacheManager();
      expect(manager.getFloat('any_key'), isNull);
    });

    test('delete removes from memory', () {
      final manager = CacheManager();
      const key = 'cm_del_key';
      usedKeys.add(key);
      manager.put(key, 'value');
      expect(cacheGetFromMemory(key), 'value');
      manager.delete(key);
      expect(cacheGetFromMemory(key), isNull);
    });

    test('putMemory delegates to cachePutMemory', () {
      final manager = CacheManager();
      const key = 'cm_putmem_key';
      usedKeys.add(key);
      manager.putMemory(key, 'mem_value');
      expect(cacheGetFromMemory(key), 'mem_value');
    });

    test('getFromMemory delegates to cacheGetFromMemory', () {
      final manager = CacheManager();
      const key = 'cm_getmem_key';
      usedKeys.add(key);
      cachePutMemory(key, 'direct_value');
      expect(manager.getFromMemory(key), 'direct_value');
    });

    test('deleteMemory delegates to cacheDeleteMemory', () {
      final manager = CacheManager();
      const key = 'cm_delmem_key';
      usedKeys.add(key);
      cachePutMemory(key, 'value');
      manager.deleteMemory(key);
      expect(cacheGetFromMemory(key), isNull);
    });
  });

  // =========================================================================
  // CacheManager class — with JS bridge
  // =========================================================================
  group('CacheManager (with JS bridge)', () {
    test('setJsBridge stores the bridge instance', () {
      final manager = CacheManager();
      final bridge = _MockJsBridge();
      manager.setJsBridge(bridge);
      // Verify the bridge is wired by calling put and checking bridge storage.
      manager.put('bridge_check', 'value');
      expect(bridge.storage['bridge_check'], isNotNull);
    });

    test('put with JS bridge calls bridge method', () {
      final manager = CacheManager();
      final bridge = _MockJsBridge();
      manager.setJsBridge(bridge);
      manager.put('bridge_key', 'bridge_value', saveTime: 60);
      expect(bridge.storage['bridge_key'], 'bridge_value');
    });

    test('put with JS bridge does not save to memory', () {
      final manager = CacheManager();
      final bridge = _MockJsBridge();
      manager.setJsBridge(bridge);
      const key = 'cm_bridge_nofallback_key';
      usedKeys.add(key);
      manager.put(key, 'only_bridge');
      // When JS bridge is set, put returns early after bridge call;
      // it does NOT fall through to cachePutMemory.
      expect(cacheGetFromMemory(key), isNull);
    });

    test('get with JS bridge returns bridge result', () {
      final manager = CacheManager();
      final bridge = _MockJsBridge();
      manager.setJsBridge(bridge);
      bridge.storage['get_test'] = 'from_bridge';
      expect(manager.get('get_test'), 'from_bridge');
    });

    test('delete with JS bridge calls bridge method', () {
      final manager = CacheManager();
      final bridge = _MockJsBridge();
      manager.setJsBridge(bridge);
      bridge.storage['del_test'] = 'value';
      manager.delete('del_test');
      expect(bridge.storage.containsKey('del_test'), isFalse);
    });

    test('getInt with JS bridge returns parsed int', () {
      final manager = CacheManager();
      final bridge = _MockJsBridge();
      manager.setJsBridge(bridge);
      bridge.storage['int_test'] = '42';
      expect(manager.getInt('int_test'), 42);
    });

    test('getLong with JS bridge returns parsed long', () {
      final manager = CacheManager();
      final bridge = _MockJsBridge();
      manager.setJsBridge(bridge);
      bridge.storage['long_test'] = '9999999999';
      expect(manager.getLong('long_test'), 9999999999);
    });

    test('getDouble with JS bridge returns parsed double', () {
      final manager = CacheManager();
      final bridge = _MockJsBridge();
      manager.setJsBridge(bridge);
      bridge.storage['double_test'] = '3.14';
      expect(manager.getDouble('double_test'), 3.14);
    });

    test('getFloat with JS bridge returns parsed float', () {
      final manager = CacheManager();
      final bridge = _MockJsBridge();
      manager.setJsBridge(bridge);
      bridge.storage['float_test'] = '2.718';
      expect(manager.getFloat('float_test'), 2.718);
    });
  });

  // =========================================================================
  // CacheManager class — JS bridge error fallback
  // =========================================================================
  group('CacheManager (JS bridge error fallback)', () {
    test('put with failing bridge falls back to memory', () {
      final manager = CacheManager();
      manager.setJsBridge(_ThrowingJsBridge());
      const key = 'cm_bridge_err_put';
      usedKeys.add(key);
      expect(() => manager.put(key, 'fallback'), returnsNormally);
      expect(cacheGetFromMemory(key), 'fallback');
    });

    // 对齐原项目 CacheManager.kt: get() 在桥接失败时
    // 回退到内存缓存,内存未命中返回 null
    test('get with failing bridge returns null when not in memory', () {
      final manager = CacheManager();
      manager.setJsBridge(_ThrowingJsBridge());
      expect(() => manager.get('any_key'), returnsNormally);
      expect(manager.get('any_key'), isNull);
    });

    test('delete with failing bridge still removes from memory', () {
      final manager = CacheManager();
      const key = 'cm_bridge_err_del';
      usedKeys.add(key);
      cachePutMemory(key, 'value');
      manager.setJsBridge(_ThrowingJsBridge());
      expect(() => manager.delete(key), returnsNormally);
      expect(cacheGetFromMemory(key), isNull);
    });
  });

  // =========================================================================
  // appCacheClearSourceVariables
  // =========================================================================
  group('appCacheClearSourceVariables', () {
    test('Clears entries starting with "v_"', () {
      cachePutMemory('v_token', 'abc123');
      cachePutMemory('v_session', 'xyz789');
      usedKeys.addAll(['v_token', 'v_session']);
      appCacheClearSourceVariables();
      expect(cacheGetFromMemory('v_token'), isNull);
      expect(cacheGetFromMemory('v_session'), isNull);
    });

    test('Clears entries starting with "userInfo_"', () {
      cachePutMemory('userInfo_name', 'John');
      cachePutMemory('userInfo_age', '30');
      usedKeys.addAll(['userInfo_name', 'userInfo_age']);
      appCacheClearSourceVariables();
      expect(cacheGetFromMemory('userInfo_name'), isNull);
      expect(cacheGetFromMemory('userInfo_age'), isNull);
    });

    test('Clears entries starting with "loginHeader_"', () {
      cachePutMemory('loginHeader_auth', 'Bearer xyz');
      cachePutMemory('loginHeader_cookie', 'session=abc');
      usedKeys.addAll(['loginHeader_auth', 'loginHeader_cookie']);
      appCacheClearSourceVariables();
      expect(cacheGetFromMemory('loginHeader_auth'), isNull);
      expect(cacheGetFromMemory('loginHeader_cookie'), isNull);
    });

    test('Clears entries starting with "sourceVariable_"', () {
      cachePutMemory('sourceVariable_book1', 'var1');
      cachePutMemory('sourceVariable_book2', 'var2');
      usedKeys.addAll(['sourceVariable_book1', 'sourceVariable_book2']);
      appCacheClearSourceVariables();
      expect(cacheGetFromMemory('sourceVariable_book1'), isNull);
      expect(cacheGetFromMemory('sourceVariable_book2'), isNull);
    });

    test('Keeps entries not matching any prefix', () {
      cachePutMemory('normal_key', 'normal_value');
      cachePutMemory('other_data', 'kept');
      cachePutMemory('v_clearable', 'gone');
      usedKeys.addAll(['normal_key', 'other_data', 'v_clearable']);
      appCacheClearSourceVariables();
      expect(cacheGetFromMemory('normal_key'), 'normal_value');
      expect(cacheGetFromMemory('other_data'), 'kept');
      expect(cacheGetFromMemory('v_clearable'), isNull);
    });

    test('Clears multiple matching entries at once', () {
      cachePutMemory('v_one', '1');
      cachePutMemory('userInfo_two', '2');
      cachePutMemory('loginHeader_three', '3');
      cachePutMemory('sourceVariable_four', '4');
      cachePutMemory('keep_me', '5');
      usedKeys.addAll([
        'v_one',
        'userInfo_two',
        'loginHeader_three',
        'sourceVariable_four',
        'keep_me',
      ]);
      appCacheClearSourceVariables();
      expect(cacheGetFromMemory('v_one'), isNull);
      expect(cacheGetFromMemory('userInfo_two'), isNull);
      expect(cacheGetFromMemory('loginHeader_three'), isNull);
      expect(cacheGetFromMemory('sourceVariable_four'), isNull);
      expect(cacheGetFromMemory('keep_me'), '5');
    });

    test('No-op when no matching entries exist', () {
      cachePutMemory('safe_key1', 'value1');
      cachePutMemory('safe_key2', 'value2');
      usedKeys.addAll(['safe_key1', 'safe_key2']);
      appCacheClearSourceVariables();
      expect(cacheGetFromMemory('safe_key1'), 'value1');
      expect(cacheGetFromMemory('safe_key2'), 'value2');
    });

    test('Does not clear entries with prefix-like but not exact match', () {
      // "v" without underscore should NOT be cleared
      cachePutMemory('v', 'keep');
      cachePutMemory('vx', 'keep');
      cachePutMemory('v_', 'gone');
      usedKeys.addAll(['v', 'vx', 'v_']);
      appCacheClearSourceVariables();
      expect(cacheGetFromMemory('v'), 'keep');
      expect(cacheGetFromMemory('vx'), 'keep');
      expect(cacheGetFromMemory('v_'), isNull);
    });
  });
}
