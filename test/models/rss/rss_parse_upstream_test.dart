import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/rss_source.dart';
import 'package:legava/helpers/source/rss_source_extensions.dart';
import 'package:legava/models/rss/rss_parser_by_rule.dart';
import 'package:legava/models/rss/rss_parser_default.dart';

/// 订阅源解析对齐上游的回归
///
/// 覆盖本轮修复：sortUrls 解析、图片/链接绝对化基准、图片规则容错、
/// 默认 XML 解析器的失败与条目保留策略。
void main() {
  group('sortUrls（对应上游 parseRssSortUrls / resolveRssSortUrls）', () {
    test('名称与 URL 都 trim，CRLF 分隔不产生空项', () async {
      final source = RssSource(
        sourceUrl: 'https://example.com/',
        sortUrl: '  A :: /a  \r\nB::/b  ',
      );
      final list = await RssSourceExtensions.sortUrls(source);
      expect(
        list.map((e) => '${e.key}=${e.value}').toList(),
        ['A=/a', 'B=/b'],
      );
    });

    test('结果为空时回退默认分类（默认项在 try 之外）', () async {
      final source = RssSource(
        sourceUrl: 'https://example.com/',
        sortUrl: '@js:""',
      );
      final list = await RssSourceExtensions.sortUrls(
        source,
        jsExecutor: (js) async => '',
      );
      expect(list.map((e) => '${e.key}=${e.value}').toList(), [
        '=https://example.com/',
      ]);
    });

    test('<js> 脚本交给 jsExecutor 求值', () async {
      final source = RssSource(
        sourceUrl: 'https://example.com/',
        sortUrl: '<js>var i = 0; if (i < 1) { "A::/a&&B::/b" }</js>',
      );
      String? seen;
      final list = await RssSourceExtensions.sortUrls(
        source,
        jsExecutor: (js) async {
          seen = js;
          return 'A::/a&&B::/b';
        },
      );
      // 脚本里的 `<` 比较符不能把脚本截断
      expect(seen, contains('i < 1'));
      expect(list.length, 2);
    });
  });

  group('RssParserByRule（对应上游 getItem）', () {
    final source = RssSource(
      sourceUrl: 'https://example.com/feed/',
      ruleArticles: '.item',
      ruleTitle: 'h2@text',
      ruleLink: 'a@href',
      ruleImage: 'img@src',
    );

    const body = '''
      <html><body>
        <div class="item">
          <h2>标题一</h2>
          <a href="/a/1.html">链接</a>
          <img src="/img/1.png">
        </div>
      </body></html>
    ''';

    test('图片按源首页、链接按列表页绝对化', () async {
      final (articles, _) = await RssParserByRule.parseXML(
        sortName: '分类',
        sortUrl: 'https://example.com/feed/cat/1/',
        redirectUrl: '',
        body: body,
        rssSource: source,
      );
      expect(articles.length, 1);
      // 上游：image 用 getString（非 isUrl）+ 源首页基准
      expect(articles.first.image, 'https://example.com/img/1.png');
      // 上游：link 用 isUrl=true，基准是列表页（redirectUrl 为空时即 baseUrl）。
      // 注意相对链接 `/a/1.html` 是根相对，拼接后回到站点根路径。
      expect(articles.first.link, 'https://example.com/a/1.html');
    });

    test('图片规则异常只丢图片，不影响整页解析', () async {
      final badImage = RssSource(
        sourceUrl: source.sourceUrl,
        ruleArticles: source.ruleArticles,
        ruleTitle: source.ruleTitle,
        ruleLink: source.ruleLink,
        ruleImage: '@js:notDefinedFunction()',
      );
      final (articles, _) = await RssParserByRule.parseXML(
        sortName: '分类',
        sortUrl: 'https://example.com/feed/cat/1/',
        redirectUrl: '',
        body: body,
        rssSource: badImage,
      );
      expect(articles.length, 1);
      expect(articles.first.title, '标题一');
    });

    test('列表为空时仍求值下一页链接', () async {
      final withNext = RssSource(
        sourceUrl: source.sourceUrl,
        ruleArticles: '.nothing',
        ruleTitle: source.ruleTitle,
        ruleLink: source.ruleLink,
        ruleNextPage: 'a@href',
      );
      final (articles, nextUrl) = await RssParserByRule.parseXML(
        sortName: '分类',
        sortUrl: 'https://example.com/feed/cat/1/',
        redirectUrl: '',
        body: body,
        rssSource: withNext,
      );
      expect(articles, isEmpty);
      expect(nextUrl, 'https://example.com/a/1.html');
    });
  });

  group('RssParserDefault', () {
    test('非法 XML 直接抛出（便于调试面板报错）', () {
      expect(
        () => RssParserDefault.parseXML(
          sortName: 'c',
          xml: '<rss><item>',
          sourceUrl: 'https://example.com/',
        ),
        throwsA(anything),
      );
    });

    test('无标题条目同样保留', () {
      final (articles, _) = RssParserDefault.parseXML(
        sortName: 'c',
        xml: '''<rss><channel>
            <item><link>https://example.com/1</link></item>
            <item><title>T</title><link>https://example.com/2</link></item>
          </channel></rss>''',
        sourceUrl: 'https://example.com/',
      );
      expect(articles.length, 2);
    });
  });
}
