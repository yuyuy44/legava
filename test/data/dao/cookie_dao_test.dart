import 'package:drift/native.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_flutter/data/app_database.dart' hide isNull, isNotNull;
import 'package:legado_flutter/data/app_database_schema.dart' hide isNull, isNotNull;
import 'package:legado_flutter/data/dao/cookie_dao.dart' hide isNull, isNotNull;
import 'package:legado_flutter/data/entities/cookie.dart';

AppDatabase createTestDb() {
  return AppDatabase(NativeDatabase.memory());
}

void main() {
  late AppDatabase db;
  late CookieDao cookieDao;

  setUp(() {
    db = createTestDb();
    cookieDao = CookieDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  // =========================================================================
  // insertCookie & get
  // =========================================================================
  group('insertCookie and get', () {
    test('insert and get a cookie', () async {
      final cookie = Cookie(url: 'https://example.com', cookie: 'session=abc');
      await cookieDao.insertCookie(cookie: cookie);
      final result = await cookieDao.get('https://example.com');
      expect(result, isNotNull);
      expect(result!.url, 'https://example.com');
      expect(result.cookie, 'session=abc');
    });

    test('get returns null for non-existent url', () async {
      final result = await cookieDao.get('https://nonexistent.com');
      expect(result, isNull);
    });

    test('insert replaces existing cookie with same url', () async {
      final cookie1 = Cookie(url: 'https://example.com', cookie: 'session=old');
      await cookieDao.insertCookie(cookie: cookie1);

      final cookie2 = Cookie(url: 'https://example.com', cookie: 'session=new');
      await cookieDao.insertCookie(cookie: cookie2);

      final result = await cookieDao.get('https://example.com');
      expect(result, isNotNull);
      expect(result!.cookie, 'session=new');
    });

    test('insert multiple cookies at once via cookieList', () async {
      final cookies = [
        Cookie(url: 'https://a.com', cookie: 'a=1'),
        Cookie(url: 'https://b.com', cookie: 'b=2'),
        Cookie(url: 'https://c.com', cookie: 'c=3'),
      ];
      await cookieDao.insertCookie(cookieList: cookies);

      expect((await cookieDao.get('https://a.com'))!.cookie, 'a=1');
      expect((await cookieDao.get('https://b.com'))!.cookie, 'b=2');
      expect((await cookieDao.get('https://c.com'))!.cookie, 'c=3');
    });

    test('insert both single cookie and cookieList at the same time', () async {
      final single = Cookie(url: 'https://single.com', cookie: 's=1');
      final list = [
        Cookie(url: 'https://list1.com', cookie: 'l1=1'),
        Cookie(url: 'https://list2.com', cookie: 'l2=2'),
      ];
      await cookieDao.insertCookie(cookie: single, cookieList: list);

      expect((await cookieDao.get('https://single.com'))!.cookie, 's=1');
      expect((await cookieDao.get('https://list1.com'))!.cookie, 'l1=1');
      expect((await cookieDao.get('https://list2.com'))!.cookie, 'l2=2');
    });

    test('insert with null cookie and null cookieList does nothing', () async {
      await cookieDao.insertCookie();
      final result = await cookieDao.get('https://example.com');
      expect(result, isNull);
    });

    test('insert with empty cookieList does nothing', () async {
      await cookieDao.insertCookie(cookieList: []);
      final result = await cookieDao.get('https://example.com');
      expect(result, isNull);
    });
  });

  // =========================================================================
  // getOkHttpCookies
  // =========================================================================
  group('getOkHttpCookies', () {
    test('returns cookies where url contains pipe character', () async {
      final cookies = [
        Cookie(url: 'example.com|path1', cookie: 'ok1=val1'),
        Cookie(url: 'example.com|path2', cookie: 'ok2=val2'),
        Cookie(url: 'https://normal.com', cookie: 'normal=val'),
      ];
      await cookieDao.insertCookie(cookieList: cookies);

      final result = await cookieDao.getOkHttpCookies();
      expect(result.length, 2);
      expect(result.any((c) => c.url == 'example.com|path1'), isTrue);
      expect(result.any((c) => c.url == 'example.com|path2'), isTrue);
    });

    test('excludes normal cookies without pipe character', () async {
      final cookies = [
        Cookie(url: 'https://normal1.com', cookie: 'n1=v1'),
        Cookie(url: 'https://normal2.com', cookie: 'n2=v2'),
      ];
      await cookieDao.insertCookie(cookieList: cookies);

      final result = await cookieDao.getOkHttpCookies();
      expect(result, isEmpty);
    });

    test('returns empty list when no cookies exist', () async {
      final result = await cookieDao.getOkHttpCookies();
      expect(result, isEmpty);
    });

    test('returns only OkHttp cookies when mixed types exist', () async {
      final cookies = [
        Cookie(url: 'okhttp.com|sub', cookie: 'ok=val'),
        Cookie(url: 'https://normal.com', cookie: 'normal=val'),
        Cookie(url: 'another.com|api', cookie: 'ok2=val2'),
      ];
      await cookieDao.insertCookie(cookieList: cookies);

      final result = await cookieDao.getOkHttpCookies();
      expect(result.length, 2);
      for (final c in result) {
        expect(c.url.contains('|'), isTrue);
      }
    });
  });

  // =========================================================================
  // updateCookie
  // =========================================================================
  group('updateCookie', () {
    test('update cookie changes the value', () async {
      final cookie = Cookie(url: 'https://example.com', cookie: 'old=val');
      await cookieDao.insertCookie(cookie: cookie);

      final updated = Cookie(url: 'https://example.com', cookie: 'new=val');
      await cookieDao.updateCookie(cookie: updated);

      final result = await cookieDao.get('https://example.com');
      expect(result, isNotNull);
      expect(result!.cookie, 'new=val');
    });

    test('update non-existent cookie does not insert it', () async {
      final cookie = Cookie(url: 'https://nonexistent.com', cookie: 'val=1');
      await cookieDao.updateCookie(cookie: cookie);

      final result = await cookieDao.get('https://nonexistent.com');
      // Drift's update..write on a non-existent row does nothing
      expect(result, isNull);
    });

    test('update multiple cookies at once via cookieList', () async {
      final cookies = [
        Cookie(url: 'https://a.com', cookie: 'a=old'),
        Cookie(url: 'https://b.com', cookie: 'b=old'),
      ];
      await cookieDao.insertCookie(cookieList: cookies);

      final updates = [
        Cookie(url: 'https://a.com', cookie: 'a=new'),
        Cookie(url: 'https://b.com', cookie: 'b=new'),
      ];
      await cookieDao.updateCookie(cookieList: updates);

      expect((await cookieDao.get('https://a.com'))!.cookie, 'a=new');
      expect((await cookieDao.get('https://b.com'))!.cookie, 'b=new');
    });

    test('update with null cookie and null cookieList does nothing', () async {
      final cookie = Cookie(url: 'https://example.com', cookie: 'val=1');
      await cookieDao.insertCookie(cookie: cookie);

      await cookieDao.updateCookie();

      final result = await cookieDao.get('https://example.com');
      expect(result, isNotNull);
      expect(result!.cookie, 'val=1');
    });
  });

  // =========================================================================
  // deleteByUrl
  // =========================================================================
  group('deleteByUrl', () {
    test('deletes a cookie by url', () async {
      final cookie = Cookie(url: 'https://example.com', cookie: 'session=abc');
      await cookieDao.insertCookie(cookie: cookie);

      await cookieDao.deleteByUrl('https://example.com');

      final result = await cookieDao.get('https://example.com');
      expect(result, isNull);
    });

    test('delete by url for non-existent url does not throw', () async {
      expect(
        () => cookieDao.deleteByUrl('https://nonexistent.com'),
        returnsNormally,
      );
    });

    test('delete one cookie does not affect others', () async {
      final cookies = [
        Cookie(url: 'https://a.com', cookie: 'a=1'),
        Cookie(url: 'https://b.com', cookie: 'b=2'),
      ];
      await cookieDao.insertCookie(cookieList: cookies);

      await cookieDao.deleteByUrl('https://a.com');

      expect(await cookieDao.get('https://a.com'), isNull);
      expect((await cookieDao.get('https://b.com'))!.cookie, 'b=2');
    });
  });

  // =========================================================================
  // deleteOkHttp
  // =========================================================================
  group('deleteOkHttp', () {
    test('deletes only OkHttp cookies (url contains pipe)', () async {
      final cookies = [
        Cookie(url: 'okhttp.com|path1', cookie: 'ok1=val1'),
        Cookie(url: 'okhttp.com|path2', cookie: 'ok2=val2'),
        Cookie(url: 'https://normal.com', cookie: 'normal=val'),
      ];
      await cookieDao.insertCookie(cookieList: cookies);

      await cookieDao.deleteOkHttp();

      final okHttpCookies = await cookieDao.getOkHttpCookies();
      expect(okHttpCookies, isEmpty);

      final normalCookie = await cookieDao.get('https://normal.com');
      expect(normalCookie, isNotNull);
      expect(normalCookie!.cookie, 'normal=val');
    });

    test('keeps normal cookies intact', () async {
      final cookies = [
        Cookie(url: 'https://normal1.com', cookie: 'n1=v1'),
        Cookie(url: 'https://normal2.com', cookie: 'n2=v2'),
      ];
      await cookieDao.insertCookie(cookieList: cookies);

      await cookieDao.deleteOkHttp();

      expect((await cookieDao.get('https://normal1.com'))!.cookie, 'n1=v1');
      expect((await cookieDao.get('https://normal2.com'))!.cookie, 'n2=v2');
    });

    test('deleteOkHttp on empty database does not throw', () async {
      expect(() => cookieDao.deleteOkHttp(), returnsNormally);
    });
  });
}
