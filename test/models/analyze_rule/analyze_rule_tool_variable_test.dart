import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/rss_article.dart';
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart';

/// AnalyzeRule.get/put 的变量存取回归
///
/// 背景：这两处此前经 `(_ruleData as dynamic)` 取成员，dynamic 让编译器
/// 无法校验成员是否真的存在，于是两个问题一直潜伏：
///
///   1. `get('bookName')` 写成 `(_ruleData as dynamic).name`。只有 Book 与
///      SearchBook 有 `name` 字段，RssArticle / BookChapter / RuleData 都没有
///      —— 对它们取 `name` 会抛 NoSuchMethodError。也就是说 RSS 规则里
///      一旦引用 `bookName` 就会崩。
///   2. `put()` / `get()` 里同一对象同一方法被调了两次（dynamic 一次、
///      强类型一次），纯属冗余。
void main() {
  group('get(bookName) 按类型取，不因缺少 name 而抛异常', () {
    test('Book 有 name —— 返回书名', () {
      final rule = AnalyzeRule(ruleData: Book(name: '书名一'));
      expect(rule.get('bookName'), '书名一');
    });

    test('RssArticle 没有 name —— 返回空串而非抛异常', () {
      final rule = AnalyzeRule(ruleData: RssArticle(title: '标题一'));
      // 修复前这一句会抛 NoSuchMethodError
      expect(() => rule.get('bookName'), returnsNormally);
      expect(rule.get('bookName'), '');
    });

    test('未设置 ruleData 时也不抛异常', () {
      final rule = AnalyzeRule(ruleData: null);
      expect(() => rule.get('bookName'), returnsNormally);
    });
  });

  group('put/get 变量存取', () {
    test('RssArticle 上存入后可取回', () {
      final rule = AnalyzeRule(ruleData: RssArticle(title: '标题一'));
      rule.put('myKey', 'myValue');
      expect(rule.get('myKey'), 'myValue');
    });

    // 这里不测 Book 的 put/get：Book.putVariable 对短值也会调
    // _putBigVariable(key, null) 清理可能残留的大变量（见 book.dart:351-355），
    // 因此必须先初始化 RuleBigDataHelp，而那是应用启动时做的事，
    // 在单测里初始化会往真实目录写文件。故只用 RssArticle 覆盖存取链路。

    test('未存入的键返回空串', () {
      final rule = AnalyzeRule(ruleData: RssArticle(title: '标题一'));
      expect(rule.get('notExist'), '');
    });
  });
}
