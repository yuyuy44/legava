import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// WebView 网页视频全屏方向（对应上游 WebViewActivity.onShowCustomView 的
/// 系统层部分：锁横屏 / 退出恢复；不接管播放器）
void main() {
  late String source;
  setUp(() => source = File('lib/ui/browser/web_view_activity.dart').readAsStringSync());

  String fullscreenBody() {
    final start = source.indexOf('Future<void> _setWebFullscreen(');
    final end = source.indexOf('void _toggleFullScreen(', start);
    return source.substring(start, end);
  }

  test('注入 fullscreenchange 监听，并用自定义 scheme 通报 Dart', () {
    expect(source.contains("addEventListener('fullscreenchange', check)"), isTrue);
    expect(
      source.contains("addEventListener('webkitfullscreenchange', check)"),
      isTrue,
    );
    expect(source.contains("window.location.href = 'legavafullscreen://'"), isTrue);
    // webview_all 没有 JavaScriptChannel，只能走 scheme 拦截
    expect(source.contains("scheme == 'legavafullscreen'"), isTrue);
  });

  test('进入锁横屏 + 沉浸，退出恢复全方向', () {
    final body = fullscreenBody();
    expect(body.contains('DeviceOrientation.landscapeLeft'), isTrue);
    expect(body.contains('DeviceOrientation.landscapeRight'), isTrue);
    expect(body.contains('DeviceOrientation.values'), isTrue);
    expect(body.contains('SystemUiMode.immersiveSticky'), isTrue);
    expect(body.contains('SystemUiMode.edgeToEdge'), isTrue);
  });

  test('不把网页视频交给外部播放器', () {
    final body = fullscreenBody();
    expect(body.contains('openVideoPlayer'), isFalse);
    expect(body.contains('MediaKit'), isFalse);
    // 只切方向，不改导航历史/标题
    expect(body.contains('_currentUrl'), isFalse);
  });

  test('页面销毁时恢复方向，避免卡在横屏', () {
    final start = source.indexOf('void dispose()');
    expect(start, greaterThan(0));
    final body = source.substring(start, start + 900);
    expect(
      body.contains('setPreferredOrientations(DeviceOrientation.values)'),
      isTrue,
    );
  });
}
