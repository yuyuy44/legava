import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 本地 Range 缓存代理内核护栏
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('AnalyzeUrl 新增 getStreamResponseAwait（流式+Range+放宽状态码）', () {
    final src = read('lib/models/analyze_rule/analyze_url.dart');
    final start = src.indexOf('Future<Response> getStreamResponseAwait(');
    expect(start, greaterThan(0));
    final body = src.substring(start, start + 1600);
    expect(body.contains('ResponseType.stream'), isTrue);
    expect(body.contains('validateStatus:'), isTrue);
    expect(body.contains("remove('Accept-Encoding')"), isTrue);
  });

  test('代理绑定回环随机端口，token 内容寻址', () {
    final src = read(
      'lib/helpers/videoplayer/local_proxy/http_cache_proxy.dart',
    );
    expect(src.contains('InternetAddress.loopbackIPv4, 0'), isTrue);
    expect(src.contains('serveRequests('), isTrue);
    expect(src.contains("/p/\$token"), isTrue);
    expect(src.contains('MD5Utils.md5Encode16(url)'), isTrue);
  });

  test('缓存命中返回 206 + Content-Range，未命中回源带 Range', () {
    final src = read(
      'lib/helpers/videoplayer/local_proxy/http_cache_proxy.dart',
    );
    expect(src.contains('206,'), isTrue);
    expect(src.contains("'content-range':"), isTrue);
    expect(src.contains("analyzeUrl.headerMap['Range']"), isTrue);
    // tee 边写缓存边透传
    expect(src.contains('StreamController<List<int>>'), isTrue);
    expect(src.contains('RangeCacheStore.writeAt('), isTrue);
  });

  test('RangeCacheStore 支持偏移写入与区间读取', () {
    final src = read(
      'lib/helpers/videoplayer/local_proxy/range_cache_store.dart',
    );
    expect(src.contains('static Future<void> writeAt('), isTrue);
    expect(src.contains('raf.setPosition(offset)'), isTrue);
    expect(src.contains('static Future<Stream<List<int>>?> readRange('), isTrue);
    expect(src.contains('_evictIfNeeded()'), isTrue);
  });

  test('阶段2：segment 按 ?u= 实际URL缓存，清单走重写不缓存', () {
    final src = read(
      'lib/helpers/videoplayer/local_proxy/http_cache_proxy.dart',
    );
    expect(src.contains('HlsPlaylistRewriter.realUrlFromProxy('), isTrue);
    expect(src.contains('final targetUrl ='), isTrue);
    expect(src.contains("lowerType.contains('mpegurl')"), isTrue);
    expect(src.contains('HlsPlaylistRewriter.rewritePlaylist('), isTrue);
    expect(src.contains("'cache-control': 'no-store'"), isTrue);
  });
}
