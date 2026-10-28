import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'app_charset.dart'; // AppCharset（GBK/Big5/EUC-KR 等）

// FFI 的 typedef 必须定义在顶层：放在类内时 lookupFunction 无法识别
// （报 “isn't a type”）。
typedef NativeRequestEx = Int32 Function(
  Pointer<Utf8> url,
  Pointer<Utf8> method,
  Pointer<Utf8> headers,
  Pointer<Uint8> body,
  IntPtr bodyLen,
  Pointer<Utf8> optionsJson,
  Pointer<Int32> outStatus,
  Pointer<Pointer<Uint8>> outBody,
  Pointer<IntPtr> outBodyLen,
  Pointer<Pointer<Uint8>> outHeaders,
  Pointer<IntPtr> outHeadersLen,
);
typedef DartRequestEx = int Function(
  Pointer<Utf8> url,
  Pointer<Utf8> method,
  Pointer<Utf8> headers,
  Pointer<Uint8> body,
  int bodyLen,
  Pointer<Utf8> optionsJson,
  Pointer<Int32> outStatus,
  Pointer<Pointer<Uint8>> outBody,
  Pointer<IntPtr> outBodyLen,
  Pointer<Pointer<Uint8>> outHeaders,
  Pointer<IntPtr> outHeadersLen,
);

typedef NativeFree = Void Function(Pointer<Uint8> ptr, IntPtr len);
typedef DartFree = void Function(Pointer<Uint8> ptr, int len);

typedef NativeLastError = Pointer<Utf8> Function();
typedef NativeVoid = Void Function();
typedef DartVoid = void Function();
typedef NativeVersion = Pointer<Utf8> Function();

/// Rust 实现的跨平台同步 HTTP（ureq + rustls）
///
/// 书源规则大量依赖「同步 HTTP」语义（原项目 Rhino 用 runBlocking 实现），
/// 而 Dart 的 HTTP 栈是异步的。这里用 Rust 提供一份三端通用实现，
/// 避免为 Windows / iOS / Android 各写一套原生代码。
///
/// - Windows：加载 `legava_http.dll`（cdylib）
/// - iOS / Android：静态链接，`DynamicLibrary.process()` 直接取符号
///
/// 行为约定（与上游 OkHttp 对齐，详见 rust/legava_http/src/lib.rs）：
/// - **原样回字节**，不按 charset 转码、不按 Content-Encoding 解压；
///   番茄系书源自己看 `Content-Encoding` 再套 `GZIPInputStream`。
/// - 4xx/5xx 也回正文（错误正文里有风控提示/登录跳转）。
/// - 进程内共享 cookie jar，跨请求保留登录态。
/// - 同步请求并发上限 16，避免批量抓取打满 fd。
class RustSyncHttp {
  RustSyncHttp._();

  static DynamicLibrary? _cached;
  static bool _unavailable = false;

  /// 最近一次失败的详细信息（原生侧错误码本身说明不了原因）
  static String? _lastError;

  /// 最近一次失败的详细信息；成功时为 null
  static String? get lastError => _lastError;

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

  /// 原生库版本号；不可用或取不到时返回 null
  static String? get version {
    final lib = _dylib();
    if (lib == null) return null;
    try {
      final fn = lib.lookupFunction<NativeVersion, NativeVersion>(
        'legava_http_version',
      );
      final ptr = fn();
      if (ptr == nullptr) return null;
      return ptr.toDartString();
    } catch (_) {
      return null;
    }
  }

  /// 清空原生侧的 cookie jar（对应上游「清除 Cookie」）
  static void clearCookies() {
    final lib = _dylib();
    if (lib == null) return;
    try {
      lib.lookupFunction<NativeVoid, DartVoid>('legava_http_clear_cookies')();
    } catch (_) {
      // 旧产物没有该符号，忽略
    }
  }

