import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 第三方书源（尤其加密发现规则）常用裸 decode(s) 解 Base64：
/// JSON.parse(decode(fl_content))。本端 JS 环境此前没有全局 decode，
/// 调用即抛 "decode is not a function"。补全局兜底且不遮蔽脚本自定义函数。
void main() {
  test('JS 桥注册了全局 decode', () {
    final bridge = File('lib/helpers/js_bridge.dart').readAsStringSync();
    expect(bridge.contains("_register('decode'"), isTrue);
  });

  test('绑定脚本提供全局 decode 兜底且不覆盖已有定义', () {
    final bindings = File('lib/models/analyze_rule/java_bindings.dart')
        .readAsStringSync();
    expect(bindings.contains("if (typeof decode !== 'function')"), isTrue);
    expect(bindings.contains('decode = function (s)'), isTrue);
    expect(bindings.contains('java.base64Decode(String(s))'), isTrue);
  });
}
