/// HTTP 响应解压拦截器
///
/// 对应原项目: io.legado.app.help.http.DecompressInterceptor
///
/// 透明地处理 HTTP 响应的 gzip/deflate/br 解压缩。
/// 当请求中没有 Accept-Encoding 头时，自动添加并透明解压响应。
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:brotli/brotli.dart';
import 'package:dio/dio.dart';

/// HTTP 响应解压拦截器
///
/// 对应原项目 OkHttp 的 DecompressInterceptor 单例对象。
/// Dio 使用 InterceptorsWrapper 实现，逻辑等效：
/// 1. 自动添加 Accept-Encoding: gzip, deflate, br
/// 2. 根据响应的 Content-Encoding 头自动解压
/// 3. 移除 Content-Encoding 和 Content-Length 头
class DecompressInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    // 对应原项目: 如果请求中没有 Accept-Encoding 且没有 Range 头，自动添加
    final hasAcceptEncoding = options.headers.containsKey('Accept-Encoding');
    final hasRange = options.headers.containsKey('Range');

    if (!hasAcceptEncoding && !hasRange) {
      options.headers['Accept-Encoding'] = 'gzip, deflate, br';
      // 标记为透明解压，以便在响应时自动处理
      options.extra['transparentDecompress'] = true;
    }

    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    final transparentDecompress =
        response.requestOptions.extra['transparentDecompress'] == true;

    // 对应原项目: 如果非透明解压，直接返回
    if (!transparentDecompress) {
      handler.next(response);
      return;
    }

    // 对应原项目: 检查 Content-Encoding 头
    final contentEncoding =
        (response.headers.value('Content-Encoding') ?? '').toLowerCase();

    if (contentEncoding.isEmpty) {
      handler.next(response);
      return;
    }

    try {
      Uint8List? decompressedBytes;

      switch (contentEncoding) {
        case 'gzip':
          // 对应原项目: GZIPInputStream(body.byteStream()).source().buffer()
          final rawData = _getResponseBytes(response);
          if (rawData != null) {
            final inputStream = GZipCodec().decode(rawData);
            decompressedBytes = Uint8List.fromList(inputStream);
          }
          break;

        case 'deflate':
          // 对应原项目: InflaterInputStream(body.byteStream(), Inflater(true))
          final rawData = _getResponseBytes(response);
          if (rawData != null) {
            // Inflater(true) 对应 nowrap=true，即 ZLib 解压不带 zlib 头
            final inputStream = ZLibCodec(raw: true).decode(rawData);
            decompressedBytes = Uint8List.fromList(inputStream);
          }
          break;

        case 'br':
          // 对应原项目: BrotliInputStream(body.byteStream())
          final rawData = _getResponseBytes(response);
          if (rawData != null) {
            decompressedBytes = Uint8List.fromList(
              const BrotliDecoder().convert(rawData),
            );
          }
          break;

        default:
          // 对应原项目: else -> return response
          handler.next(response);
          return;
      }

      if (decompressedBytes != null) {
        // 对应原项目: 移除 Content-Encoding 和 Content-Length 头
        // Dio 的 Headers.remove 需要两个参数（name, value）
        // 使用 map 操作直接移除
        response.headers.map.remove('Content-Encoding');
        response.headers.map.remove('Content-Length');

        // 更新响应体
        response.data = decompressedBytes;
      }

      handler.next(response);
    } catch (e) {
      // 解压失败时返回原始响应
      handler.next(response);
    }
  }

  /// 获取响应体的原始字节数据
  Uint8List? _getResponseBytes(Response response) {
    final data = response.data;
    if (data is Uint8List) {
      return data;
    } else if (data is List<int>) {
      return Uint8List.fromList(data);
    } else if (data is String) {
      return Uint8List.fromList(data.codeUnits);
    }
    return null;
  }
}

/// 全局解压拦截器实例（对应原项目的 object DecompressInterceptor）
final decompressInterceptor = DecompressInterceptor();
