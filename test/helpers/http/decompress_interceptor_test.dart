/// Brotli 透明解压测试（对应上游 07/20 brotli 支持）
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:brotli/brotli.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/http/decompress_interceptor.dart';

/// 捕获 `next` 结果的 handler：dio 的 ResponseInterceptorHandler 不暴露内部响应，
/// 这里覆写 next 拿到最终响应对象。
class _CapturingResponseHandler extends ResponseInterceptorHandler {
  Response<dynamic>? captured;

  @override
  void next(Response response) {
    captured = response;
  }
}

void main() {
  // "The quick brown fox jumps over the lazy dog" 的 brotli 压缩结果
  const foxBrotliBase64 =
      'CxWAVGhlIHF1aWNrIGJyb3duIGZveCBqdW1wcyBvdmVyIHRoZSBsYXp5IGRvZwM=';
  const foxPlain = 'The quick brown fox jumps over the lazy dog';

  test('vendored BrotliDecoder 能还原已知压缩数据', () {
    final decoded = const BrotliDecoder().convert(
      base64Decode(foxBrotliBase64),
    );
    expect(utf8.decode(decoded), foxPlain);
  });

  test('Content-Encoding: br 时拦截器透明解压并清理头部', () {
    final compressed = Uint8List.fromList(base64Decode(foxBrotliBase64));
    final requestOptions = RequestOptions(
      path: 'https://example.com/fox',
      extra: {'transparentDecompress': true},
    );
    final response = Response<Uint8List>(
      requestOptions: requestOptions,
      data: compressed,
      statusCode: 200,
      headers: Headers.fromMap({
        'Content-Encoding': ['br'],
        'Content-Length': ['${compressed.length}'],
      }),
    );

    final handler = _CapturingResponseHandler();
    decompressInterceptor.onResponse(response, handler);

    final result = handler.captured;
    expect(result, isNotNull);
    expect(utf8.decode(result!.data as List<int>), foxPlain);
    expect(result.headers.value('Content-Encoding'), isNull);
    expect(result.headers.value('Content-Length'), isNull);
  });

  test('未标记 transparentDecompress 时不改动响应', () {
    final compressed = Uint8List.fromList(base64Decode(foxBrotliBase64));
    final requestOptions = RequestOptions(path: 'https://example.com/fox');
    final response = Response<Uint8List>(
      requestOptions: requestOptions,
      data: compressed,
      statusCode: 200,
      headers: Headers.fromMap({
        'Content-Encoding': ['br'],
      }),
    );

    final handler = _CapturingResponseHandler();
    decompressInterceptor.onResponse(response, handler);

    expect(handler.captured, same(response));
    expect(handler.captured!.headers.value('Content-Encoding'), 'br');
  });
}
