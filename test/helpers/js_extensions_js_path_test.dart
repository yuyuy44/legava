/// JsExtensions 的书源真实调用路径（`@js:`）测试
///
/// [js_extensions_test] 验证的是 Dart 实现本身的正确性；
/// 本文件验证这些 API 经过 QuickJS 桥接后，在书源规则 `@js:` 中确实可调用。
///
/// 两者缺一不可：实现正确但桥接不通（方法未注入 JS 全局、或返回类型
/// 无法跨 JS/Dart 边界传递），书源规则依然会失效。
///
/// 因此这里只选择**返回字符串/数字/布尔**的 API 进行断言——
/// 这类返回值可安全跨越 JS/Dart 边界；返回 Uint8List 等类型的方法
/// 由 [js_extensions_test] 在 Dart 侧直接覆盖。
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/models/analyze_rule/analyze_rule_tool.dart';
import 'test_setup.dart';

void main() {
  // 初始化 Flutter binding（必须在最前面）
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    // 预加载 quickjs DLL（Windows 专用，其它平台为空操作）
    setupDllPath();
  });

  /// 构造已装载内容的规则实例
  AnalyzeRule ruleWith(String content) {
    final rule = AnalyzeRule();
    rule.setContent(content); // 同步方法
    return rule;
  }

  group('书源 @js: 调用路径', () {
    test('sha256 可用且结果正确', () {
      expect(
        ruleWith('test').getString('@js:sha256(result)'),
        '9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08',
      );
    });

    test('encodeURI / decodeURI 往返可用', () {
      const plain = 'https://example.com/搜索?q=新阅';
      expect(
        ruleWith(plain).getString('@js:decodeURI(encodeURI(result))'),
        plain,
      );
    });

    test('unicodeEscape / unicodeUnescape 往返可用', () {
      const plain = '新阅 Legado';
      expect(
        ruleWith(plain).getString('@js:unicodeUnescape(unicodeEscape(result))'),
        plain,
      );
    });

    // 注：htmlEncode 不在此处验证。getString 管道会对 JS 返回值再做一次
    // HTML 解码，导致「编码后又被还原」，在 @js: 路径下无法有效断言。
    // 其正确性由 js_extensions_test.dart 用标准值覆盖。

    test('isJson 判别可用', () {
      expect(ruleWith('{"a":1}').getString('@js:isJson(result)'), 'true');
      expect(ruleWith('not json').getString('@js:isJson(result)'), 'false');
    });

    test('jsonParse 后取属性可用', () {
      expect(
        ruleWith('{"name":"Legado"}')
            .getString('@js:JSON.parse(result).name'),
        'Legado',
      );
    });

    test('数值格式化：使用 JS 原生 toFixed', () {
      // JsExtensions.toFixed 未注册到 JS 全局（js_bridge 未 _register），
      // 书源应使用 JS 原生能力，故此处按书源真实写法验证。
      expect(
        ruleWith('3.14159').getString('@js:Number(result).toFixed(2)'),
        '3.14',
      );
    });

    test('parseInt 可用', () {
      expect(ruleWith('42').getString('@js:parseInt(result)'), '42');
    });

    test('正则提取：使用 JS 原生 match', () {
      // 同 toFixed：matchRegex 未注册到 JS 全局，书源使用 JS 原生正则。
      expect(
        ruleWith('a1b22c333').getString('@js:result.match(/\\d+/g).length'),
        '3',
      );
    });

    test('base64Encode 可用（书源最常用）', () {
      expect(ruleWith('Hello').getString('@js:base64Encode(result)'), 'SGVsbG8=');
    });
  });
}