  /// 同步发起一次请求。返回 null 表示原生库不可用或请求失败。
  ///
  /// [timeout] / [followRedirects] / [maxRedirects] / [cookies] / [proxy] /
  /// [userAgent] / [maxBodyBytes] 为 null 时用原生侧默认值
  /// （30s、跟随 5 跳、带 cookie、直连）。
  static SyncHttpResponse? request(
    String url, {
    String method = 'GET',
    Map<String, String>? headers,
    List<int>? body,
    Duration? timeout,
    bool? followRedirects,
    int? maxRedirects,
    bool? cookies,
    String? proxy,
    String? userAgent,
    int? maxBodyBytes,
  }) {
    _lastError = null;
    final lib = _dylib();
    if (lib == null) {
      _lastError = '原生库不可用';
      return null;
    }

    final urlPtr = url.toNativeUtf8();
    final methodPtr = method.toNativeUtf8();
    final headerText = (headers == null || headers.isEmpty)
        ? ''
        : headers.entries.map((e) => '${e.key}: ${e.value}').join('\n');
    final headersPtr = headerText.toNativeUtf8();

    // 选项只传显式指定的项，其余交给原生侧默认值（便于以后统一调默认值）
    final optionMap = <String, dynamic>{};
    if (timeout != null) optionMap['timeoutMs'] = timeout.inMilliseconds;
    if (followRedirects != null) optionMap['followRedirects'] = followRedirects;
    if (maxRedirects != null) optionMap['maxRedirects'] = maxRedirects;
    if (cookies != null) optionMap['cookies'] = cookies;
    if (proxy != null && proxy.isNotEmpty) optionMap['proxy'] = proxy;
    if (userAgent != null && userAgent.isNotEmpty) {
      optionMap['userAgent'] = userAgent;
    }
    if (maxBodyBytes != null) optionMap['maxBodyBytes'] = maxBodyBytes;
    final optionsPtr = (optionMap.isEmpty ? '' : jsonEncode(optionMap))
        .toNativeUtf8();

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
      final fn = lib.lookupFunction<NativeRequestEx, DartRequestEx>(
        'legava_http_request_ex',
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
        optionsPtr,
        statusPtr,
        bodyOutPtr,
        bodyLenPtr,
        headersOutPtr,
        headersLenPtr,
      );
      if (rc != 0) {
        _lastError = _readLastError(lib) ?? '错误码 $rc';
        return null;
      }

      final status = statusPtr.value;

      // 响应体
      var bodyBytes = Uint8List(0);
      final outLen = bodyLenPtr.value;
      if (outLen > 0 && bodyOutPtr.value != nullptr) {
        bodyBytes = Uint8List.fromList(bodyOutPtr.value.asTypedList(outLen));
        free(bodyOutPtr.value, outLen);
      }

      // 响应头（`Key: Value\n`，同名多值会重复出现）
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
    } catch (e) {
      _lastError = '$e';
      result = null;
    } finally {
      malloc.free(urlPtr);
      malloc.free(methodPtr);
      malloc.free(headersPtr);
      malloc.free(optionsPtr);
      if (bodyAlloc != nullptr) malloc.free(bodyAlloc);
      calloc.free(statusPtr);
      calloc.free(bodyOutPtr);
      calloc.free(bodyLenPtr);
      calloc.free(headersOutPtr);
      calloc.free(headersLenPtr);
    }
    return result;
  }

  /// 读取原生侧的错误详情（指针归库所有，必须立刻复制）
  static String? _readLastError(DynamicLibrary lib) {
    try {
      final fn = lib.lookupFunction<NativeLastError, NativeLastError>(
        'legava_http_last_error',
      );
      final ptr = fn();
      if (ptr == nullptr) return null;
      final text = ptr.toDartString();
      return text.isEmpty ? null : text;
    } catch (_) {
      return null;
    }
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
  SyncHttpResponse(this.code, this.bodyBytes, this.headers);

  final int code;

  /// 原始响应字节（二进制场景用它，不要走 [body]）
  final Uint8List bodyBytes;

  /// 响应头（键小写）
  final Map<String, String> headers;

  /// `Content-Type` 里声明的 charset（没有则为 null）
  String? get charset {
    final contentType = headers['content-type'] ?? '';
    final match = RegExp(
      r'''charset\s*=\s*["']?\s*([A-Za-z0-9_\-:.]+)''',
      caseSensitive: false,
    ).firstMatch(contentType);
    final name = match?.group(1);
    return (name == null || name.isEmpty) ? null : name;
  }

  /// 正文文本（按 `Content-Type` 的 charset 解码，缺省 UTF-8）
  ///
  /// 不能无条件 `utf8.decode`：GBK/Big5 站点会整篇乱码。原项目跑在 JVM 上由
  /// OkHttp 按 charset 解码，这里等价处理。
  late final String body = _decode();

  String _decode() {
    final name = charset;
    if (name != null) {
      final encoding = AppCharset.getByName(name);
      if (encoding != null) {
        try {
          return encoding.decode(bodyBytes);
        } catch (_) {
          // 声明与实际不符时退回 UTF-8（allowMalformed 保证不抛）
        }
      }
    }
    return utf8.decode(bodyBytes, allowMalformed: true);
  }

  @override
  String toString() =>
      'SyncHttpResponse($code, ${bodyBytes.length}B, ${headers.length} headers)';
}
