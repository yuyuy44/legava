import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

// FFI 的 typedef 必须定义在顶层：放在类内时 lookupFunction 无法识别
// （报 “isn't a type”）。
typedef NativeRequest = Int32 Function(
  Pointer<Utf8> url,
  Pointer<Utf8> method,
  Pointer<Utf8> headers,
  Pointer<Uint8> body,
  IntPtr bodyLen,
  Pointer<Int32> outStatus,
  Pointer<Pointer<Uint8>> outBody,
  Pointer<IntPtr> outBodyLen,
  Pointer<Pointer<Uint8>> outHeaders,
  Pointer<IntPtr> outHeadersLen,
);
typedef DartRequest = int Function(
  Pointer<Utf8> url,
  Pointer<Utf8> method,
  Pointer<Utf8> headers,
  Pointer<Uint8> body,
  int bodyLen,
  Pointer<Int32> outStatus,
  Pointer<Pointer<Uint8>> outBody,
  Pointer<IntPtr> outBodyLen,
  Pointer<Pointer<Uint8>> outHeaders,
  Pointer<IntPtr> outHeadersLen,
);

typedef NativeFree = Void Function(Pointer<Uint8> ptr, IntPtr len);
typedef DartFree = void Function(Pointer<Uint8> ptr, int len);

/// Rust 实现的跨平台同步 HTTP（ureq + rustls）
///
/// 书源规则大量依赖「同步 HTTP」语义（原项目 Rhino 用 runBlocking 实现），
/// 而 Dart 的 HTTP 栈是异步的。这里用 Rust 提供一份三端通用实现，
/// 避免为 Windows / iOS / Android 各写一套原生代码。
///
/// - Windows：加载 `legava_http.dll`（cdylib）
/// - iOS / Android：静态链接，`DynamicLibrary.process()` 直接取符号
class RustSyncHttp {
  RustSyncHttp._();

  static DynamicLibrary? _cached;
  static bool _unavailable = false;

  /// 打开动态库；失败时返回 null（调用方应回落到其它实现）
  static DynamicLibrary? _dylib() {
    if (_unavailable) return null;
    final cached = _cached;
    if (cached != null) return cached;
    try {
      final lib = Platform.isWindows ? _openWindows() : DynamicLibrary.process();
      _cached = lib;
      return lib;
    } catch (_) {
      // 原生库未部署时不要反复尝试
      _unavailable = true;
      return null;
    }
  }

  /// Windows：先按部署位置找（exe 同目录），再退回源码树
  static DynamicLibrary _openWindows() {
    try {
      // 生产：dll 与 exe 同目录（LoadLibrary 会搜索应用程序目录）
      return DynamicLibrary.open('legava_http.dll');
    } catch (_) {
      // 开发：flutter test / flutter run 的工作目录是项目根
      return DynamicLibrary.open(
        r'rust\legava_http\target\release\legava_http.dll',
      );
    }
  }

  /// 库是否可用（用于启动时打日志）
  static bool get isAvailable => _dylib() != null;

  /// 同步发起一次请求。返回 null 表示原生库不可用或请求失败。
  static SyncHttpResponse? request(
    String url, {
    String method = 'GET',
    Map<String, String>? headers,
    List<int>? body,
  }) {
    final lib = _dylib();
    if (lib == null) return null;

    final urlPtr = url.toNativeUtf8();
    final methodPtr = method.toNativeUtf8();
    final headerText = (headers == null || headers.isEmpty)
        ? ''
        : headers.entries.map((e) => '${e.key}: ${e.value}').join('\n');
    final headersPtr = headerText.toNativeUtf8();

    // 请求体
    Pointer<Uint8> bodyPtr = nullptr;
    var bodyLen = 0;
    Pointer<Uint8> bodyAlloc = nullptr;
    if (body != null && body.isNotEmpty) {
      final bytes = Uint8List.fromList(body);
      bodyLen = bytes.length;
      bodyAlloc = calloc<Uint8>(bodyLen);
      bodyAlloc.asTypedList(bodyLen).setAll(0, bytes);
      bodyPtr = bodyAlloc;
    }

    final statusPtr = calloc<Int32>();
    final bodyOutPtr = calloc<Pointer<Uint8>>();
    final bodyLenPtr = calloc<IntPtr>();
    final headersOutPtr = calloc<Pointer<Uint8>>();
    final headersLenPtr = calloc<IntPtr>();

    SyncHttpResponse? result;
    try {
      final fn = lib.lookupFunction<NativeRequest, DartRequest>(
        'legava_http_request',
      );
      final free = lib.lookupFunction<NativeFree, DartFree>(
        'legava_bytes_free',
      );

      final rc = fn(
        urlPtr,
        methodPtr,
        headersPtr,
        bodyPtr,
        bodyLen,
        statusPtr,
        bodyOutPtr,
        bodyLenPtr,
        headersOutPtr,
        headersLenPtr,
      );
      if (rc != 0) return null;

      final status = statusPtr.value;

      // 响应体
      var bodyBytes = Uint8List(0);
      final outLen = bodyLenPtr.value;
      if (outLen > 0 && bodyOutPtr.value != nullptr) {
        bodyBytes = Uint8List.fromList(bodyOutPtr.value.asTypedList(outLen));
        free(bodyOutPtr.value, outLen);
      }

      // 响应头（`Key: Value\n`）
      var respHeaders = const <String, String>{};
      final hLen = headersLenPtr.value;
      if (hLen > 0 && headersOutPtr.value != nullptr) {
        final text = utf8.decode(
          headersOutPtr.value.asTypedList(hLen),
          allowMalformed: true,
        );
        respHeaders = _parseHeaders(text);
        free(headersOutPtr.value, hLen);
      }

      result = SyncHttpResponse(status, bodyBytes, respHeaders);
    } catch (_) {
      result = null;
    } finally {
      malloc.free(urlPtr);
      malloc.free(methodPtr);
      malloc.free(headersPtr);
      if (bodyAlloc != nullptr) malloc.free(bodyAlloc);
      calloc.free(statusPtr);
      calloc.free(bodyOutPtr);
      calloc.free(bodyLenPtr);
      calloc.free(headersOutPtr);
      calloc.free(headersLenPtr);
    }
    return result;
  }

  /// 解析 `Key: Value\n` 格式的响应头（键统一小写，便于按名查找）
  static Map<String, String> _parseHeaders(String text) {
    final map = <String, String>{};
    for (final line in text.split('\n')) {
      final idx = line.indexOf(':');
      if (idx <= 0) continue;
      final key = line.substring(0, idx).trim().toLowerCase();
      final value = line.substring(idx + 1).trim();
      if (key.isEmpty) continue;
      map[key] = map.containsKey(key) ? '${map[key]}, $value' : value;
    }
    return map;
  }
}

/// 同步 HTTP 响应
class SyncHttpResponse {
  const SyncHttpResponse(this.code, this.bodyBytes, this.headers);

  final int code;

  /// 原始响应字节（二进制场景用它，不要走 [body]）
  final Uint8List bodyBytes;

  /// 响应头（键小写）
  final Map<String, String> headers;

  /// UTF-8 解码后的正文
  String get body => utf8.decode(bodyBytes, allowMalformed: true);

  @override
  String toString() =>
      'SyncHttpResponse($code, ${bodyBytes.length}B, ${headers.length} headers)';
}
