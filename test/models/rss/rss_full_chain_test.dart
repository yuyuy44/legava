import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/rss_source.dart';
import 'package:legava/view_models/rss.dart';

import '../../helpers/test_setup.dart';

/// 订阅源解析全链路（分类列表 → 分页 → 正文多页）
///
/// 用本地 HTTP 服务模拟一个结构完整的订阅源站点，验证：
/// - `getArticlesAwait`：列表规则、相对链接绝对化、下一页 URL；
/// - 分页后仍能继续取到内容；
/// - `getContentAwait`：正文规则 + `nextContentUrl` 多页拼接。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setupDllPath);

  late HttpServer server;
  late String base;
  late List<String> requested;

  setUp(() async {
    // TestWidgetsFlutterBinding 会把 HttpClient 换成 400 桩，恢复真实实现
    HttpOverrides.global = null;
    requested = <String>[];

    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    base = 'http://127.0.0.1:${server.port}';
    server.listen((request) async {
      final uri = request.uri;
      requested.add('${uri.path}?${uri.query}');
      request.response.headers.contentType = ContentType.html;

      String page2Item = '''
<div class="item">
  <h2>文章三</h2>
  <a href="/article/3">链接</a>
  <span class="date">2026-01-03</span>
</div>''';

      if (uri.path == '/feed') {
        final isPage2 = uri.queryParameters['page'] == '2';
        if (isPage2) {
          request.response.write('<html><body>$page2Item</body></html>');
        } else {
          request.response.write('''
<html><body>
<div class="item">
  <h2>文章一</h2>
  <a href="/article/1">链接</a>
  <img src="/img/1.jpg">
  <span class="date">2026-01-01</span>
</div>
<div class="item">
  <h2>文章二</h2>
  <a href="/article/2">链接</a>
  <span class="date">2026-01-02</span>
</div>
<a class="next" href="$base/feed?page=2">下一页</a>
</body></html>''');
        }
      } else if (uri.path == '/article/1') {
        request.response.write('''
<html><body>
<div class="content">第一页正文</div>
<a class="next" href="/article/1/2">下一页</a>
</body></html>''');
      } else if (uri.path == '/article/1/2') {
        request.response.write(
          '<html><body><div class="content">第二页正文</div></body></html>',
        );
      } else {
        request.response.statusCode = 404;
        request.response.write('<html><body>404</body></html>');
      }
      await request.response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
  });

  RssSource buildSource() => RssSource(
    sourceUrl: base,
    sourceName: 'rss-full-chain',
    sortUrl: '$base/feed',
    ruleArticles: '.item',
    ruleTitle: 'h2@text',
    ruleLink: 'a@href',
    ruleImage: 'img@src',
    rulePubDate: '.date@text',
    ruleNextPage: '.next@href',
    ruleContent: '.content@text',
    nextContentUrl: '.next@href',
  );

  test('列表解析 + 相对链接绝对化 + 下一页', () async {
    final source = buildSource();
    final (articles, nextUrl) = await RssNotifier.getArticlesAwait(
      '分类',
      '$base/feed',
      source,
      1,
    );

    expect(articles.length, 2, reason: '应解析出 2 条');
    expect(articles[0].title, '文章一');
    expect(articles[0].link, '$base/article/1');
    expect(articles[0].image, '$base/img/1.jpg');
    expect(articles[0].pubDate, '2026-01-01');
    expect(articles[1].title, '文章二');
    expect(articles[1].link, '$base/article/2');
    expect(nextUrl, '$base/feed?page=2');
  });

  test('第二页继续返回数据', () async {
    final source = buildSource();
    final (articles, nextUrl) = await RssNotifier.getArticlesAwait(
      '分类',
      '$base/feed?page=2',
      source,
      2,
    );

    expect(articles.length, 1);
    expect(articles.first.title, '文章三');
    expect(articles.first.link, '$base/article/3');
    expect(nextUrl, isEmpty);
  });

  test('正文按 nextContentUrl 拼接多页', () async {
    final source = buildSource();
    final article = (await RssNotifier.getArticlesAwait(
      '分类',
      '$base/feed',
      source,
      1,
    )).$1.first;

    final content = await RssNotifier.getContentAwait(
      article,
      source.ruleContent!,
      source,
    );

    expect(content, '第一页正文\n第二页正文');
    expect(requested, contains('/article/1?'));
    expect(requested, contains('/article/1/2?'));
  });
}
