import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 登录作用域 java 桥对齐上游 jsHelp.md:74-99 / SourceLoginJsExtensions
void main() {
  final source =
      File('lib/ui/login/source_login_dialog.dart').readAsStringSync();

  test('copyText 已注册到 JS 与 Dart 两侧', () {
    expect(source.contains("bridge.register('javaCopyText'"), isTrue);
    expect(source.contains('java.copyText = function(t)'), isTrue);
    expect(source.contains('Clipboard.setData(ClipboardData(text: text))'),
        isTrue);
  });

  test('open 按参数个数分派单参/四参两个重载', () {
    expect(source.contains("bridge.register('javaOpen'"), isTrue);
    expect(source.contains("bridge.register('javaOpenSource'"), isTrue);
    expect(source.contains('arguments.length === 1'), isTrue);
    expect(source.contains('javaOpenSource(name, url, title, origin)'), isTrue);
    expect(source.contains('RssJsActions.instance?.openJava('), isTrue);
  });

  test('SourceLoginJsExtensions 独有函数齐备', () {
    for (final name in ['upLoginData', 'reLoginView', 'clearTtsCache']) {
      expect(source.contains('java.$name = function'), isTrue,
          reason: '登录作用域缺 java.$name');
    }
  });

  test('这些函数只加在登录作用域，未污染通用 java 对象', () {
    final generic =
        File('lib/models/analyze_rule/java_bindings.dart').readAsStringSync();
    expect(generic.contains('copyText:'), isFalse);
    expect(generic.contains('upLoginData:'), isFalse);
    expect(generic.contains('clearTtsCache:'), isFalse);
  });
}
