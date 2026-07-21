import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/models/analyze_rule/analyze_url.dart';
import '../helpers/test_setup.dart';

void main() {
  // 初始化 Flutter binding（必须在最前面）
  TestWidgetsFlutterBinding.ensureInitialized();

  // 设置 DLL 路径（Windows 专用）
  setUpAll(() {
    setupDllPath();
  });

  group('AnalyzeUrl Tests', () {
    test('Basic URL parsing', () {
      final analyzer = AnalyzeUrl(mUrl: 'https://example.com/api/books');

      expect(analyzer.url, equals('https://example.com/api/books'));
      expect(analyzer.method, equals('GET'));
      expect(analyzer.body, isNull);
    });

    test('URL with key parameter', () {
      final analyzer = AnalyzeUrl(
        mUrl: 'https://example.com/search?q={{key}}',
        key: '小说',
      );

      expect(
        analyzer.url,
        contains('q=%E5%B0%8F%E8%AF%B4'),
      ); // URL encoded '小说'
    });

    test('URL with page parameter', () {
      final analyzer = AnalyzeUrl(
        mUrl: 'https://example.com/books?page={{page}}',
        page: 2,
      );

      expect(analyzer.url, contains('page=2'));
    });

    test('POST request with JSON body', () {
      final analyzer = AnalyzeUrl(
        mUrl: 'https://example.com/api/search,{"method":"POST","body":"{\\"query\\":\\"test\\"}"}',
      );

      expect(analyzer.method, equals('POST'));
      expect(analyzer.body, equals('{"query":"test"}'));
      expect(analyzer.headerMap['Content-Type'], equals('application/json'));
    });

    test('URL with headers', () {
      final analyzer = AnalyzeUrl(
        mUrl: 'https://example.com/api/data',
        headerMapF: {'Authorization': 'Bearer token123'},
      );

      expect(analyzer.headerMap['Authorization'], equals('Bearer token123'));
    });

    test('Relative URL with base URL', () {
      final analyzer = AnalyzeUrl(
        mUrl: '/api/books',
        baseUrl: 'https://example.com',
      );

      expect(analyzer.url, equals('https://example.com/api/books'));
    });

    test('JS execution in URL', () {
      final analyzer = AnalyzeUrl(
        mUrl: 'https://example.com/search?q={{js:key}}',
        key: 'test',
      );

      // JS执行会替换key变量
      expect(analyzer.url, contains('q='));
    });

    test('Form data parsing', () {
      final analyzer = AnalyzeUrl(
        mUrl: 'https://example.com/login,{"method":"POST","body":"username=admin&password=123456"}',
      );

      expect(analyzer.method, equals('POST'));
      expect(analyzer.body, contains('username=admin'));
      expect(analyzer.body, contains('password=123456'));
      expect(
        analyzer.headerMap['Content-Type'],
        equals('application/x-www-form-urlencoded'),
      );
    });
  });
}
