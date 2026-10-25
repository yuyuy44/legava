/// JS执行功能测试
///
/// 测试AnalyzeRule的JavaScript执行能力
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart';
import '../helpers/test_setup.dart';

void main() {
  // 初始化 Flutter binding（必须在最前面）
  TestWidgetsFlutterBinding.ensureInitialized();

  // 设置 DLL 路径（Windows 专用）
  setUpAll(() {
    setupDllPath();
  });

  group('AnalyzeRule JS Execution Tests', () {
    late AnalyzeRule analyzeRule;

    setUp(() {
      analyzeRule = AnalyzeRule();
    });

    tearDown(() {
      // 清理资源
    });

    test('Basic JavaScript execution', () {
      // 设置内容
      analyzeRule.setContent('Hello World'); // 同步方法

      // 执行简单的JS脚本
      final result = analyzeRule.getString('@js:result.toUpperCase()');

      expect(result, equals('HELLO WORLD'));
    });

    test('JavaScript with string manipulation', () {
      analyzeRule.setContent('test@example.com'); // 同步方法

      // 提取用户名部分
      final result = analyzeRule.getString('@js:result.split("@")[0]');

      expect(result, equals('test'));
    });

    test('JavaScript with base64 encoding', () {
      analyzeRule.setContent('Hello'); // 同步方法

      // 使用JsExtensions的base64Encode方法
      final result = analyzeRule.getString('@js:base64Encode(result)');

      // Base64("Hello") = "SGVsbG8="
      expect(result, equals('SGVsbG8='));
    });

    test('JavaScript with md5 hashing', () {
      analyzeRule.setContent('test'); // 同步方法

      // 使用JsExtensions的md5方法
      final result = analyzeRule.getString('@js:md5(result)');

      // MD5("test") = "098f6bcd4621d373cade4e832627b4f6"
      expect(result, equals('098f6bcd4621d373cade4e832627b4f6'));
    });

    test('JavaScript with JSON parsing', () {
      const jsonContent = '{"name": "Legado", "version": "3.0"}';
      analyzeRule.setContent(jsonContent); // 同步方法

      // 解析JSON并提取字段
      final result = analyzeRule.getString('@js:JSON.parse(result).name');

      expect(result, equals('Legado'));
    });

    test('JavaScript with regex replacement', () {
      analyzeRule.setContent('Hello World 123'); // 同步方法

      // 移除数字
      final result = analyzeRule.getString('@js:result.replace(/\\d+/g, "")');

      expect(result.trim(), equals('Hello World'));
    });

    test('JavaScript with URL encoding', () {
      analyzeRule.setContent('Hello World'); // 同步方法

      // URL编码
      final result = analyzeRule.getString('@js:encodeURI(result)');

      expect(result, equals('Hello%20World'));
    });

    test('JavaScript with timestamp', () {
      analyzeRule.setContent('test'); // 同步方法

      // 获取时间戳
      final result = analyzeRule.getString('@js:timestamp()');

      // 应该是数字字符串
      expect(int.tryParse(result), isNotNull);
      expect(int.parse(result), greaterThan(0));
    });

    test('JavaScript error handling', () {
      analyzeRule.setContent('test'); // 同步方法

      // 执行会出错的JS代码，_evalJS 会捕获异常并返回 null
      // getString 将 null 转换为空字符串
      final result = analyzeRule.getString('@js:nonExistentFunction()');

      // 应该返回空字符串（_evalJS 捕获异常后返回 null，getString 转为 ''）
      expect(result, equals(''));
    });

    test('JavaScript with complex expression', () {
      analyzeRule.setContent('<div class="title">Book Title</div>'); // 同步方法

      // 复杂的JS表达式：提取文本并转换
      final result = analyzeRule.getString(
        '@js:result.replace(/<[^>]+>/g, "").trim().toUpperCase()',
      );

      expect(result, equals('BOOK TITLE'));
    });

    test('JavaScript accessing source object', () {
      // 创建带有 source 的 AnalyzeRule 实例（对应原项目 JS 中可访问 source 全局变量）
      // 原项目通过 `bindings["source"] = this` 传入 BookSource **对象本身**，
      // Rhino/QuickJS 按 JavaBean 属性暴露字段 → JS 里是 camelCase：
      // `source.bookSourceUrl`（与 BookSource 的 Kotlin 字段名一致）。
      //
      // 本端 QuickJS 不能直接暴露 Dart 对象，由
      // `js_source_runtime.buildSourceObjectScript()` 序列化成对象字面量，
      // 并统一做 `JsonUtils.snakeToCamelKeys`（与 base_source / js_source_engine
      // 里 book、chapter 的处理一致），因此字段名同样是 camelCase。
      final bookSource = BookSource(
        bookSourceUrl: 'https://test.example.com',
        bookSourceName: '测试书源',
      );
      final analyzeRuleWithSource = AnalyzeRule(source: bookSource);
      analyzeRuleWithSource.setContent('test');

      // 访问 source.bookSourceUrl（对应原项目 source.getKey() 返回 bookSourceUrl）
      final result = analyzeRuleWithSource.getString(
        '@js:source.bookSourceUrl',
      );
      expect(result, equals('https://test.example.com'));

      // 访问 source.bookSourceName
      final nameResult = analyzeRuleWithSource.getString(
        '@js:source.bookSourceName',
      );
      expect(nameResult, equals('测试书源'));
    });
  });
}
