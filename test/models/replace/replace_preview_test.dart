import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/replace_rule.dart';
import 'package:legava/models/replace/replace_preview.dart';

/// 替换预览测试（对应上游 ReplacePreview）
void main() {
  group('normalizeSample', () {
    test('去首尾空白', () {
      expect(ReplacePreview.normalizeSample('  文本  '), '文本');
    });

    test('超长截断到上限', () {
      final long = 'a' * (maxPreviewSampleLength + 500);
      expect(
        ReplacePreview.normalizeSample(long).length,
        maxPreviewSampleLength,
      );
    });
  });

  group('apply 非正则', () {
    test('普通字符串全部替换', () async {
      final rule = ReplaceRule(
        pattern: '广告',
        replacement: '',
        isRegex: false,
      );
      expect(await ReplacePreview.apply(rule, '广告正文广告'), '正文');
    });

    test('替换串转义换行', () async {
      final rule = ReplaceRule(
        pattern: '|',
        replacement: r'\n',
        isRegex: false,
      );
      expect(await ReplacePreview.apply(rule, 'a|b'), 'a\nb');
    });
  });

  group('apply 正则', () {
    test(r'捕获组 $1 引用', () async {
      final rule = ReplaceRule(
        pattern: r'第(\d+)章',
        replacement: r'[$1]',
      );
      expect(await ReplacePreview.apply(rule, '第12章 第3章'), '[12] [3]');
    });

    test(r'捕获组 \1 引用', () async {
      final rule = ReplaceRule(
        pattern: r'(\w+)@(\w+)',
        replacement: r'$2:$1',
      );
      expect(await ReplacePreview.apply(rule, 'a@b'), 'b:a');
    });

    test(r'命名捕获组 ${name}', () async {
      final rule = ReplaceRule(
        pattern: r'(?<num>\d+)',
        replacement: r'#${num}',
      );
      expect(await ReplacePreview.apply(rule, 'x1y22'), 'x#1y#22');
    });

    test('Java 内联标志 (?i) 可用', () async {
      final rule = ReplaceRule(
        pattern: r'(?i)ad',
        replacement: '',
      );
      expect(await ReplacePreview.apply(rule, 'ADad'), '');
    });

    test('无匹配保持原文', () async {
      final rule = ReplaceRule(pattern: r'xyz', replacement: 'X');
      expect(await ReplacePreview.apply(rule, 'abc'), 'abc');
    });

    test('非法正则抛 invalidRegex', () async {
      final rule = ReplaceRule(pattern: r'([', replacement: '');
      await expectLater(
        ReplacePreview.apply(rule, 'abc'),
        throwsA(
          isA<ReplacePreviewException>().having(
            (e) => e.reason,
            'reason',
            ReplacePreviewError.invalidRegex,
          ),
        ),
      );
    });

    test('空样例或空 pattern 原样返回', () async {
      final rule = ReplaceRule(pattern: '', replacement: 'x');
      expect(await ReplacePreview.apply(rule, 'abc'), 'abc');
      final rule2 = ReplaceRule(pattern: 'a', replacement: 'x');
      expect(await ReplacePreview.apply(rule2, '   '), '');
    });
  });

  group('生效范围', () {
    test('默认只作用于正文', () {
      final rule = ReplaceRule();
      expect(ReplacePreview.appliesToTitle(rule), false);
      expect(ReplacePreview.appliesToContent(rule), true);
      expect(ReplacePreview.scopeLabels(rule), ['replace_scope_content']);
    });

    test('标题 + 正文', () {
      final rule = ReplaceRule(scopeTitle: true, scopeContent: true);
      expect(
        ReplacePreview.scopeLabels(rule),
        ['replace_scope_title', 'replace_scope_content'],
      );
    });

    test('都不勾选时给出 none', () {
      final rule = ReplaceRule(scopeTitle: false, scopeContent: false);
      expect(ReplacePreview.scopeLabels(rule), ['replace_scope_none']);
    });
  });
}
