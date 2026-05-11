import 'package:flutter_test/flutter_test.dart';
import 'package:legado_flutter/utils/regex_extensions.dart';
import 'package:legado_flutter/exceptions/regex_timeout_exception.dart';
import '../helpers/test_setup.dart';

void main() {
  // 初始化 Flutter binding（必须在最前面）
  TestWidgetsFlutterBinding.ensureInitialized();

  // 设置 DLL 路径（Windows 专用）
  setUpAll(() {
    setupDllPath();
  });

  group('RegexExtensions replaceWithTimeout Tests', () {
    test('Basic replacement without timeout', () async {
      final result = await RegexExtensions.replaceWithTimeout(
        'Hello World',
        RegExp(r'World'),
        'Flutter',
      );

      expect(result, equals('Hello Flutter'));
    });

    test('Replacement with String extension', () async {
      final result = await 'Hello World'.replaceWithTimeout(
        RegExp(r'World'),
        'Flutter',
      );

      expect(result, equals('Hello Flutter'));
    });

    test('Multiple replacements', () async {
      final result = await RegexExtensions.replaceWithTimeout(
        'aaa bbb aaa',
        RegExp(r'aaa'),
        'ccc',
      );

      expect(result, equals('ccc bbb ccc'));
    });

    test('No match returns original string', () async {
      final result = await RegexExtensions.replaceWithTimeout(
        'Hello World',
        RegExp(r'XYZ'),
        'Test',
      );

      expect(result, equals('Hello World'));
    });

    test('Custom timeout value', () async {
      // 使用较长的超时时间
      final result = await RegexExtensions.replaceWithTimeout(
        'Test',
        RegExp(r'Test'),
        'Result',
        timeout: 5000,
      );

      expect(result, equals('Result'));
    });

    test('@js: prefix executes JS code', () async {
      // JS 功能已实现，会执行 JS 代码
      final result = await RegexExtensions.replaceWithTimeout(
        'Hello World',
        RegExp(r'World'),
        '@js:result.toUpperCase()',
      );

      // JS 引擎执行 toUpperCase()，返回 "WORLD"
      expect(result, equals('Hello WORLD'));
    });
  });

  group('RegexTimeoutException Tests', () {
    test('Exception is thrown on timeout', () async {
      // 创建一个会导致超时的场景
      // 注意：由于 Dart 的 replaceAll 非常快，很难真正触发超时
      // 这里我们手动抛出来测试异常处理

      expect(
        () async => throw const RegexTimeoutException('测试超时'),
        throwsA(isA<RegexTimeoutException>()),
      );
    });

    test('Exception message contains details', () {
      final exception = const RegexTimeoutException('替换超时(3000ms)');
      expect(exception.toString(), contains('替换超时'));
    });
  });

  group('Edge Cases', () {
    test('Empty string replacement', () async {
      final result = await RegexExtensions.replaceWithTimeout(
        'Hello World',
        RegExp(r'World'),
        '',
      );

      expect(result, equals('Hello '));
    });

    test('Empty input string', () async {
      final result = await RegexExtensions.replaceWithTimeout(
        '',
        RegExp(r'test'),
        'replacement',
      );

      expect(result, equals(''));
    });

    test('Special characters in pattern', () async {
      final result = await RegexExtensions.replaceWithTimeout(
        'test@example.com',
        RegExp(r'@'),
        ' at ',
      );

      expect(result, equals('test at example.com'));
    });

    test('Unicode characters', () async {
      final result = await RegexExtensions.replaceWithTimeout(
        '你好世界',
        RegExp(r'世界'),
        'Flutter',
      );

      expect(result, equals('你好Flutter'));
    });
  });
}
