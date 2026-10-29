/// HTTP 响应解压拦截器
///
/// 对应原项目: io.legado.app.help.http.DecompressInterceptor
///
/// 透明地处理 HTTP 响应的 gzip/deflate/br 解压缩。
/// 当请求中没有 Accept-Encoding 头时，自动添加并透明解压响应。
library;

import 'dart:convert'; // utf8
import 'dart:io';
import 'dart:typed_data';

import 'package:brotli/brotli.dart';
import 'package:dio/dio.dart';

import '../../utils/compress_rust.dart';
import '../../utils/log_utils.dart';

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

    // 可能形如 "gzip, br"，实际编码是最后一段
    final encoding = contentEncoding.split(',').last.trim();

    try {
      final rawData = _getResponseBytes(response);
      if (rawData == null) {
        handler.next(response);
        return;
      }

      final decompressedBytes = decode(rawData, encoding);
      if (decompressedBytes == null && encoding != 'gzip') {
        // 未知/无需处理的编码：原样返回（对应原项目 else -> return response）
        handler.next(response);
        return;
      }

      // 无论是否真的解码，Content-Encoding / Content-Length 都已失效
      // （原项目解压后同样是 removeHeader 两个头）
      response.headers.map.remove('Content-Encoding');
      response.headers.map.remove('Content-Length');

      if (decompressedBytes != null) {
        // 更新响应体
        response.data = decompressedBytes;
      }

      handler.next(response);
    } catch (e, stackTrace) {
      // 与上游一致：解压失败让请求失败。
      //
      // 此前是静默 `handler.next(response)`，把**压缩字节**交给
      // StrResponse 做 UTF-8 解码，结果是乱码/空正文，表现为
      // 「书源无内容」，而且调试面板里看不到任何错误。
      // 上游 DecompressInterceptor 解压失败是直接抛出的。
      LogUtils.e(
        '响应解压失败($encoding): ${response.requestOptions.uri}',
        tag: 'DecompressInterceptor',
        error: e,
        stackTrace: stackTrace,
      );
      handler.reject(
        DioException(
          requestOptions: response.requestOptions,
          response: response,
          type: DioExceptionType.badResponse,
          error: e,
          message: '响应解压失败($encoding): $e',
        ),
        true,
      );
    }
  }

  /// 是否 gzip 流（魔数 1F 8B）
  static bool _isGzip(Uint8List data) {
    return data.length >= 2 && data[0] == 0x1f && data[1] == 0x8b;
  }

  /// 按 `Content-Encoding` 解压响应体
  ///
  /// 抽成静态方法是为了让 **Rust 响应路径**（`StrResponse.fromRust`）复用同一份
  /// 实现——Dio 走拦截器、Rust 走这里，两边解码行为必须一致，否则同一个源在
  /// 两个栈上会得到不同正文。
  ///
  /// 返回 null 表示「无需处理」（未知编码，或 gzip 但正文已是明文）。
  static Uint8List? decode(Uint8List rawData, String contentEncoding) {
    final encoding = contentEncoding.split(',').last.trim().toLowerCase();
    switch (encoding) {
      case 'gzip':
        // dart:io 的 HttpClient.autoUncompress 默认开启，gzip/deflate
        // 响应**已经被解压**，但它保留了 Content-Encoding 头
        // （实测：code=200, content-encoding: gzip, 正文已是明文）。
        // 此时再解压一次必然抛异常，所以要按魔数判断是否仍是压缩流。
        // Rust 路径回的是原始字节，魔数一定在，不受此影响。
        if (!_isGzip(rawData)) return null;
        return RustCompress.decompress(rawData, 'gzip') ??
            Uint8List.fromList(GZipCodec().decode(rawData));

      case 'deflate':
        // 对应原项目: InflaterInputStream(body.byteStream(), Inflater(true))
        //
        // 先按带 zlib 头的流解，失败再按 nowrap=true（raw deflate）解；
        // 两者都失败说明 dart:io 已解压过，按「无需处理」继续。
        return _tryInflate(rawData);

      case 'br':
        // 对应原项目: BrotliInputStream(body.byteStream())
        //
        // dart:io 不处理 br，这里是真正需要解码的路径。Rust 优先：
        // vendored 的纯 Dart brotli 在大响应上明显慢。
        return RustCompress.decompress(rawData, 'br') ??
            Uint8List.fromList(const BrotliDecoder().convert(rawData));

      default:
        return null;
    }
  }

  /// 解 deflate：先 zlib 头，再 raw deflate；都不行返回 null
  static Uint8List? _tryInflate(Uint8List data) {
    // Rust 优先（zlib 头 → 裸 deflate），失败再走纯 Dart 兜底
    final rust = RustCompress.decompress(data, 'zlib') ??
        RustCompress.decompress(data, 'deflate');
    if (rust != null) return rust;

    try {
      return Uint8List.fromList(ZLibCodec().decode(data));
    } catch (_) {
      // 继续尝试 raw deflate
    }
    try {
      return Uint8List.fromList(ZLibCodec(raw: true).decode(data));
    } catch (_) {
      // 已被 dart:io 解压过
      return null;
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
      // 注意不能再用 codeUnits：非 Latin-1 文本会被截断成错误字节，
      // 必须按 UTF-8 取真实字节。
      return Uint8List.fromList(utf8.encode(data));
    }
    return null;
  }
}

/// 全局解压拦截器实例（对应原项目的 object DecompressInterceptor）
final decompressInterceptor = DecompressInterceptor();
