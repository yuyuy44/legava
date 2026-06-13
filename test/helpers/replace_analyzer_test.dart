import 'dart:convert';
import 'package:test/test.dart';
import 'package:legado_flutter/helpers/replace_analyzer.dart';
import 'package:legado_flutter/data/entities/replace_rule.dart';

void main() {
  group('ReplaceAnalyzer', () {
    group('jsonToReplaceRule', () {
      test('parses valid JSON with pattern', () {
        final json = jsonEncode({
          'pattern': r'\d+',
          'replacement': 'NUM',
          'name': '数字替换',
          'isRegex': true,
          'isEnabled': true,
        });
        final result = ReplaceAnalyzer.jsonToReplaceRule(json);
        expect(result.isSuccess, true);
        expect(result.value!.pattern, r'\d+');
        expect(result.value!.replacement, 'NUM');
        expect(result.value!.name, '数字替换');
      });

      test('returns error for empty JSON', () {
        final result = ReplaceAnalyzer.jsonToReplaceRule('');
        expect(result.isSuccess, false);
      });

      test('returns error for JSON without pattern', () {
        final json = jsonEncode({'name': 'test'});
        final result = ReplaceAnalyzer.jsonToReplaceRule(json);
        expect(result.isSuccess, false);
      });

      test('returns error for empty pattern', () {
        final json = jsonEncode({'pattern': ''});
        final result = ReplaceAnalyzer.jsonToReplaceRule(json);
        expect(result.isSuccess, false);
      });
    });

    group('jsonToReplaceRules', () {
      test('parses valid JSON array', () {
        final json = jsonEncode([
          {'pattern': r'\d+', 'replacement': 'NUM', 'name': '数字替换'},
          {'pattern': 'abc', 'replacement': 'xyz', 'name': '字母替换'},
        ]);
        final result = ReplaceAnalyzer.jsonToReplaceRules(json);
        expect(result.isSuccess, true);
        expect(result.value!.length, 2);
        expect(result.value![0].pattern, r'\d+');
        expect(result.value![1].pattern, 'abc');
      });

      test('returns error for invalid JSON', () {
        final result = ReplaceAnalyzer.jsonToReplaceRules('not json');
        expect(result.isSuccess, false);
      });

      test('returns error for non-array JSON', () {
        final json = jsonEncode({'pattern': r'\d+'});
        final result = ReplaceAnalyzer.jsonToReplaceRules(json);
        expect(result.isSuccess, false);
      });

      test('skips rules with empty pattern', () {
        final json = jsonEncode([
          {'pattern': r'\d+', 'replacement': 'NUM', 'name': '有效'},
          {'pattern': '', 'name': '无效'},
        ]);
        final result = ReplaceAnalyzer.jsonToReplaceRules(json);
        expect(result.isSuccess, true);
        expect(result.value!.length, 1);
      });

      test('returns empty list for empty array', () {
        final result = ReplaceAnalyzer.jsonToReplaceRules('[]');
        expect(result.isSuccess, true);
        expect(result.value!, []);
      });
    });
  });

  group('Result (ReplaceAnalyzer)', () {
    test('success result', () {
      final result = Result.success(42);
      expect(result.isSuccess, true);
      expect(result.value, 42);
    });

    test('error result', () {
      final result = Result<int>.error('error message');
      expect(result.isSuccess, false);
      expect(result.error, 'error message');
    });

    test('getOrThrow returns value on success', () {
      final result = Result.success('hello');
      expect(result.getOrThrow(), 'hello');
    });

    test('getOrThrow throws on error', () {
      final result = Result<int>.error('error');
      expect(() => result.getOrThrow(), throwsException);
    });

    test('getOrElse returns value on success', () {
      final result = Result.success(42);
      expect(result.getOrElse(0), 42);
    });

    test('getOrElse returns default on error', () {
      final result = Result<int>.error('error');
      expect(result.getOrElse(0), 0);
    });
  });
}
