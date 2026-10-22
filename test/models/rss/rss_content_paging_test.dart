import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/rss_article.dart';
import 'package:legava/data/entities/rss_source.dart';
import 'package:legava/models/rss/rss_parser_by_rule.dart';
import 'package:legava/view_models/rss.dart';

import '../../helpers/test_setup.dart';

/// RSS 正文多页 / type 传播回归（对应上游 Rss.getContentAwait / analyzeContentPage）
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setupDllPath);

  /// 起一个本地服务器：/1 → /2 → /3，每页带一段正文与「下一页」链接
  Future<HttpServer> startServer() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final path = request.uri.path;
      final page = int.tryParse(path.replaceAll('/', '')) ?? 1;
      final nextPage = page + 1;
      final next = page < 3 ? '<a href="/$nextPage">下一页</a>' : '';
      request.response.headers.contentType = ContentType.html;
      request.response.write(
        '<html><body><div class="content">第$page页</div>$next</body></html>',
      );
      await request.response.close();
    });
    return server;
  }

  group('RSS 正文多页', () {
    test('按 nextContentUrl 逐页抓取并用换行拼接', () async {
      HttpOverrides.global = null;
      final server = await startServer();
      final origin = 'http://127.0.0.1:${server.port}';
      final source = RssSource(
        sourceUrl: origin,
        ruleContent: '.content@text',
        nextContentUrl: 'a@href',
      );
      final article = RssArticle(origin: origin, link: '$origin/1');

      try {
        final content = await RssNotifier.getContentAwait(
          article,
          source.ruleContent!,
          source,
        );
        expect(content, '第1页\n第2页\n第3页');
      } finally {
        await server.close(force: true);
      }
    }, timeout: const Timeout(Duration(seconds: 60)));

    test('未配置 nextContentUrl 时只取首页', () async {
      HttpOverrides.global = null;
      final server = await startServer();
      final origin = 'http://127.0.0.1:${server.port}';
      final source = RssSource(sourceUrl: origin, ruleContent: '.content@text');
      final article = RssArticle(origin: origin, link: '$origin/1');

      try {
        final content = await RssNotifier.getContentAwait(
          article,
          source.ruleContent!,
          source,
        );
        expect(content, '第1页');
      } finally {
        await server.close(force: true);
      }
    }, timeout: const Timeout(Duration(seconds: 60)));

    test('图片/视频源（type != 0）不解析下一页', () async {
      HttpOverrides.global = null;
      final server = await startServer();
      final origin = 'http://127.0.0.1:${server.port}';
      final source = RssSource(
        sourceUrl: origin,
        ruleContent: '.content@text',
        nextContentUrl: 'a@href',
        type: 1,
      );
      final article = RssArticle(origin: origin, link: '$origin/1', type: 1);

      try {
        final content = await RssNotifier.getContentAwait(
          article,
          source.ruleContent!,
          source,
        );
        expect(content, '第1页');
      } finally {
        await server.close(force: true);
      }
    }, timeout: const Timeout(Duration(seconds: 60)));
  });

  group('RssArticle.type 传播', () {
    test('列表解析时带上订阅源 type', () async {
      final source = RssSource(
        sourceUrl: 'https://example.com/',
        ruleArticles: '.item',
        ruleTitle: 'h2@text',
        ruleLink: 'a@href',
        type: 2,
      );
      final (articles, _) = await RssParserByRule.parseXML(
        sortName: 'c',
        sortUrl: 'https://example.com/feed/',
        redirectUrl: '',
        body: '''
          <html><body>
            <div class="item"><h2>标题</h2><a href="/a/1.html">l</a></div>
          </body></html>
        ''',
        rssSource: source,
      );
      expect(articles.length, 1);
      expect(articles.first.type, 2);
    });
  });
}
