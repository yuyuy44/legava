import 'package:flutter_test/flutter_test.dart';

import 'package:legava/helpers/http/cookie_store.dart';
import 'package:legava/utils/sync_http_rust.dart';

import '../helpers/test_setup.dart'; // setupDllPath

void main() {
  setUpAll(setupDllPath);

  test('持久化 Cookie 在请求前被注入，显式 Cookie 头优先', () {
    const domain = 'cookie-probe-a.example.com';
    cookieStore.setCookie('https://$domain/login', 'sid=abc; uid=7');

    final injected = RustSyncHttp.withPersistedCookie(
      'https://$domain/book/1',
      null,
    );
    expect(injected, contains('Cookie: '));
    expect(injected, contains('sid=abc'));

    final explicit = RustSyncHttp.withPersistedCookie(
      'https://$domain/book/1',
      {'Cookie': 'manual=1', 'User-Agent': 'UA'},
    );
    expect(explicit, contains('Cookie: manual=1'));
    expect(explicit, isNot(contains('sid=abc')));
    expect(explicit, contains('User-Agent: UA'));

    cookieStore.removeCookie('https://$domain/');
  });

  test('多值 Set-Cookie 逐条回写持久化存储', () {
    const url = 'https://cookie-probe-b.example.com/login';
    RustSyncHttp.persistResponseCookies(
      url,
      'HTTP/1.1 200 OK\r\n'
      'Content-Type: text/html\r\n'
      'Set-Cookie: a=1; Path=/; HttpOnly\r\n'
      'Set-Cookie: b=2; Expires=Wed, 09 Jun 2027 10:18:14 GMT\r\n'
      '\r\n',
    );
    final saved = cookieStore.getCookie(url) ?? '';
    expect(saved, contains('a=1'));
    expect(saved, contains('b=2'));
    cookieStore.removeCookie(url);
  });

  test('没有 Set-Cookie 时不改动存储', () {
    const url = 'https://cookie-probe-c.example.com/';
    cookieStore.setCookie(url, 'keep=1');
    RustSyncHttp.persistResponseCookies(
      url,
      'Content-Type: text/html\r\nX-Test: 1\r\n',
    );
    expect(cookieStore.getCookie(url), contains('keep=1'));
    cookieStore.removeCookie(url);
  });
}
