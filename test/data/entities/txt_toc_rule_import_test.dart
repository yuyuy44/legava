// TXT 目录规则导入比较的回归测试
//
// 背景：`TxtTocRule` 的相等性只看 id（Room/Drift 的实体语义）。导入预览若用
// `rule != existingRule` 判断「是否更新」，同 id 的两条记录永远相等，
// 内容改过的规则会被当成「已存在」跳过。
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/txt_toc_rule.dart';

void main() {
  TxtTocRule rule({
    int id = 1,
    String name = '默认',
    String pattern = r'^\s*第[0-9]+章',
    String replacement = '',
    String? example = '第一章 开端',
    int serialNumber = 1,
    bool enable = true,
  }) =>
      TxtTocRule(
        id: id,
        name: name,
        rule: pattern,
        replacement: replacement,
        example: example,
        serialNumber: serialNumber,
        enable: enable,
      );

  group('TxtTocRule.hasSameImportContent', () {
    test('同 id 同内容 → 视为相同', () {
      expect(rule().hasSameImportContent(rule()), isTrue);
    });

    test('null → 视为不同（新增）', () {
      expect(rule().hasSameImportContent(null), isFalse);
    });

    test('同 id 但规则内容变了 → 视为不同（更新）', () {
      expect(rule().hasSameImportContent(rule(pattern: r'^\s*第[0-9]+节')),
          isFalse);
    });

    test('同 id 但净化脚本变了 → 视为不同', () {
      expect(
        rule().hasSameImportContent(rule(replacement: 'result.trim()')),
        isFalse,
      );
    });

    test('同 id 但名称/示例/序号/启用状态变了 → 视为不同', () {
      expect(rule().hasSameImportContent(rule(name: '改名')), isFalse);
      expect(rule().hasSameImportContent(rule(example: '第二章 变')), isFalse);
      expect(rule().hasSameImportContent(rule(serialNumber: 2)), isFalse);
      expect(rule().hasSameImportContent(rule(enable: false)), isFalse);
    });

    test('实体相等性仍然只看 id（导入比较必须另用 hasSameImportContent）', () {
      // 这条锁住的是「为什么不能用 == 判断更新」
      expect(rule(), equals(rule(pattern: '完全不同的规则')));
    });
  });
}
