import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/data/entities/rss_article.dart';
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart';
import 'package:legava/models/analyze_rule/review_rule_parser.dart';

import '../../helpers/test_setup.dart';

/// `AnalyzeRule.setLocal`（对应上游 `localBindings`）
///
/// 段评把 paraIndex/paraData/page 当「局部变量」注入：优先级最高、
/// 不落库。此前是直接 `book.putVariable`，会把页码这类一次性参数写进
/// 书籍变量表并随书籍持久化。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setupDllPath);

  group('setLocal 优先级', () {
    test('局部变量优先于 ruleData', () {
      final chapter = BookChapter(title: '第1章')
        ..putVariable('paraIndex', '来自章节');
      final rule = AnalyzeRule(ruleData: chapter)..setLocal('paraIndex', '7');

      expect(rule.get('paraIndex'), '7');
    });

    test('未设置时回落到 ruleData 变量', () {
      final chapter = BookChapter(title: '第1章')..putVariable('paraData', 'k1');
      final rule = AnalyzeRule(ruleData: chapter);

      expect(rule.get('paraData'), 'k1');
    });
  });

  group('put 只写第一个非空对象', () {
    test('有章节时不写 ruleData 变量表', () {
      final article = RssArticle(title: '标题一');
      final chapter = BookChapter(title: '第1章');
      final rule = AnalyzeRule(ruleData: article)..setChapter(chapter);

      rule.put('token', 'abc');

      expect(chapter.getVariable('token'), 'abc');
      expect(
        article.getVariable('token'),
        isEmpty,
        reason: '章节级变量不应复制进书籍/文章变量表并持久化',
      );
    });

    test('没有章节时写 ruleData 变量表', () {
      final article = RssArticle(title: '标题一');
      final rule = AnalyzeRule(ruleData: article);

      rule.put('token', 'abc');

      expect(article.getVariable('token'), 'abc');
    });
  });

  group('JS bindings 注入局部变量', () {
    test('paraIndex / paraData / page 可见，page 为数字', () {
      final chapter = BookChapter(title: '第1章');
      final rule = AnalyzeRule(ruleData: chapter)
        ..setChapter(chapter)
        ..setLocals({'paraIndex': '3', 'paraData': 'k1', 'page': '2'});

      expect(rule.evalJS('paraIndex').toString(), '3');
      expect(rule.evalJS('paraData').toString(), 'k1');
      // 上游 page 会 toIntOrNull 后注入
      expect(rule.evalJS('typeof page').toString(), 'number');
      expect(rule.evalJS('page + 1').toString(), '3');
    });

    test('chapter 绑定可用（段评规则常用 chapter.title）', () {
      final chapter = BookChapter(title: '第1章');
      final rule = AnalyzeRule(ruleData: chapter)..setChapter(chapter);

      expect(rule.evalJS('chapter.title').toString(), '第1章');
    });
  });

  group('段评解析使用局部变量', () {
    test('@js: 规则里能取到 paraIndex / page / chapter', () async {
      const body = '<div class="item"><span class="name">张三</span></div>';
      final rule = ReviewRule(
        detailListRule: '.item',
        detailNameRule: '.name@text',
        detailIdRule: '@js:chapter.title',
        detailContentRule: '@js:paraIndex + "/" + page + "/" + paraData',
      );

      final page = await ReviewRuleParser.parseDetailPage(
        body: body,
        rule: rule,
        nextPageRule: null,
        baseUrl: 'https://example.com/book/1',
        source: BookSource(
          bookSourceUrl: 'https://example.com',
          bookSourceName: '段评测试源',
        ),
        book: Book(name: '书名一'),
        chapter: BookChapter(title: '第1章'),
        paraIndex: '5',
        paraData: 'k1',
        page: '2',
      );

      expect(page.items, hasLength(1));
      expect(page.items.first.name, '张三');
      expect(page.items.first.id, '第1章');
      expect(page.items.first.content, '5/2/k1');
    });
  });
}
