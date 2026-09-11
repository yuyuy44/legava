import 'package:flutter_test/flutter_test.dart';

import 'package:legava_flutter/data/app_database.dart';
import 'package:legava_flutter/data/entities/book.dart';
import 'package:legava_flutter/data/entities/book_chapter.dart';
import 'package:legava_flutter/data/entities/replace_rule.dart';
import 'package:legava_flutter/helpers/book/content_processor.dart';
import 'package:legava_flutter/helpers/config/read_book_config.dart';

import '../../test_helper.dart';

/// 替换规则「应用逻辑」单测。
///
/// 直接驱动 [ContentProcessor.getContent]（生产真实路径，内存库），验证：
///   - 普通文本替换（pattern 非正则）生效；
///   - 正则替换生效（\s+ 折叠多余空白）；
///   - 禁用规则（isEnabled=false）被跳过；
///   - 仅标题作用域（scopeContent=false）的规则不作用于正文；
///   - effectiveReplaceRules 只包含实际改变内容的规则。
///
/// 注：[ReadBookConfig] 在测试中走 fallback 默认配置（paragraphIndent 等可用），
/// 不影响替换结果断言。
void main() {
  setUp(setUpTestEnv);
  tearDown(tearDownTestEnv);

  test('ContentProcessor 应用内容替换规则（正则/普通/禁用/作用域）', () async {
    // 全局内容规则：scope 为空 -> 任意书命中（DAO 按 isEnabled & scopeContent 过滤）
    // 注意：必须显式不同 id，否则同一毫秒生成的默认 id 相同，
    // insertAllOnConflictUpdate 会把多条规则 upsert 成一条。
    final plainRule = ReplaceRule(
      id: 1,
      name: '去广告',
      pattern: '广告',
      replacement: '',
      isRegex: false,
      scopeContent: true,
      scopeTitle: false,
      isEnabled: true,
    );
    final regexRule = ReplaceRule(
      id: 2,
      name: '净化空格',
      pattern: r'\s+',
      replacement: ' ',
      isRegex: true,
      scopeContent: true,
      scopeTitle: false,
      isEnabled: true,
    );
    // 禁用规则：不应生效
    final disabledRule = ReplaceRule(
      id: 3,
      name: '禁用规则',
      pattern: 'XYZ',
      replacement: 'ABC',
      isRegex: false,
      scopeContent: true,
      isEnabled: false,
    );
    // 仅标题作用域：不应作用于正文
    final titleOnlyRule = ReplaceRule(
      id: 4,
      name: '标题规则',
      pattern: '标题',
      replacement: 'TITLE',
      isRegex: false,
      scopeContent: false,
      scopeTitle: true,
      isEnabled: true,
    );

    await appDb.replaceRuleDao.insertReplaceRule(
      replaceRulesList: [plainRule, regexRule, disabledRule, titleOnlyRule],
    );

    final book = Book(
      bookUrl: 'test-url',
      name: '测试书',
      origin: 'test-origin',
      // 显式开启替换规则，避免依赖 AppConfig 默认值
      readConfig: ReadConfig(useReplaceRule: true),
    );
    final chapter = BookChapter(title: '第一章');
    const raw = '这是一段广告。\nXYZ  多余的   空格\n标题不在这里替换';

    ContentProcessor.clearCache();
    final processor = await ContentProcessor.getAsync(book);
    final result = await processor.getContent(
      book,
      chapter,
      raw,
      includeTitle: false,
      useReplace: true,
      chineseConvert: false,
      reSegment: false,
    );

    final text = result.textList.join('\n');

    // 普通替换生效：广告 -> 空
    expect(text, isNot(contains('广告')));
    // 正则替换生效：连续空白被折叠为单空格（无 ASCII 三段空格）
    expect(text, isNot(contains('   ')));
    // 禁用规则不生效：XYZ 原样保留
    expect(text, contains('XYZ'));
    // 仅标题作用域规则不作用于正文：标题 原样保留
    expect(text, contains('标题'));

    // effectiveReplaceRules 只包含实际改变内容的规则
    final names =
        (result.effectiveReplaceRules ?? []).map((r) => r.name).toList();
    expect(names, contains('去广告'));
    expect(names, contains('净化空格'));
    expect(names, isNot(contains('禁用规则')));
    expect(names, isNot(contains('标题规则')));
  });

  test('ContentProcessor：关闭 useReplace 时不做任何替换', () async {
    await appDb.replaceRuleDao.insertReplaceRule(
      replaceRulesList: [
        ReplaceRule(
          name: '去广告',
          pattern: '广告',
          replacement: '',
          isRegex: false,
          scopeContent: true,
          isEnabled: true,
        ),
      ],
    );

    final book = Book(
      bookUrl: 'test-url-2',
      name: '测试书2',
      origin: 'test-origin-2',
      readConfig: ReadConfig(useReplaceRule: true),
    );
    final chapter = BookChapter(title: '第一章');

    ContentProcessor.clearCache();
    final processor = await ContentProcessor.getAsync(book);
    final result = await processor.getContent(
      book,
      chapter,
      '一段广告内容',
      includeTitle: false,
      useReplace: false, // 关闭替换
      chineseConvert: false,
      reSegment: false,
    );

    // 关闭替换时原文保持不变
    expect(result.textList.join('\n'), contains('广告'));
    // useReplace=false 时替换逻辑被整体跳过，effectiveReplaceRules 保持为 null
    expect(result.effectiveReplaceRules, isNull);
  });
}
