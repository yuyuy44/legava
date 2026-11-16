import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `java.showBrowser` 半屏内置浏览器
///
/// 对齐上游 `JsExtensions.showBrowser`：与 `startBrowser`（全屏验证页、
/// 保存源码、成功后重取）不是同一条链路，必须独立成桥。
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('JS 侧 showBrowser 走独立桥，不再降级成普通浏览器', () {
    final source = read('lib/models/analyze_rule/java_bindings.dart');
    expect(
      source.contains('showBrowser: function(url, html, preloadJs, config)'),
      isTrue,
    );
    expect(source.contains('return showBrowser.apply(null, arguments);'), isTrue);
    // 旧的降级日志必须消失
    expect(source.contains('本端不支持预加载 HTML/JS'), isFalse);
  });

  test('桥注册 showBrowser 并透传 html/preloadJs/config', () {
    final source = read('lib/helpers/js_bridge.dart');
    expect(source.contains("_register('showBrowser'"), isTrue);
    expect(source.contains('jsExt.showBrowser('), isTrue);
    expect(source.contains('_getNullableString(args, 1)'), isTrue);
    expect(source.contains('_getNullableString(args, 2)'), isTrue);
    expect(source.contains('_getNullableString(args, 3)'), isTrue);
    // 与 startBrowser 一样受「禁止网页跳转」开关约束
    expect(source.contains('SourceNavigationPolicy.shouldSuppress'), isTrue);
  });

  test('JsExtensions.showBrowser 打开半屏弹窗而不是验证页', () {
    final source = read('lib/helpers/js_extensions.dart');
    final start = source.indexOf('void showBrowser(');
    final end = source.indexOf('void startBrowser(');
    expect(start, greaterThan(0));
    expect(end, greaterThan(start));
    final body = source.substring(start, end);
    expect(body.contains('showBottomWebViewSheet('), isTrue);
    // 不能走 SourceVerificationHelp：那是全屏验证页，会保存源码并重取
    expect(body.contains('SourceVerificationHelp'), isFalse);
    // config 只取本端能落地的两项
    expect(body.contains('setHalfExpandedRatio'), isTrue);
    expect(body.contains('isHideable'), isTrue);
    // 不支持的字段要记日志，不能静默丢弃
    expect(body.contains('暂不支持的字段'), isTrue);
  });

  test('半屏弹窗支持 preloadJs 注入与高度/可关闭配置', () {
    final source = read('lib/ui/widget/dialog/bottom_web_view_sheet.dart');
    expect(source.contains('String? preloadJs'), isTrue);
    expect(source.contains('double heightFactor = 0.75'), isTrue);
    expect(source.contains('bool isDismissible = true'), isTrue);
    expect(source.contains('_injectPreloadJs()'), isTrue);
    expect(source.contains('controller.runJavaScript(js)'), isTrue);
    // 只注入一次：重定向链上重复执行带副作用的脚本会出问题
    expect(source.contains('_preloadInjected'), isTrue);
  });
}
