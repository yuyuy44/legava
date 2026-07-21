import 'package:test/test.dart';
import 'package:legava_flutter/data/entities/replace_rule.dart';

void main() {
  group('ReplaceRule', () {
    test('default constructor values', () {
      final rule = ReplaceRule(id: 1);
      expect(rule.id, 1);
      expect(rule.name, '');
      expect(rule.group, isNull);
      expect(rule.pattern, '');
      expect(rule.replacement, '');
      expect(rule.scope, isNull);
      expect(rule.scopeTitle, false);
      expect(rule.scopeContent, true);
      expect(rule.excludeScope, isNull);
      expect(rule.isEnabled, true);
      expect(rule.isRegex, true);
      expect(rule.timeoutMillisecond, 3000);
      expect(rule.order, -2147483648);
    });

    test('custom constructor values', () {
      final rule = ReplaceRule(
        id: 100,
        name: '测试规则',
        group: '默认',
        pattern: r'\d+',
        replacement: 'NUM',
        scope: 'title',
        scopeTitle: true,
        scopeContent: false,
        isEnabled: false,
        isRegex: true,
        timeoutMillisecond: 5000,
        order: 1,
      );
      expect(rule.id, 100);
      expect(rule.name, '测试规则');
      expect(rule.pattern, r'\d+');
      expect(rule.replacement, 'NUM');
      expect(rule.scopeTitle, true);
      expect(rule.scopeContent, false);
      expect(rule.isEnabled, false);
    });

    test('auto-generated id uses timestamp', () {
      final before = DateTime.now().millisecondsSinceEpoch;
      final rule = ReplaceRule();
      final after = DateTime.now().millisecondsSinceEpoch;
      expect(rule.id, greaterThanOrEqualTo(before));
      expect(rule.id, lessThanOrEqualTo(after));
    });

    test('getDisplayNameGroup without group', () {
      final rule = ReplaceRule(id: 1, name: '测试');
      expect(rule.getDisplayNameGroup(), '测试');
    });

    test('getDisplayNameGroup with group', () {
      final rule = ReplaceRule(id: 1, name: '测试', group: '默认');
      expect(rule.getDisplayNameGroup(), '测试 (默认)');
    });

    test('isValid with empty pattern returns false', () {
      final rule = ReplaceRule(id: 1, pattern: '');
      expect(rule.isValid(), false);
    });

    test('isValid with valid regex pattern returns true', () {
      final rule = ReplaceRule(id: 1, pattern: r'\d+');
      expect(rule.isValid(), true);
    });

    test('isValid with invalid regex pattern returns false', () {
      final rule = ReplaceRule(id: 1, pattern: '[invalid', isRegex: true);
      expect(rule.isValid(), false);
    });

    test('isValid with non-regex pattern returns true', () {
      final rule = ReplaceRule(id: 1, pattern: 'simple', isRegex: false);
      expect(rule.isValid(), true);
    });

    test('isValid with trailing pipe returns false', () {
      final rule = ReplaceRule(id: 1, pattern: 'test|', isRegex: true);
      expect(rule.isValid(), false);
    });

    test('isValid with escaped trailing pipe returns true', () {
      final rule = ReplaceRule(id: 1, pattern: r'test\|', isRegex: true);
      expect(rule.isValid(), true);
    });

    test('getValidTimeoutMillisecond returns value when positive', () {
      final rule = ReplaceRule(id: 1, timeoutMillisecond: 5000);
      expect(rule.getValidTimeoutMillisecond(), 5000);
    });

    test('getValidTimeoutMillisecond returns 3000 when zero', () {
      final rule = ReplaceRule(id: 1, timeoutMillisecond: 0);
      expect(rule.getValidTimeoutMillisecond(), 3000);
    });

    test('getValidTimeoutMillisecond returns 3000 when negative', () {
      final rule = ReplaceRule(id: 1, timeoutMillisecond: -100);
      expect(rule.getValidTimeoutMillisecond(), 3000);
    });

    test('regex getter returns compiled RegExp', () {
      final rule = ReplaceRule(id: 1, pattern: r'\d+');
      final regex = rule.regex;
      expect(regex, isA<RegExp>());
      expect(regex.hasMatch('123'), true);
      expect(regex.hasMatch('abc'), false);
    });

    test('regex getter caches compiled RegExp', () {
      final rule = ReplaceRule(id: 1, pattern: r'\d+');
      final regex1 = rule.regex;
      final regex2 = rule.regex;
      expect(identical(regex1, regex2), true);
    });

    test('checkValid throws on invalid rule', () {
      final rule = ReplaceRule(id: 1, pattern: '');
      expect(() => rule.checkValid(), throwsException);
    });

    test('checkValid does not throw on valid rule', () {
      final rule = ReplaceRule(id: 1, pattern: r'\d+');
      expect(() => rule.checkValid(), returnsNormally);
    });

    test('equality based on id', () {
      final rule1 = ReplaceRule(id: 1, name: 'A');
      final rule2 = ReplaceRule(id: 1, name: 'B');
      final rule3 = ReplaceRule(id: 2, name: 'A');
      expect(rule1 == rule2, true);
      expect(rule1 == rule3, false);
    });

    test('copyWith preserves values', () {
      final rule = ReplaceRule(id: 1, name: '测试', pattern: r'\d+');
      final copied = rule.copyWith(name: '新名称');
      expect(copied.id, 1);
      expect(copied.name, '新名称');
      expect(copied.pattern, r'\d+');
    });

    test('toJson fromJson round-trip', () {
      final rule = ReplaceRule(
        id: 1,
        name: '测试规则',
        pattern: r'\d+',
        replacement: 'NUM',
        isRegex: true,
        isEnabled: true,
      );
      final json = rule.toJson();
      final restored = ReplaceRule.fromJson(json);
      expect(restored.name, rule.name);
      expect(restored.pattern, rule.pattern);
      expect(restored.replacement, rule.replacement);
      expect(restored.isRegex, rule.isRegex);
      expect(restored.isEnabled, rule.isEnabled);
    });
  });
}
