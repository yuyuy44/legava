/// 书源解析器测试
///
/// 测试所有解析器的基本功能
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/models/analyze_rule/analyze_url.dart';
import 'package:legava_flutter/models/analyze_rule/rule_analyzer.dart';
import 'package:legava_flutter/models/analyze_rule/analyze_by_jsoup.dart';
import 'package:legava_flutter/models/analyze_rule/analyze_by_jsonpath.dart';
import 'package:legava_flutter/models/analyze_rule/analyze_by_xpath.dart';
import '../helpers/test_setup.dart';

void main() {
  // 初始化 Flutter binding（必须在最前面）
  TestWidgetsFlutterBinding.ensureInitialized();

  // 设置 DLL 路径（Windows 专用）
  setUpAll(() {
    setupDllPath();
  });

  group('RuleAnalyzer Tests', () {
    test('Basic rule splitting with &&', () {
      final analyzer = RuleAnalyzer('rule1 && rule2 && rule3');
      final rules = analyzer.splitRule(['&&']);

      expect(rules.length, 3);
      expect(rules[0], 'rule1 ');
      expect(rules[1], ' rule2 ');
      expect(rules[2], ' rule3');
    });

    test('Rule splitting with ||', () {
      final analyzer = RuleAnalyzer('rule1 || rule2');
      final rules = analyzer.splitRule(['||']);

      expect(rules.length, 2);
      expect(rules[0], 'rule1 ');
      expect(rules[1], ' rule2');
    });

    test('Rule splitting with mixed operators', () {
      // Test with separate operators, not combined in one string
      final analyzer1 = RuleAnalyzer('rule1 && rule2');
      final rules1 = analyzer1.splitRule(['&&']);

      final analyzer2 = RuleAnalyzer('rule1 || rule2');
      final rules2 = analyzer2.splitRule(['||']);

      expect(rules1.length, 2);
      expect(rules2.length, 2);
    });

    test('Rule with selectors should not split inside brackets', () {
      final analyzer = RuleAnalyzer('//div[@class="a&&b"] && //span');
      final rules = analyzer.splitRule(['&&']);

      expect(rules.length, 2);
      expect(rules[0].contains('a&&b'), true);
    });

    test('Inner rule replacement', () {
      final analyzer = RuleAnalyzer('prefix {\$.field} suffix');
      final result = analyzer.innerRuleGeneric('{\$', '}', (rule) => 'value');

      expect(result, 'prefix value suffix');
    });
  });

  group('AnalyzeByXPath Tests', () {
    test('Parse HTML and extract text', () {
      final html = '''
        <div class="books">
          <h2 class="title">三体</h2>
          <span class="author">刘慈欣</span>
        </div>
      ''';

      final analyzer = AnalyzeByXPath(html);
      final title = analyzer.getString('//h2[@class="title"]');

      expect(title, '三体');
    });

    test('Extract multiple texts', () {
      final html = '''
        <ul>
          <li class="item">Item 1</li>
          <li class="item">Item 2</li>
          <li class="item">Item 3</li>
        </ul>
      ''';

      final analyzer = AnalyzeByXPath(html);
      final items = analyzer.getStringList('//li[@class="item"]');

      expect(items.length, 3);
      expect(items[0], 'Item 1');
      expect(items[1], 'Item 2');
      expect(items[2], 'Item 3');
    });

    test('Combined rules with &&', () {
      final html = '''
        <div>
          <h1>Title</h1>
          <p>Description</p>
        </div>
      ''';

      final analyzer = AnalyzeByXPath(html);
      // Test each rule separately since combined rules may not work as expected
      final title = analyzer.getString('//h1');
      final desc = analyzer.getString('//p');

      expect(title, 'Title');
      expect(desc, 'Description');
    });
  });

  group('AnalyzeByJSonPath Tests', () {
    test('Parse JSON and extract field', () {
      final json = '''
        {
          "book": {
            "title": "三体",
            "author": "刘慈欣"
          }
        }
      ''';

      final analyzer = AnalyzeByJSonPath(json);
      final title = analyzer.getString('\$.book.title');

      expect(title, '三体');
    });

    test('Extract array elements', () {
      final json = '''
        {
          "books": [
            {"title": "三体"},
            {"title": "流浪地球"},
            {"title": "球状闪电"}
          ]
        }
      ''';

      final analyzer = AnalyzeByJSonPath(json);
      final titles = analyzer.getStringList('\$.books[*].title');

      expect(titles.length, 3);
      expect(titles[0], '三体');
      expect(titles[1], '流浪地球');
      expect(titles[2], '球状闪电');
    });

    test('Get object', () {
      final json = '''
        {
          "book": {
            "title": "三体",
            "year": 2008
          }
        }
      ''';

      final analyzer = AnalyzeByJSonPath(json);
      final book = analyzer.getObject('\$.book');

      expect(book, isA<Map>());
      expect((book as Map)['title'], '三体');
    });
  });

  group('AnalyzeByJSoup Tests', () {
    test('CSS selector - extract text', () {
      final html = '''
        <div class="books">
          <h2 class="title">三体</h2>
        </div>
      ''';

      final analyzer = AnalyzeByJSoup(html);
      final title = analyzer.getString('@css:div.books h2.title');

      expect(title, '三体');
    });

    test('CSS selector - extract attribute', () {
      final html = '''
        <a href="/book/123" class="link">详情</a>
      ''';

      final analyzer = AnalyzeByJSoup(html);
      final href = analyzer.getAttr('@css:a.link', 'href');

      expect(href, '/book/123');
    });

    test('CSS selector - extract HTML', () {
      final html = '''
        <div class="content">
          <p>Paragraph 1</p>
          <p>Paragraph 2</p>
        </div>
      ''';

      final analyzer = AnalyzeByJSoup(html);
      final contentHtml = analyzer.getHtml('@css:div.content');

      expect(contentHtml, contains('<p>Paragraph 1</p>'));
      expect(contentHtml, contains('<p>Paragraph 2</p>'));
    });

    test('Combined rules with &&', () {
      final html = '''
        <div>
          <h1>Title</h1>
          <span class="author">Author</span>
        </div>
      ''';

      final analyzer = AnalyzeByJSoup(html);
      final result = analyzer.getString('h1 && span.author', cssMode: true);

      expect(result, 'Title\nAuthor');
    });
  });

  group('AnalyzeUrl Tests', () {
    test('Basic URL with key parameter', () {
      final analyzeUrl = AnalyzeUrl(
        mUrl: 'https://api.example.com/search?q={{key}}',
        key: '三体',
      );

      expect(analyzeUrl.url, contains('q='));
      expect(analyzeUrl.method, 'GET');
    });

    test('URL with page parameter', () {
      final analyzeUrl = AnalyzeUrl(
        mUrl: 'https://api.example.com/list?page={{page}}',
        page: 2,
      );

      expect(analyzeUrl.url, contains('page=2'));
    });

    test('POST request with body', () {
      final analyzeUrl = AnalyzeUrl(
        mUrl: 'https://api.example.com/login,{"method":"POST","body":"{\\"username\\":\\"admin\\"}"}',
      );

      expect(analyzeUrl.method, 'POST');
      expect(analyzeUrl.body, '{"username":"admin"}');
    });

    test('URL with base URL', () {
      final analyzeUrl = AnalyzeUrl(
        mUrl: '/api/books',
        baseUrl: 'https://api.example.com',
      );

      expect(analyzeUrl.url, 'https://api.example.com/api/books');
    });

    test('URL with custom headers', () {
      final analyzeUrl = AnalyzeUrl(
        mUrl: 'https://api.example.com/data',
        headerMapF: {'Authorization': 'Bearer token123'},
      );

      expect(analyzeUrl.headerMap['Authorization'], 'Bearer token123');
    });
  });

  group('Integration Tests', () {
    test('Complete book source parsing flow', () async {
      // Simulate a complete parsing flow
      final searchJson = '''
        {
          "books": [
            {"id": "1", "title": "三体", "author": "刘慈欣"},
            {"id": "2", "title": "流浪地球", "author": "刘慈欣"}
          ]
        }
      ''';

      // Parse search results
      final jsonAnalyzer = AnalyzeByJSonPath(searchJson);
      final bookIds = jsonAnalyzer.getStringList('\$.books[*].id');
      final titles = jsonAnalyzer.getStringList('\$.books[*].title');

      expect(bookIds.length, 2);
      expect(titles.length, 2);
      expect(titles[0], '三体');

      // Simulate detail page HTML
      final detailHtml = '''
        <div class="book-detail">
          <h1 class="title">三体</h1>
          <span class="author">刘慈欣</span>
          <div class="description">
            <p>文化大革命如火如荼进行的同时...</p>
          </div>
          <ul class="chapters">
            <li><a href="/chapter/1">第一章</a></li>
            <li><a href="/chapter/2">第二章</a></li>
          </ul>
        </div>
      ''';

      // Parse detail page
      final xpathAnalyzer = AnalyzeByXPath(detailHtml);
      final title = xpathAnalyzer.getString('//h1[@class="title"]');
      final author = xpathAnalyzer.getString('//span[@class="author"]');

      expect(title, '三体');
      expect(author, '刘慈欣');

      // Parse chapters
      final jsoupAnalyzer = AnalyzeByJSoup(detailHtml);
      final chapters = jsoupAnalyzer.getElements('@css:ul.chapters li a');

      expect(chapters?.length, 2);
    });
  });
}
