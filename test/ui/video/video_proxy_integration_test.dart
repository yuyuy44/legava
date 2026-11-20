import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 播放页 HLS 代理接入护栏
void main() {
  final src = File(
    'lib/ui/video/video_player_activity.dart',
  ).readAsStringSync();

  test('HLS URL 判定', () {
    final start = src.indexOf('static bool _isHlsUrl(');
    final body = src.substring(start, start + 300);
    expect(body.contains("endsWith('.m3u8')"), isTrue);
    expect(body.contains("endsWith('.m3u')"), isTrue);
  });

  test('HLS 走本地代理，progressive 走 file:// 快路径', () {
    final start = src.indexOf('final cached = await VideoCacheManager');
    final body = src.substring(start, start + 1600);
    expect(body.contains('_isHlsUrl(info.url)'), isTrue);
    expect(body.contains('HttpCacheProxy.instance.register('), isTrue);
    expect(body.contains("'file://\${cached.path}'"), isTrue);
    // 代理播放无需书源 header（回源时由代理注入）
    expect(body.contains('playHeaders = const {}'), isTrue);
  });

  test('切集/退出注销代理注册，避免表无界增长', () {
    expect(
      '_proxyRegisteredUrl'.allMatches(src).length,
      greaterThanOrEqualTo(2),
    );
    final dispose = src.indexOf('void dispose()');
    expect(
      src.substring(dispose, dispose + 500).contains(
        'HttpCacheProxy.instance.unregister(',
      ),
      isTrue,
    );
    final play = src.indexOf('final cached = await VideoCacheManager');
    expect(
      src.substring(play, play + 1600).contains(
        'HttpCacheProxy.instance.unregister(',
      ),
      isTrue,
    );
  });

  test('外开/复制仍给真实网络地址（非代理地址）', () {
    expect(src.contains('_resolvedPlayUrl = info.url'), isTrue);
  });
}
