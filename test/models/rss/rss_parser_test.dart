/// RSS 解析单元测试 - 对齐原 Android 项目
///
/// 测试覆盖：
/// 1. RssParserDefault: 标准 RSS 2.0 和 Atom 格式解析
/// 2. RssParserByRule: 规则解析器（variable 传递、setRuleData、URL 转换等）
/// 3. RssArticle: putVariable 逻辑（按长度分流到 bigVariable）
/// 4. RssSource: addGroup/removeGroup 分割符、getDisplayNameGroup
library;

import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/data/entities/rss_article.dart';
import 'package:legava/data/entities/rss_source.dart';
import 'package:legava/models/rss/rss_parser_default.dart';
import 'package:legava/models/rss/rss_parser_by_rule.dart';
import 'package:legava/models/analyze_rule/rule_data.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // ==================== RssParserDefault 测试 ====================

  group('RssParserDefault - RSS 2.0 格式', () {
    test('解析标准 RSS 2.0 feed', () {
      const rssXml = '''
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0">
  <channel>
    <title>测试RSS源</title>
    <item>
      <title>文章1标题</title>
      <link>https://example.com/article1</link>
      <description>文章1描述内容</description>
      <pubDate>Mon, 01 Jan 2024 00:00:00 GMT</pubDate>
    </item>
    <item>
      <title>文章2标题</title>
      <link>https://example.com/article2</link>
      <description>文章2描述内容</description>
      <pubDate>Tue, 02 Jan 2024 00:00:00 GMT</pubDate>
    </item>
  </channel>
</rss>
''';

      final (articles, nextUrl) = RssParserDefault.parseXML(
        sortName: '测试分类',
        xml: rssXml,
        sourceUrl: 'https://example.com/rss',
      );

      expect(articles.length, equals(2));
      expect(nextUrl, isNull);

      // 验证第一篇文章
      expect(articles[0].title, equals('文章1标题'));
      expect(articles[0].link, equals('https://example.com/article1'));
      expect(articles[0].description, equals('文章1描述内容'));
      expect(articles[0].pubDate, equals('Mon, 01 Jan 2024 00:00:00 GMT'));
      expect(articles[0].sort, equals('测试分类'));
      expect(articles[0].origin, equals('https://example.com/rss'));

      // 验证第二篇文章
      expect(articles[1].title, equals('文章2标题'));
    });

    test('解析 content:encoded 命名空间', () {
      const rssXml = '''
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0" xmlns:content="http://purl.org/rss/1.0/modules/content/">
  <channel>
    <item>
      <title>带内容的文章</title>
      <link>https://example.com/article1</link>
      <description>简短描述</description>
      <content:encoded><![CDATA[<p>这是完整内容</p><img src="https://example.com/img.jpg"/>]]></content:encoded>
    </item>
  </channel>
</rss>
''';

      final (articles, _) = RssParserDefault.parseXML(
        sortName: '',
        xml: rssXml,
        sourceUrl: 'https://example.com/rss',
      );

      expect(articles.length, equals(1));
      // 验证 content 字段被正确赋值（之前缺失的修复）
      expect(articles[0].content, isNotNull);
      expect(articles[0].content, contains('这是完整内容'));
      // 从 content 中提取图片
      expect(articles[0].image, equals('https://example.com/img.jpg'));
    });

    test('解析 enclosure 图片', () {
      const rssXml = '''
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0">
  <channel>
    <item>
      <title>带enclosure的文章</title>
      <link>https://example.com/article1</link>
      <enclosure url="https://example.com/image.jpg" type="image/jpeg" length="12345"/>
    </item>
  </channel>
</rss>
''';

      final (articles, _) = RssParserDefault.parseXML(
        sortName: '',
        xml: rssXml,
        sourceUrl: 'https://example.com/rss',
      );

      expect(articles.length, equals(1));
      expect(articles[0].image, equals('https://example.com/image.jpg'));
    });

    test('解析 media:thumbnail 图片', () {
      const rssXml = '''
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0" xmlns:media="http://search.yahoo.com/mrss/">
  <channel>
    <item>
      <title>带thumbnail的文章</title>
      <link>https://example.com/article1</link>
      <media:thumbnail url="https://example.com/thumb.jpg"/>
    </item>
  </channel>
</rss>
''';

      final (articles, _) = RssParserDefault.parseXML(
        sortName: '',
        xml: rssXml,
        sourceUrl: 'https://example.com/rss',
      );

      expect(articles.length, equals(1));
      expect(articles[0].image, equals('https://example.com/thumb.jpg'));
    });

    test('解析 time 标签作为发布时间', () {
      const rssXml = '''
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0">
  <channel>
    <item>
      <title>带time标签的文章</title>
      <link>https://example.com/article1</link>
      <time>2024-01-01 12:00:00</time>
    </item>
  </channel>
</rss>
''';

      final (articles, _) = RssParserDefault.parseXML(
        sortName: '',
        xml: rssXml,
        sourceUrl: 'https://example.com/rss',
      );

      expect(articles.length, equals(1));
      expect(articles[0].pubDate, equals('2024-01-01 12:00:00'));
    });

    test('从 description 中提取图片', () {
      const rssXml = '''
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0">
  <channel>
    <item>
      <title>描述中有图片的文章</title>
      <link>https://example.com/article1</link>
      <description>&lt;img src="https://example.com/desc.jpg" alt="test"/&gt;描述文字</description>
    </item>
  </channel>
</rss>
''';

      final (articles, _) = RssParserDefault.parseXML(
        sortName: '',
        xml: rssXml,
        sourceUrl: 'https://example.com/rss',
      );

      expect(articles.length, equals(1));
      expect(articles[0].image, equals('https://example.com/desc.jpg'));
    });

    // 对齐上游 RssParserDefault.kt:89-97：item 结束时**无条件**入库，
    // 无标题的条目上游也保留（只是显示为空标题）。
    test('标题为空的文章仍保留（对齐上游）', () {
      const rssXml = '''
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0">
  <channel>
    <item>
      <title></title>
      <link>https://example.com/article1</link>
    </item>
    <item>
      <title>有效文章</title>
      <link>https://example.com/article2</link>
    </item>
  </channel>
</rss>
''';

      final (articles, _) = RssParserDefault.parseXML(
        sortName: '',
        xml: rssXml,
        sourceUrl: 'https://example.com/rss',
      );

      expect(articles.length, equals(2));
      expect(articles[0].title, isEmpty);
      expect(articles[1].title, equals('有效文章'));
    });
  });

  group('RssParserDefault - Atom 格式', () {
    test('解析标准 Atom feed', () {
      const atomXml = '''
<?xml version="1.0" encoding="UTF-8"?>
<feed xmlns="http://www.w3.org/2005/Atom">
  <title>测试Atom源</title>
  <entry>
    <title>Atom文章1</title>
    <link href="https://example.com/atom1"/>
    <summary>Atom摘要1</summary>
    <published>2024-01-01T00:00:00Z</published>
    <updated>2024-01-01T01:00:00Z</updated>
  </entry>
  <entry>
    <title>Atom文章2</title>
    <link href="https://example.com/atom2"/>
    <content>Atom内容2</content>
    <updated>2024-01-02T00:00:00Z</updated>
  </entry>
</feed>
''';

      final (articles, _) = RssParserDefault.parseXML(
        sortName: 'Atom分类',
        xml: atomXml,
        sourceUrl: 'https://example.com/atom',
      );

      expect(articles.length, equals(2));

      // 验证第一篇文章（有 summary）
      expect(articles[0].title, equals('Atom文章1'));
      expect(articles[0].link, equals('https://example.com/atom1'));
      expect(articles[0].description, equals('Atom摘要1'));
      expect(articles[0].pubDate, equals('2024-01-01T00:00:00Z'));

      // 验证第二篇文章（有 content，description 为空时使用 summary）
      expect(articles[1].title, equals('Atom文章2'));
      expect(articles[1].content, isNotNull);
      expect(articles[1].content, contains('Atom内容2'));
    });

    test('Atom entry 的 updated 作为 pubDate', () {
      const atomXml = '''
<?xml version="1.0" encoding="UTF-8"?>
<feed xmlns="http://www.w3.org/2005/Atom">
  <entry>
    <title>只有updated的文章</title>
    <link href="https://example.com/atom1"/>
    <updated>2024-01-03T00:00:00Z</updated>
  </entry>
</feed>
''';

      final (articles, _) = RssParserDefault.parseXML(
        sortName: '',
        xml: atomXml,
        sourceUrl: 'https://example.com/atom',
      );

      expect(articles.length, equals(1));
      expect(articles[0].pubDate, equals('2024-01-03T00:00:00Z'));
    });
  });

  group('RssParserDefault - 错误处理', () {
    // 对齐上游 RssParserDefault：解析失败向上抛（XmlPullParserException），
    // 由调用方转成「获取文章失败」，而不是静默返回空列表。
    test('损坏的 feed 仍抛出异常（便于定位格式问题）', () {
      // 注意：完全不像 feed 的内容（如普通网页）会直接返回空列表，
      // 只有「看起来是 feed 但语法损坏」才向上抛。
      expect(
        () => RssParserDefault.parseXML(
          sortName: '',
          xml: '<rss version="2.0"><channel><item><title>x</title></item>',
          sourceUrl: 'https://example.com/rss',
        ),
        throwsA(anything),
      );
    });

    test('完全不是 XML 的内容返回空列表（如网页）', () {
      final (articles, _) = RssParserDefault.parseXML(
        sortName: '',
        xml: 'this is not valid xml',
        sourceUrl: 'https://example.com/rss',
      );
      expect(articles, isEmpty);
    });

    test('空channel返回空列表', () {
      const rssXml = '''
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0">
  <channel>
    <title>空源</title>
  </channel>
</rss>
''';

      final (articles, _) = RssParserDefault.parseXML(
        sortName: '',
        xml: rssXml,
        sourceUrl: 'https://example.com/rss',
      );

      expect(articles, isEmpty);
    });
  });

  // ==================== RssParserByRule 测试 ====================

  group('RssParserByRule - 规则解析', () {
    test('ruleArticles 为空时回退到默认解析器', () async {
      const rssXml = '''
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0">
  <channel>
    <item>
      <title>默认解析文章</title>
      <link>https://example.com/article1</link>
    </item>
  </channel>
</rss>
''';

      final rssSource = RssSource(
        sourceUrl: 'https://example.com/rss',
        sourceName: '测试源',
        // ruleArticles 为空
      );

      final (articles, _) = await RssParserByRule.parseXML(
        sortName: '测试',
        sortUrl: 'https://example.com/rss',
        redirectUrl: '',
        body: rssXml,
        rssSource: rssSource,
      );

      expect(articles.length, equals(1));
      expect(articles[0].title, equals('默认解析文章'));
    });

    test('body 为空时抛出异常', () {
      final rssSource = RssSource(
        sourceUrl: 'https://example.com/rss',
        sourceName: '测试源',
        ruleArticles: 'div.item',
      );

      expect(
        () => RssParserByRule.parseXML(
          sortName: '测试',
          sortUrl: 'https://example.com/rss',
          redirectUrl: '',
          body: null,
          rssSource: rssSource,
        ),
        throwsException,
      );
    });

    test('ruleArticles 以 - 开头时反转列表', () async {
      const html = '''
<html>
<body>
  <div class="item"><h2>文章1</h2><a href="/a1">链接1</a></div>
  <div class="item"><h2>文章2</h2><a href="/a2">链接2</a></div>
  <div class="item"><h2>文章3</h2><a href="/a3">链接3</a></div>
</body>
</html>
''';

      final rssSource = RssSource(
        sourceUrl: 'https://example.com',
        sourceName: '测试源',
        ruleArticles: '-@css:div.item',
        ruleTitle: '@css:h2',
        ruleLink: '@css:a@href',
      );

      final (articles, _) = await RssParserByRule.parseXML(
        sortName: '测试',
        sortUrl: 'https://example.com',
        redirectUrl: '',
        body: html,
        rssSource: rssSource,
      );

      expect(articles.length, equals(3));
      // 反转后，文章3在前面
      expect(articles[0].title, equals('文章3'));
      expect(articles[2].title, equals('文章1'));
    });

    test('ruleNextPage 为 PAGE 时使用 sortUrl', () async {
      const html = '''
<html>
<body>
  <div class="item"><h2>文章1</h2><a href="/a1">链接1</a></div>
</body>
</html>
''';

      final rssSource = RssSource(
        sourceUrl: 'https://example.com',
        sourceName: '测试源',
        ruleArticles: '@css:div.item',
        ruleTitle: '@css:h2',
        ruleLink: '@css:a@href',
        ruleNextPage: 'PAGE',
      );

      final (_, nextUrl) = await RssParserByRule.parseXML(
        sortName: '测试',
        sortUrl: 'https://example.com/list',
        redirectUrl: '',
        body: html,
        rssSource: rssSource,
      );

      expect(nextUrl, equals('https://example.com/list'));
    });

    test('variable 传递给 RssArticle', () async {
      const html = '''
<html>
<body>
  <div class="item"><h2>文章1</h2><a href="/a1">链接1</a></div>
</body>
</html>
''';

      final rssSource = RssSource(
        sourceUrl: 'https://example.com',
        sourceName: '测试源',
        ruleArticles: '@css:div.item',
        ruleTitle: '@css:h2',
        ruleLink: '@css:a@href',
      );

      // 创建 RuleData 并设置变量
      final ruleData = RuleData('', null);
      ruleData.putVariable('testKey', 'testValue');

      final (articles, _) = await RssParserByRule.parseXML(
        sortName: '测试',
        sortUrl: 'https://example.com',
        redirectUrl: '',
        body: html,
        rssSource: rssSource,
        ruleData: ruleData,
      );

      expect(articles.length, equals(1));
      // 验证 variable 被传递给 RssArticle
      expect(articles[0].variable, isNotNull);
      final variableMap = jsonDecode(articles[0].variable!) as Map<String, dynamic>;
      expect(variableMap['testKey'], equals('testValue'));
    });

    test('ruleDescription 为空时 description 设为 null', () async {
      const html = '''
<html>
<body>
  <div class="item"><h2>文章1</h2><a href="/a1">链接1</a></div>
</body>
</html>
''';

      final rssSource = RssSource(
        sourceUrl: 'https://example.com',
        sourceName: '测试源',
        ruleArticles: '@css:div.item',
        ruleTitle: '@css:h2',
        ruleLink: '@css:a@href',
        // ruleDescription 为空
      );

      final (articles, _) = await RssParserByRule.parseXML(
        sortName: '测试',
        sortUrl: 'https://example.com',
        redirectUrl: '',
        body: html,
        rssSource: rssSource,
      );

      expect(articles.length, equals(1));
      // ruleDescription 为空时 description 应为 null
      expect(articles[0].description, isNull);
    });

    test('link 使用 NetworkUtils.getAbsoluteURL 转换相对路径', () async {
      const html = '''
<html>
<body>
  <div class="item"><h2>文章1</h2><a href="/articles/a1">链接1</a></div>
</body>
</html>
''';

      final rssSource = RssSource(
        sourceUrl: 'https://example.com',
        sourceName: '测试源',
        ruleArticles: '@css:div.item',
        ruleTitle: '@css:h2',
        ruleLink: '@css:a@href',
      );

      final (articles, _) = await RssParserByRule.parseXML(
        sortName: '测试',
        sortUrl: 'https://example.com/list',
        redirectUrl: '',
        body: html,
        rssSource: rssSource,
      );

      expect(articles.length, equals(1));
      // 相对路径 /articles/a1 应被转为绝对URL
      expect(articles[0].link, equals('https://example.com/articles/a1'));
    });

    test('nextUrl 使用 NetworkUtils.getAbsoluteURL 转换', () async {
      const html = '''
<html>
<body>
  <div class="item"><h2>文章1</h2><a href="/a1">链接1</a></div>
  <a class="next" href="/list?page=2">下一页</a>
</body>
</html>
''';

      final rssSource = RssSource(
        sourceUrl: 'https://example.com',
        sourceName: '测试源',
        ruleArticles: '@css:div.item',
        ruleTitle: '@css:h2',
        ruleLink: '@css:a@href',
        ruleNextPage: '@css:a.next@href',
      );

      final (_, nextUrl) = await RssParserByRule.parseXML(
        sortName: '测试',
        sortUrl: 'https://example.com/list',
        redirectUrl: '',
        body: html,
        rssSource: rssSource,
      );

      // 相对路径 /list?page=2 应被转为绝对URL
      expect(nextUrl, equals('https://example.com/list?page=2'));
    });
  });

  // ==================== RssArticle.putVariable 测试 ====================

  group('RssArticle - putVariable 逻辑', () {
    test('putVariable 存储 value.length < 10000', () {
      final article = RssArticle();
      article.putVariable('key1', 'shortValue');

      expect(article.getVariable('key1'), equals('shortValue'));
      // variable 字段应被更新
      expect(article.variable, isNotNull);
      final map = jsonDecode(article.variable!) as Map<String, dynamic>;
      expect(map['key1'], equals('shortValue'));
    });

    test('putVariable value == null 时删除变量', () {
      final article = RssArticle();
      article.putVariable('key1', 'value1');
      expect(article.getVariable('key1'), equals('value1'));

      // 删除变量
      article.putVariable('key1', null);
      expect(article.getVariable('key1'), equals(''));
    });

    test('putVariable value.length >= 10000 存入 bigVariable', () {
      final article = RssArticle();
      final longValue = 'a' * 10001;
      article.putVariable('key1', longValue);

      // variableMap 中不应有该 key（已移到 bigVariable）
      expect(article.variableMap.containsKey('key1'), isFalse);
      // 但 getVariable 仍应能获取（从 bigVariable）
      // 注意：RssArticle 的 getBigVariable 返回 null，所以 getVariable 返回 ''
      // 这与原项目行为一致（原项目也是存到文件系统的 bigVariable）
      expect(article.getVariable('key1'), equals(''));
    });

    test('putVariable 先存短值再存长值', () {
      final article = RssArticle();
      article.putVariable('key1', 'short');
      expect(article.variableMap['key1'], equals('short'));

      // 存入长值，应从 variableMap 移到 bigVariable
      final longValue = 'b' * 10001;
      article.putVariable('key1', longValue);
      expect(article.variableMap.containsKey('key1'), isFalse);
    });

    test('putVariable 先存长值再存短值', () {
      final article = RssArticle();
      final longValue = 'c' * 10001;
      article.putVariable('key1', longValue);
      expect(article.variableMap.containsKey('key1'), isFalse);

      // 存入短值，应先清除 bigVariable 再存入 variableMap
      article.putVariable('key1', 'short2');
      expect(article.variableMap['key1'], equals('short2'));
    });

    test('variable 字段在 variableMap 为空时设为 null', () {
      final article = RssArticle();
      article.putVariable('key1', 'value1');
      expect(article.variable, isNotNull);

      // 删除所有变量后 variable 应为 null
      article.putVariable('key1', null);
      expect(article.variable, isNull);
    });
  });

  // ==================== RssSource 测试 ====================

  group('RssSource - 分组操作', () {
    test('getDisplayNameGroup 无分组', () {
      final source = RssSource(
        sourceUrl: 'https://example.com/rss',
        sourceName: '测试源',
      );
      expect(source.getDisplayNameGroup(), equals('测试源'));
    });

    test('getDisplayNameGroup 有分组', () {
      final source = RssSource(
        sourceUrl: 'https://example.com/rss',
        sourceName: '测试源',
        sourceGroup: '新闻',
      );
      expect(source.getDisplayNameGroup(), equals('测试源 (新闻)'));
    });

    test('addGroup 使用逗号分割', () {
      final source = RssSource(
        sourceUrl: 'https://example.com/rss',
        sourceName: '测试源',
        sourceGroup: '新闻',
      );
      source.addGroup('科技,娱乐');
      expect(source.sourceGroup, contains('新闻'));
      expect(source.sourceGroup, contains('科技'));
      expect(source.sourceGroup, contains('娱乐'));
    });

    test('addGroup 使用分号和中文标点分割（对齐原项目）', () {
      final source = RssSource(
        sourceUrl: 'https://example.com/rss',
        sourceName: '测试源',
        sourceGroup: '新闻',
      );
      // 原项目支持 [,;，；] 分割
      source.addGroup('科技；娱乐，体育');
      expect(source.sourceGroup, contains('新闻'));
      expect(source.sourceGroup, contains('科技'));
      expect(source.sourceGroup, contains('娱乐'));
      expect(source.sourceGroup, contains('体育'));
    });

    test('addGroup 空分组', () {
      final source = RssSource(
        sourceUrl: 'https://example.com/rss',
        sourceName: '测试源',
        sourceGroup: '新闻',
      );
      source.addGroup('');
      expect(source.sourceGroup, equals('新闻'));
    });

    test('removeGroup 使用中文标点分割', () {
      final source = RssSource(
        sourceUrl: 'https://example.com/rss',
        sourceName: '测试源',
        sourceGroup: '新闻，科技；娱乐',
      );
      source.removeGroup('科技；娱乐');
      expect(source.sourceGroup, equals('新闻'));
    });

    test('equal 方法比较所有字段', () {
      final source1 = RssSource(
        sourceUrl: 'https://example.com/rss',
        sourceName: '测试源',
        ruleArticles: 'div.item',
      );
      final source2 = RssSource(
        sourceUrl: 'https://example.com/rss',
        sourceName: '测试源',
        ruleArticles: 'div.item',
      );
      expect(source1.equal(source2), isTrue);

      // 修改一个字段
      final source3 = RssSource(
        sourceUrl: 'https://example.com/rss',
        sourceName: '测试源',
        ruleArticles: 'div.article',
      );
      expect(source1.equal(source3), isFalse);
    });
  });

  // ==================== RuleData 测试 ====================

  group('RuleData - 变量操作', () {
    test('putVariable 和 getVariable', () {
      final ruleData = RuleData('', null);
      ruleData.putVariable('key1', 'value1');
      expect(ruleData.getVariable('key1'), equals('value1'));
    });

    test('putVariable null 删除变量', () {
      final ruleData = RuleData('', null);
      ruleData.putVariable('key1', 'value1');
      ruleData.putVariable('key1', null);
      expect(ruleData.getVariable('key1'), equals(''));
    });

    test('putVariable 长值存入 bigVariable', () {
      final ruleData = RuleData('', null);
      final longValue = 'x' * 10001;
      ruleData.putVariable('key1', longValue);
      // variableMap 中不应有
      expect(ruleData.variableMap.containsKey('key1'), isFalse);
      // 但 getVariable 应能获取（从 bigVariable）
      expect(ruleData.getVariable('key1'), equals(longValue));
    });

    test('getAllVariablesAsJson 合并 variableMap 和 bigVariable', () {
      final ruleData = RuleData('', null);
      ruleData.putVariable('short', 'value');
      ruleData.putVariable('long', 'y' * 10001);

      final json = ruleData.getAllVariablesAsJson();
      expect(json, isNotNull);
      final map = jsonDecode(json!) as Map<String, dynamic>;
      expect(map['short'], equals('value'));
      expect(map['long'], equals('y' * 10001));
    });

    test('getAllVariablesAsJson 空时返回 null', () {
      final ruleData = RuleData('', null);
      expect(ruleData.getAllVariablesAsJson(), isNull);
    });

    test('copyWith 复制变量', () {
      final ruleData = RuleData('', null);
      ruleData.putVariable('key1', 'value1');

      final copy = ruleData.copyWith();
      expect(copy.getVariable('key1'), equals('value1'));
    });
  });

  // ==================== RssArticle 序列化测试 ====================

  group('RssArticle - 序列化', () {
    test('fromJson / toJson 往返', () {
      final article = RssArticle(
        origin: 'https://example.com/rss',
        sort: '测试分类',
        title: '测试文章',
        link: 'https://example.com/article1',
        pubDate: '2024-01-01',
        description: '描述内容',
        content: '<p>正文内容</p>',
        image: 'https://example.com/img.jpg',
        variable: '{"key1":"value1"}',
      );

      final json = article.toJson();
      final restored = RssArticle.fromJson(json);

      expect(restored.origin, equals(article.origin));
      expect(restored.title, equals(article.title));
      expect(restored.link, equals(article.link));
      expect(restored.description, equals(article.description));
      expect(restored.content, equals(article.content));
      expect(restored.image, equals(article.image));
      expect(restored.variable, equals(article.variable));
    });

    test('toStar 转换', () {
      final article = RssArticle(
        origin: 'https://example.com/rss',
        title: '测试文章',
        link: 'https://example.com/article1',
        description: '描述',
      );

      final star = article.toStar();
      expect(star.origin, equals(article.origin));
      expect(star.title, equals(article.title));
      expect(star.link, equals(article.link));
      expect(star.description, equals(article.description));
    });
  });

  // ==================== RssSource 序列化测试 ====================

  group('RssSource - 序列化', () {
    test('fromJson / toJson 往返', () {
      final source = RssSource(
        sourceUrl: 'https://example.com/rss',
        sourceName: '测试源',
        sourceIcon: 'https://example.com/icon.png',
        sourceGroup: '新闻',
        sortUrl: '最新::https://example.com/latest&&热门::https://example.com/hot',
        ruleArticles: 'div.item',
        ruleTitle: 'h2',
        ruleLink: 'a@href',
        ruleContent: 'div.content',
      );

      final json = source.toJson();
      final restored = RssSource.fromJson(json);

      expect(restored.sourceUrl, equals(source.sourceUrl));
      expect(restored.sourceName, equals(source.sourceName));
      expect(restored.sortUrl, equals(source.sortUrl));
      expect(restored.ruleArticles, equals(source.ruleArticles));
      expect(restored.ruleTitle, equals(source.ruleTitle));
      expect(restored.ruleLink, equals(source.ruleLink));
      expect(restored.ruleContent, equals(source.ruleContent));
    });
  });

  // ==================== camelCase/snake_case 兼容性测试 ====================

  group('RssSource - camelCase JSON 兼容', () {
    test('fromJson 支持 camelCase 键名（原项目格式）', () {
      // 模拟从 https://www.yck2026.top/yuedu/rss/json/id/193.json 获取的数据
      final camelCaseJson = {
        'sourceUrl': 'https://example.com/rss',
        'sourceName': '测试RSS源',
        'sourceIcon': 'https://example.com/icon.png',
        'sourceGroup': '新闻',
        'enabled': true,
        'sortUrl': '最新::https://example.com/latest',
        'ruleArticles': 'div.item',
        'ruleTitle': 'h2',
        'ruleLink': 'a@href',
        'ruleContent': 'div.content',
        'enableJs': true,
        'articleStyle': 0,
        'singleUrl': false,
      };

      final source = RssSource.fromJson(camelCaseJson);

      expect(source.sourceUrl, equals('https://example.com/rss'));
      expect(source.sourceName, equals('测试RSS源'));
      expect(source.sortUrl, equals('最新::https://example.com/latest'));
      expect(source.ruleArticles, equals('div.item'));
      expect(source.ruleTitle, equals('h2'));
    });

    test('fromJson 支持 snake_case 键名（数据库格式）', () {
      final snakeCaseJson = {
        'source_url': 'https://example.com/rss',
        'source_name': '测试RSS源',
        'source_icon': 'https://example.com/icon.png',
        'source_group': '新闻',
        'enabled': true,
        'sort_url': '最新::https://example.com/latest',
        'rule_articles': 'div.item',
        'rule_title': 'h2',
        'rule_link': 'a@href',
        'rule_content': 'div.content',
      };

      final source = RssSource.fromJson(snakeCaseJson);

      expect(source.sourceUrl, equals('https://example.com/rss'));
      expect(source.sourceName, equals('测试RSS源'));
      expect(source.ruleArticles, equals('div.item'));
    });

    test('fromJson 混合格式优先使用 snake_case', () {
      // 当同时存在 camelCase 和 snake_case 键时，snake_case 优先
      final mixedJson = {
        'sourceUrl': 'https://camel.example.com/rss',
        'source_url': 'https://snake.example.com/rss',
        'sourceName': 'camel名称',
        'source_name': 'snake名称',
      };

      final source = RssSource.fromJson(mixedJson);

      // snake_case 键已存在时，camelCase 键转换后不会覆盖
      expect(source.sourceUrl, equals('https://snake.example.com/rss'));
      expect(source.sourceName, equals('snake名称'));
    });

    test('fromJson 支持标准在线导入 JSON 数组格式', () {
      // 模拟从 URL 导入的 JSON 数组（camelCase 格式）
      const jsonArrayStr = '''[
        {
          "sourceUrl": "https://rss1.example.com",
          "sourceName": "RSS源1",
          "sourceIcon": "https://rss1.example.com/icon.png",
          "ruleArticles": "div.item",
          "ruleTitle": "h2",
          "ruleLink": "a@href"
        },
        {
          "sourceUrl": "https://rss2.example.com",
          "sourceName": "RSS源2",
          "ruleArticles": "div.article",
          "ruleTitle": "h3"
        }
      ]''';

      final list = jsonDecode(jsonArrayStr) as List<dynamic>;
      final sources = list
          .whereType<Map<String, dynamic>>()
          .map((json) => RssSource.fromJson(json))
          .where((s) => s.sourceUrl.isNotEmpty)
          .toList();

      expect(sources.length, equals(2));
      expect(sources[0].sourceUrl, equals('https://rss1.example.com'));
      expect(sources[0].sourceName, equals('RSS源1'));
      expect(sources[1].sourceUrl, equals('https://rss2.example.com'));
    });

    // 覆盖一条真实且容易回归的链路：导入的 JSON 文件常用 snake_case，
    // 而嵌套规则对象（SearchRule 等）的 fromJson 期望 camelCase。
    // BookSource.fromJson 会对 rule_* 做 snakeToCamelKeys 来桥接两者。
    test('嵌套规则对象：snake_case 输入也能正确解析', () {
      final source = BookSource.fromJson({
        'book_source_url': 'https://example.com',
        'book_source_name': '测试书源',
        'rule_search': {
          'book_list': 'div.item',
          'name': 'h2',
          'author': 'span.author',
        },
      });

      expect(source.bookSourceUrl, 'https://example.com');
      expect(source.ruleSearch, isNotNull);
      expect(source.ruleSearch!.bookList, 'div.item');
      expect(source.ruleSearch!.name, 'h2');
      expect(source.ruleSearch!.author, 'span.author');
    });

    test('嵌套规则对象：camelCase 输入同样能解析', () {
      final source = BookSource.fromJson({
        'bookSourceUrl': 'https://example.com',
        'bookSourceName': '测试书源',
        'ruleSearch': {
          'bookList': 'div.item',
          'name': 'h2',
        },
      });

      expect(source.bookSourceUrl, 'https://example.com');
      expect(source.ruleSearch, isNotNull);
      expect(source.ruleSearch!.bookList, 'div.item');
    });
  });

  group('RssParserDefault - 非 feed 内容（源仓库这类无规则源）', () {
    // 复现：http://yckceo.vip 无列表规则，地址返回普通网页，
    // 严格 XML 解析报 `Expected </link>, but found </head>`，
    // 整个订阅源「打不开」。
    const htmlPage = r'''
<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <link rel="stylesheet" href="/style.css">
    <title>源仓库</title>
</head>
<body>
    <h1>源仓库</h1>
</body>
</html>
''';

    test('HTML 页面返回空列表而不是抛异常', () {
      final (articles, nextUrl) = RssParserDefault.parseXML(
        sortName: '',
        xml: htmlPage,
        sourceUrl: 'http://yckceo.vip',
      );
      expect(articles, isEmpty);
      expect(nextUrl, isNull);
    });

    test('空内容同样返回空列表', () {
      final (articles, _) = RssParserDefault.parseXML(
        sortName: '',
        xml: '   ',
        sourceUrl: 'http://yckceo.vip',
      );
      expect(articles, isEmpty);
    });

    test('裸 & 的 feed 仍能解析（清洗后重试）', () {
      const feed = '''
<rss version="2.0">
  <channel>
    <item>
      <title>A & B</title>
      <link>https://example.com/1</link>
    </item>
  </channel>
</rss>
''';
      final (articles, _) = RssParserDefault.parseXML(
        sortName: '分类',
        xml: feed,
        sourceUrl: 'https://example.com',
      );
      expect(articles, hasLength(1));
      expect(articles.first.title, contains('A'));
    });
  });
}
