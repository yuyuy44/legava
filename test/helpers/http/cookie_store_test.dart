import 'package:flutter_test/flutter_test.dart';
import 'package:legado_flutter/helpers/http/cookie_store.dart';

void main() {
  late CookieStore cookieStore;

  setUp(() {
    // CookieStore is a singleton; clear state before each test
    cookieStore = CookieStore();
    cookieStore.clear();
  });

  // =========================================================================
  // cookieToMap
  // =========================================================================
  group('cookieToMap', () {
    test('returns empty map for empty string', () {
      final result = cookieStore.cookieToMap('');
      expect(result, isEmpty);
    });

    test('parses single key-value pair', () {
      final result = cookieStore.cookieToMap('key1=val1');
      expect(result, {'key1': 'val1'});
    });

    test('parses multiple key-value pairs', () {
      final result = cookieStore.cookieToMap('key1=val1; key2=val2; key3=val3');
      expect(result, {'key1': 'val1', 'key2': 'val2', 'key3': 'val3'});
    });

    test('handles trailing semicolon', () {
      final result = cookieStore.cookieToMap('key1=val1;');
      expect(result, {'key1': 'val1'});
    });

    test('handles multiple trailing semicolons', () {
      final result = cookieStore.cookieToMap('key1=val1;;');
      expect(result, {'key1': 'val1'});
    });

    test('handles empty value (key=) - skipped because value is empty', () {
      // The implementation checks `value.isNotEmpty || value == 'null'`
      // An empty string is not "null" and is not isNotEmpty, so it's skipped
      final result = cookieStore.cookieToMap('key1=');
      expect(result, isEmpty);
    });

    test('handles value with equals sign (only first = splits)', () {
      // split('=').take(2) means "key=val=ue" -> ["key", "val"]
      final result = cookieStore.cookieToMap('key1=val=ue');
      expect(result, {'key1': 'val'});
    });

    test('handles value "null" as a valid value', () {
      final result = cookieStore.cookieToMap('key1=null');
      expect(result, {'key1': 'null'});
    });

    test('skips pair without equals sign', () {
      final result = cookieStore.cookieToMap('justakey');
      expect(result, isEmpty);
    });

    test('skips pair with empty key (=val)', () {
      // "=val" -> split('=') gives ["", "val"], take(2) gives ["", "val"]
      // .where((s) => s.isNotEmpty) filters out "", leaving ["val"] (length 1)
      // pairs.length <= 1, so it's skipped
      final result = cookieStore.cookieToMap('=val');
      expect(result, isEmpty);
    });

    test('trims whitespace around keys and values', () {
      final result = cookieStore.cookieToMap(' key1 = val1 ; key2 = val2 ');
      expect(result, {'key1': 'val1', 'key2': 'val2'});
    });

    test('handles semicolons with spaces', () {
      final result = cookieStore.cookieToMap('key1=val1; ; key2=val2');
      expect(result, {'key1': 'val1', 'key2': 'val2'});
    });

    test('later values overwrite earlier ones for same key', () {
      final result = cookieStore.cookieToMap('key1=val1; key1=val2');
      expect(result['key1'], 'val2');
    });

    test('handles complex cookie string with multiple pairs', () {
      final result = cookieStore.cookieToMap(
        'session=abc123; token=xyz789; lang=en',
      );
      expect(result, {
        'session': 'abc123',
        'token': 'xyz789',
        'lang': 'en',
      });
    });
  });

  // =========================================================================
  // mapToCookie
  // =========================================================================
  group('mapToCookie', () {
    test('returns null for null map', () {
      final result = cookieStore.mapToCookie(null);
      expect(result, isNull);
    });

    test('returns null for empty map', () {
      final result = cookieStore.mapToCookie({});
      expect(result, isNull);
    });

    test('converts single entry map', () {
      final result = cookieStore.mapToCookie({'key1': 'val1'});
      expect(result, 'key1=val1');
    });

    test('converts multiple entry map', () {
      final result = cookieStore.mapToCookie({'key1': 'val1', 'key2': 'val2'});
      // The output format is "key1=val1; key2=val2" (order depends on map iteration)
      expect(result, isNotNull);
      expect(result!.contains('key1=val1'), isTrue);
      expect(result.contains('key2=val2'), isTrue);
      expect(result.contains('; '), isTrue);
    });

    test('handles value with equals sign in value', () {
      final result = cookieStore.mapToCookie({'key1': 'val=ue'});
      expect(result, 'key1=val=ue');
    });

    test('handles value "null"', () {
      final result = cookieStore.mapToCookie({'key1': 'null'});
      expect(result, 'key1=null');
    });

    test('handles empty string value', () {
      final result = cookieStore.mapToCookie({'key1': ''});
      expect(result, 'key1=');
    });
  });

  // =========================================================================
  // Round-trip: cookieToMap -> mapToCookie
  // =========================================================================
  group('round-trip cookieToMap then mapToCookie', () {
    test('preserves data for simple cookie', () {
      const original = 'key1=val1; key2=val2';
      final map = cookieStore.cookieToMap(original);
      final result = cookieStore.mapToCookie(map);
      expect(result, isNotNull);
      // Parse the result back and compare maps
      final resultMap = cookieStore.cookieToMap(result!);
      expect(resultMap, map);
    });

    test('preserves data for single pair', () {
      const original = 'session=abc123';
      final map = cookieStore.cookieToMap(original);
      final result = cookieStore.mapToCookie(map);
      expect(result, 'session=abc123');
    });

    test('preserves data for three pairs', () {
      const original = 'a=1; b=2; c=3';
      final map = cookieStore.cookieToMap(original);
      final result = cookieStore.mapToCookie(map);
      expect(result, isNotNull);
      final resultMap = cookieStore.cookieToMap(result!);
      expect(resultMap, {'a': '1', 'b': '2', 'c': '3'});
    });
  });

  // =========================================================================
  // setCookie / getCookie
  // =========================================================================
  group('setCookie and getCookie', () {
    test('setCookie stores cookie that can be retrieved with getCookie', () {
      cookieStore.setCookie('https://www.example.com', 'key1=val1');
      final result = cookieStore.getCookie('https://www.example.com');
      expect(result, 'key1=val1');
    });

    test('setCookie with empty key does nothing', () {
      cookieStore.setCookie('', 'key1=val1');
      expect(cookieStore.size, 0);
    });

    test('setCookie with empty cookie stores empty value', () {
      // 对齐原项目：setCookie 不检查 cookie 是否为空，原项目 cookie?:"" 也会存储空字符串
      cookieStore.setCookie('https://www.example.com', '');
      expect(cookieStore.size, 1);
    });

    test('getCookie returns empty string for non-existent key', () {
      // 对齐原项目：getCookie 返回 String，无 cookie 时返回 ""（非 null）
      final result = cookieStore.getCookie('https://www.example.com');
      expect(result, '');
    });

    test('setCookie overwrites existing cookie for same domain', () {
      cookieStore.setCookie('https://www.example.com', 'key1=val1');
      cookieStore.setCookie('https://www.example.com', 'key2=val2');
      final result = cookieStore.getCookie('https://www.example.com');
      expect(result, 'key2=val2');
    });

    test('setCookie uses subdomain - different subdomain same domain', () {
      // www.example.com and api.example.com both resolve to example.com
      cookieStore.setCookie('https://www.example.com', 'key1=val1');
      final result = cookieStore.getCookie('https://api.example.com');
      // Both resolve to example.com via getSubDomain
      expect(result, 'key1=val1');
    });

    test('setCookie with different domains stores separately', () {
      cookieStore.setCookie('https://www.example.com', 'key1=val1');
      cookieStore.setCookie('https://www.other.org', 'key2=val2');
      expect(cookieStore.size, 2);
    });

    test('getCookie with non-URL key returns the key itself via getSubDomain', () {
      // If key is not a valid URL, getSubDomain returns it as-is
      cookieStore.setCookie('mykey', 'key1=val1');
      final result = cookieStore.getCookie('mykey');
      expect(result, 'key1=val1');
    });
  });

  // =========================================================================
  // replaceCookie
  // =========================================================================
  group('replaceCookie', () {
    test('replaces cookie when old does not exist', () {
      cookieStore.replaceCookie('https://www.example.com', 'key1=val1');
      final result = cookieStore.getCookie('https://www.example.com');
      expect(result, 'key1=val1');
    });

    test('merges new cookie with existing old cookie', () {
      cookieStore.setCookie('https://www.example.com', 'key1=val1');
      cookieStore.replaceCookie('https://www.example.com', 'key2=val2');
      final result = cookieStore.getCookie('https://www.example.com');
      expect(result, isNotNull);
      final map = cookieStore.cookieToMap(result!);
      expect(map, {'key1': 'val1', 'key2': 'val2'});
    });

    test('new cookie value overwrites old key with same name', () {
      cookieStore.setCookie('https://www.example.com', 'key1=old');
      cookieStore.replaceCookie('https://www.example.com', 'key1=new');
      final result = cookieStore.getCookie('https://www.example.com');
      final map = cookieStore.cookieToMap(result!);
      expect(map['key1'], 'new');
    });

    test('replaceCookie with empty key does nothing', () {
      cookieStore.replaceCookie('', 'key1=val1');
      expect(cookieStore.size, 0);
    });

    test('replaceCookie with empty cookie does nothing', () {
      cookieStore.replaceCookie('https://www.example.com', '');
      expect(cookieStore.size, 0);
    });

    test('merge preserves all old keys and adds new ones', () {
      cookieStore.setCookie('https://www.example.com', 'a=1; b=2');
      cookieStore.replaceCookie('https://www.example.com', 'c=3');
      final result = cookieStore.getCookie('https://www.example.com');
      final map = cookieStore.cookieToMap(result!);
      expect(map, {'a': '1', 'b': '2', 'c': '3'});
    });
  });

  // =========================================================================
  // removeCookie
  // =========================================================================
  group('removeCookie', () {
    test('removes cookie from memory', () {
      cookieStore.setCookie('https://www.example.com', 'key1=val1');
      expect(cookieStore.hasCookie('https://www.example.com'), isTrue);
      cookieStore.removeCookie('https://www.example.com');
      expect(cookieStore.hasCookie('https://www.example.com'), isFalse);
    });

    test('getCookie returns empty string after removal', () {
      // 对齐原项目：removeCookie 清除缓存和内存，getCookie 返回 ""（非 null）
      cookieStore.setCookie('https://www.example.com', 'key1=val1');
      cookieStore.removeCookie('https://www.example.com');
      expect(cookieStore.getCookie('https://www.example.com'), '');
    });

    test('removing non-existent cookie does not throw', () {
      expect(() => cookieStore.removeCookie('https://www.example.com'), returnsNormally);
    });

    test('removing one cookie does not affect others', () {
      cookieStore.setCookie('https://www.example.com', 'key1=val1');
      cookieStore.setCookie('https://www.other.org', 'key2=val2');
      cookieStore.removeCookie('https://www.example.com');
      expect(cookieStore.getCookie('https://www.other.org'), 'key2=val2');
      expect(cookieStore.size, 1);
    });
  });

  // =========================================================================
  // clear
  // =========================================================================
  group('clear', () {
    test('clears all cookies', () {
      cookieStore.setCookie('https://www.example.com', 'key1=val1');
      cookieStore.setCookie('https://www.other.org', 'key2=val2');
      cookieStore.clear();
      expect(cookieStore.size, 0);
    });

    test('getCookie returns cookie after clear (cache not cleared)', () {
      // 对齐原项目：clear() 仅清空数据库，不清空 CacheManager 内存缓存
      // 所以 getCookie 仍可从缓存中读取到 cookie
      cookieStore.setCookie('https://www.example.com', 'key1=val1');
      cookieStore.clear();
      expect(cookieStore.getCookie('https://www.example.com'), 'key1=val1');
    });

    test('hasCookie returns false after clear', () {
      cookieStore.setCookie('https://www.example.com', 'key1=val1');
      cookieStore.clear();
      expect(cookieStore.hasCookie('https://www.example.com'), isFalse);
    });

    test('clear on empty store does not throw', () {
      expect(() => cookieStore.clear(), returnsNormally);
    });

    test('can set cookies again after clear', () {
      cookieStore.setCookie('https://www.example.com', 'key1=val1');
      cookieStore.clear();
      cookieStore.setCookie('https://www.example.com', 'key2=val2');
      expect(cookieStore.getCookie('https://www.example.com'), 'key2=val2');
    });
  });

  // =========================================================================
  // hasCookie
  // =========================================================================
  group('hasCookie', () {
    test('returns false when cookie does not exist', () {
      expect(cookieStore.hasCookie('https://www.example.com'), isFalse);
    });

    test('returns true after setting cookie', () {
      cookieStore.setCookie('https://www.example.com', 'key1=val1');
      expect(cookieStore.hasCookie('https://www.example.com'), isTrue);
    });

    test('returns false after removing cookie', () {
      cookieStore.setCookie('https://www.example.com', 'key1=val1');
      cookieStore.removeCookie('https://www.example.com');
      expect(cookieStore.hasCookie('https://www.example.com'), isFalse);
    });

    test('returns true for different subdomain of same domain', () {
      cookieStore.setCookie('https://www.example.com', 'key1=val1');
      // Both resolve to example.com
      expect(cookieStore.hasCookie('https://api.example.com'), isTrue);
    });
  });

  // =========================================================================
  // size
  // =========================================================================
  group('size', () {
    test('returns 0 for empty store', () {
      expect(cookieStore.size, 0);
    });

    test('returns 1 after adding one cookie', () {
      cookieStore.setCookie('https://www.example.com', 'key1=val1');
      expect(cookieStore.size, 1);
    });

    test('returns 2 after adding two different domain cookies', () {
      cookieStore.setCookie('https://www.example.com', 'key1=val1');
      cookieStore.setCookie('https://www.other.org', 'key2=val2');
      expect(cookieStore.size, 2);
    });

    test('does not increase when overwriting same domain', () {
      cookieStore.setCookie('https://www.example.com', 'key1=val1');
      cookieStore.setCookie('https://www.example.com', 'key2=val2');
      expect(cookieStore.size, 1);
    });

    test('decreases after removal', () {
      cookieStore.setCookie('https://www.example.com', 'key1=val1');
      cookieStore.setCookie('https://www.other.org', 'key2=val2');
      cookieStore.removeCookie('https://www.example.com');
      expect(cookieStore.size, 1);
    });

    test('returns 0 after clear', () {
      cookieStore.setCookie('https://www.example.com', 'key1=val1');
      cookieStore.clear();
      expect(cookieStore.size, 0);
    });
  });

  // =========================================================================
  // getAllCookies
  // =========================================================================
  group('getAllCookies', () {
    test('returns empty map for empty store', () {
      expect(cookieStore.getAllCookies(), isEmpty);
    });

    test('returns unmodifiable map', () {
      cookieStore.setCookie('https://www.example.com', 'key1=val1');
      final all = cookieStore.getAllCookies();
      expect(() => (all as Map)['new'] = 'val', throwsA(anything));
    });

    test('returns all stored cookies', () {
      cookieStore.setCookie('https://www.example.com', 'key1=val1');
      cookieStore.setCookie('https://www.other.org', 'key2=val2');
      final all = cookieStore.getAllCookies();
      expect(all.length, 2);
    });
  });

  // =========================================================================
  // cleanExpiredCookies
  // =========================================================================
  group('cleanExpiredCookies', () {
    test('does not remove fresh cookies', () {
      cookieStore.setCookie('https://www.example.com', 'key1=val1');
      cookieStore.cleanExpiredCookies(maxAge: 86400000);
      expect(cookieStore.hasCookie('https://www.example.com'), isTrue);
    });

    test('removes expired cookies with negative maxAge', () {
      cookieStore.setCookie('https://www.example.com', 'key1=val1');
      // maxAge=-1 means now - timestamp > -1, which is always true
      cookieStore.cleanExpiredCookies(maxAge: -1);
      expect(cookieStore.hasCookie('https://www.example.com'), isFalse);
    });

    test('removes all cookies with maxAge -1', () {
      cookieStore.setCookie('https://www.example.com', 'key1=val1');
      cookieStore.setCookie('https://www.other.org', 'key2=val2');
      cookieStore.cleanExpiredCookies(maxAge: -1);
      expect(cookieStore.size, 0);
    });

    test('keeps cookies within maxAge', () {
      cookieStore.setCookie('https://www.example.com', 'key1=val1');
      // Use a large maxAge so the cookie is not expired
      cookieStore.cleanExpiredCookies(maxAge: 999999999);
      expect(cookieStore.hasCookie('https://www.example.com'), isTrue);
    });

    test('only removes expired cookies, keeps fresh ones', () {
      cookieStore.setCookie('https://www.example.com', 'key1=val1');
      cookieStore.setCookie('https://www.other.org', 'key2=val2');
      // Both are fresh, use default maxAge (86400000ms = 24h) so both are kept
      cookieStore.cleanExpiredCookies();
      expect(cookieStore.size, 2);
    });

    test('cleanExpiredCookies on empty store does not throw', () {
      expect(
        () => cookieStore.cleanExpiredCookies(),
        returnsNormally,
      );
    });
  });
}
