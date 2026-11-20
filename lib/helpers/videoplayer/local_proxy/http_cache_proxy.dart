import 'dart:async';
import 'dart:io';

import 'package:shelf/shelf.dart' as shelf;
import 'package:shelf/shelf_io.dart' show serveRequests;

import '../../../constants/app_log.dart';
import '../../../data/entities/book_source.dart';
import '../../../models/analyze_rule/analyze_url.dart';
import '../../../utils/md5_utils.dart';
import 'range_cache_store.dart';
import 'range_utils.dart';

/// 一个被代理的播放资源（真实 URL + 书源，用于构造 header/Cookie）
class ProxyEntry {
  const ProxyEntry({required this.url, required this.source});

  final String url;
  final BookSource? source;
}

/// 本地 HTTP 缓存代理（阶段1：progressive 文件的 Range 边播边缓存）
///
/// 播放器请求 `http://127.0.0.1:<port>/p/<token>`，代理：
/// - 缓存命中 → 206 直接从磁盘读；
/// - 未命中 → 带 Range 回源，边收边按 offset 写缓存，同时透传字节。
/// HLS/MPD 分段流不走此代理（清单里的 segment 会绕过，需阶段2重写）。
class HttpCacheProxy {
  HttpCacheProxy._();

  static final HttpCacheProxy instance = HttpCacheProxy._();

  HttpServer? _server;
  final Map<String, ProxyEntry> _entries = {};

  bool get isRunning => _server != null;

  /// 启动回环服务，返回 base URL（`http://127.0.0.1:<port>`）
  Future<String> start() async {
    if (_server != null) {
      return 'http://127.0.0.1:${_server!.port}';
    }
    final handler = const shelf.Pipeline().addHandler(_handle);
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    serveRequests(_server!, handler);
    return 'http://127.0.0.1:${_server!.port}';
  }

  Future<void> stop() async {
    await _server?.close(force: true);
    _server = null;
    _entries.clear();
  }

  /// 注册一个播放 URL，返回代理播放地址（token 由 URL 内容寻址）
  Future<String> register(String url, BookSource? source) async {
    final base = await start();
    final token = MD5Utils.md5Encode16(url);
    _entries[token] = ProxyEntry(url: url, source: source);
    return '$base/p/$token';
  }

  void unregister(String url) => _entries.remove(MD5Utils.md5Encode16(url));

  Future<shelf.Response> _handle(shelf.Request request) async {
    final segments = request.url.pathSegments;
    if (segments.length != 2 || segments.first != 'p') {
      return shelf.Response.notFound('Not found');
    }
    final entry = _entries[segments.last];
    if (entry == null) return shelf.Response.notFound('Unknown token');

    final total = (await RangeCacheStore.readMeta(entry.url)).$1;
    final parsed = RangeUtils.parseRangeHeader(request.headers['range'], total > 0 ? total : _unknownTotalFallback);
    if (parsed.isUnsatisfiable) {
      return shelf.Response(
        416,
        headers: {
          'content-range': 'bytes */${total > 0 ? total : 0}',
        },
      );
    }

    final range = parsed.range;
    if (range != null && total > 0) {
      final coverage = [ByteRange(0, total)]; // 文件已完整缓存
      if (RangeUtils.isFullyCovered(range, coverage)) {
        final cached = await RangeCacheStore.readRange(entry.url, range);
        if (cached != null) {
          final end = range.end > total ? total : range.end;
          return shelf.Response(
            206,
            headers: {
              'content-type': (await RangeCacheStore.readMeta(entry.url)).$2 ??
                  'application/octet-stream',
              'content-length': '${end - range.start}',
              'content-range': RangeUtils.buildContentRange(
                ByteRange(range.start, end),
                total,
              ),
              'accept-ranges': 'bytes',
            },
            body: cached,
          );
        }
      }
    }

    // 未命中：回源（带 Range），边写缓存边透传
    try {
      final analyzeUrl = AnalyzeUrl(
        mUrl: entry.url,
        baseUrl: entry.source?.bookSourceUrl ?? '',
        source: entry.source,
      );
      if (range != null) {
        analyzeUrl.headerMap['Range'] =
            'bytes=${range.start}-${range.end > 0 ? range.end - 1 : ''}';
      }
      final response = await analyzeUrl.getStreamResponseAwait();
      final upstream = response.data?.stream as Stream<List<int>>?;
      if (upstream == null) {
        return shelf.Response(502, body: 'No upstream stream');
      }

      final status = response.statusCode ?? 200;
      final contentType = response.headers.value('content-type');
      final contentLength = int.tryParse(
            response.headers.value('content-length') ?? '',
          ) ??
          -1;
      final effectiveTotal = status == 200
          ? (contentLength > 0 ? contentLength : total)
          : (total > 0 ? total : contentLength);

      //  tee 上游流：一路写缓存，一路回播放器
      final tee = StreamController<List<int>>();
      final cacheWrite = RangeCacheStore.writeAt(
        entry.url,
        range?.start ?? 0,
        tee.stream,
        total: effectiveTotal > 0 ? effectiveTotal : contentLength,
        contentType: contentType,
      );
      unawaited(cacheWrite.catchError((e) {
        AppLog().put('代理缓存写入失败', error: e);
      }));

      final responseHeaders = <String, String>{
        'content-type': contentType ?? 'application/octet-stream',
        'accept-ranges': 'bytes',
      };
      if (effectiveTotal > 0) {
        responseHeaders['content-length'] = '$contentLength';
        if (status == 206 && range != null) {
          responseHeaders['content-range'] = RangeUtils.buildContentRange(
            range,
            effectiveTotal,
          );
        }
      }

      // 把上游字节灌入 tee，返回 tee 的另一侧给播放器
      unawaited(() async {
        try {
          await for (final chunk in upstream) {
            if (!tee.isClosed) tee.add(chunk);
          }
        } catch (e) {
          if (!tee.isClosed) tee.addError(e);
        } finally {
          if (!tee.isClosed) await tee.close();
        }
      }());

      return shelf.Response(status, headers: responseHeaders, body: tee.stream);
    } catch (e) {
      AppLog().put('本地代理回源失败', error: e);
      return shelf.Response(502, body: '$e');
    }
  }

  /// total 未知时解析 Range 用的大数（回源后才知道真实长度）
  static const int _unknownTotalFallback = 1 << 40;
}
