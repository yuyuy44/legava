import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

/// 同步 HTTP 响应
class SyncHttpResponse {
  const SyncHttpResponse(this.code, this.body, this.bodyBytes, this.headers);

  final int code;

  /// UTF-8 解码后的正文（可能因乱码丢失字节，二进制场景请用 [bodyBytes]）
  final String body;

  /// 原始正文字节
  final Uint8List bodyBytes;

  /// 响应头（键统一小写）
  final Map<String, String> headers;

  @override
  String toString() =>
      'SyncHttpResponse($code, ${bodyBytes.length} bytes, ${headers.length} headers)';
}

/// WinHTTP 同步 HTTP 客户端（仅 Windows）
///
/// 用途：验证 `Packages.java.net.URL.openConnection()` 所需的**同步阻塞**
/// 语义能否在 Dart 侧成立。番茄系书源 `FQ_hpost` 依赖它做设备注册。
///
/// 注意：这是 P0 原型，只覆盖 GET/POST + 自定义头 + 请求体 + 状态码 + 正文。
/// 不处理重定向跟随、gzip 解压与代理。
class WinHttpSync {
  WinHttpSync._();

  static DynamicLibrary? _lib;

  static DynamicLibrary get _dll {
    final cached = _lib;
    if (cached != null) return cached;
    if (!Platform.isWindows) {
      throw UnsupportedError('WinHttpSync 仅支持 Windows');
    }
    return _lib = DynamicLibrary.open('winhttp.dll');
  }

  // ---------- WinHTTP 入口 ----------
  static int _open(Pointer<Utf16> agent) => _dll
      .lookupFunction<
        IntPtr Function(
          Pointer<Utf16>,
          Uint32,
          Pointer<Utf16>,
          Pointer<Utf16>,
          Uint32,
        ),
        int Function(Pointer<Utf16>, int, Pointer<Utf16>, Pointer<Utf16>, int)
      >('WinHttpOpen')(agent, 0, nullptr, nullptr, 0);

  static int _connect(int session, Pointer<Utf16> host, int port) => _dll
      .lookupFunction<
        IntPtr Function(IntPtr, Pointer<Utf16>, Uint16, Uint32),
        int Function(int, Pointer<Utf16>, int, int)
      >('WinHttpConnect')(session, host, port, 0);

  static int _openRequest(
    int conn,
    Pointer<Utf16> verb,
    Pointer<Utf16> path,
    int flags,
  ) => _dll
      .lookupFunction<
        IntPtr Function(
          IntPtr,
          Pointer<Utf16>,
          Pointer<Utf16>,
          Pointer<Utf16>,
          Pointer<Utf16>,
          Pointer<Pointer<Utf16>>,
          Uint32,
        ),
        int Function(
          int,
          Pointer<Utf16>,
          Pointer<Utf16>,
          Pointer<Utf16>,
          Pointer<Utf16>,
          Pointer<Pointer<Utf16>>,
          int,
        )
      >('WinHttpOpenRequest')(
        conn,
        verb,
        path,
        nullptr,
        nullptr,
        nullptr,
        flags,
      );

  static int _sendRequest(
    int request,
    Pointer<Utf16> headers,
    Pointer<Uint8> body,
    int bodyLength,
  ) => _dll
      .lookupFunction<
        Int32 Function(
          IntPtr,
          Pointer<Utf16>,
          Int32,
          Pointer<Void>,
          Uint32,
          Uint32,
          IntPtr,
        ),
        int Function(int, Pointer<Utf16>, int, Pointer<Void>, int, int, int)
      >('WinHttpSendRequest')(
        request,
        headers,
        -1,
        body.cast(),
        bodyLength,
        bodyLength,
        0,
      );

  static int _receiveResponse(int request) => _dll
      .lookupFunction<
        Int32 Function(IntPtr, Pointer<Void>),
        int Function(int, Pointer<Void>)
      >('WinHttpReceiveResponse')(request, nullptr);

  static int _queryStatusCode(int request) {
    // WINHTTP_QUERY_STATUS_CODE(19) | WINHTTP_QUERY_FLAG_NUMBER(0x20000000)
    const infoLevel = 0x20000013;
    final codePtr = calloc<Uint32>();
    final lenPtr = calloc<Uint32>()..value = 4;
    try {
      final ok = _dll
          .lookupFunction<
            Int32 Function(
              IntPtr,
              Uint32,
              Pointer<Utf16>,
              Pointer<Void>,
              Pointer<Uint32>,
              Pointer<Uint32>,
            ),
            int Function(
              int,
              int,
              Pointer<Utf16>,
              Pointer<Void>,
              Pointer<Uint32>,
              Pointer<Uint32>,
            )
          >('WinHttpQueryHeaders')(
            request,
            infoLevel,
            nullptr,
            codePtr.cast(),
            lenPtr,
            nullptr,
          );
      return ok == 0 ? -1 : codePtr.value;
    } finally {
      calloc.free(codePtr);
      calloc.free(lenPtr);
    }
  }

  /// 查询原始响应头（CRLF 分隔），解析成小写键的 Map
  static Map<String, String> _queryRawHeaders(int request) {
    const rawFlag = 22; // WINHTTP_QUERY_RAW_HEADERS_CRLF
    final lenPtr = calloc<Uint32>();
    try {
      final query = _dll
          .lookupFunction<
            Int32 Function(
              IntPtr,
              Uint32,
              Pointer<Utf16>,
              Pointer<Void>,
              Pointer<Uint32>,
              Pointer<Uint32>,
            ),
            int Function(
              int,
              int,
              Pointer<Utf16>,
              Pointer<Void>,
              Pointer<Uint32>,
              Pointer<Uint32>,
            )
          >('WinHttpQueryHeaders');

      // 第一次调用只取所需长度（返回 false + ERROR_INSUFFICIENT_BUFFER）
      query(request, rawFlag, nullptr, nullptr, lenPtr, nullptr);
      final bytesNeeded = lenPtr.value;
      if (bytesNeeded == 0) return const {};

      final buffer = calloc<Uint16>(bytesNeeded ~/ 2 + 2);
      try {
        lenPtr.value = bytesNeeded;
        final ok = query(
          request,
          rawFlag,
          nullptr,
          buffer.cast(),
          lenPtr,
          nullptr,
        );
        if (ok == 0) return const {};
        final text = buffer.cast<Utf16>().toDartString();
        final map = <String, String>{};
        for (final line in text.split('\r\n')) {
          final idx = line.indexOf(':');
          if (idx <= 0) continue;
          final key = line.substring(0, idx).trim().toLowerCase();
          final value = line.substring(idx + 1).trim();
          if (key.isEmpty) continue;
          map[key] = map.containsKey(key) ? '${map[key]}, $value' : value;
        }
        return map;
      } finally {
        calloc.free(buffer);
      }
    } catch (_) {
      return const {};
    } finally {
      calloc.free(lenPtr);
    }
  }

  static Uint8List _readAll(int request) {
    const chunk = 16384;
    final buffer = calloc<Uint8>(chunk);
    final read = calloc<Uint32>();
    final out = BytesBuilder(copy: false);
    try {
      final reader = _dll
          .lookupFunction<
            Int32 Function(IntPtr, Pointer<Void>, Uint32, Pointer<Uint32>),
            int Function(int, Pointer<Void>, int, Pointer<Uint32>)
          >('WinHttpReadData');
      while (true) {
        read.value = 0;
        final ok = reader(request, buffer.cast(), chunk, read);
        if (ok == 0 || read.value == 0) break;
        out.add(buffer.asTypedList(read.value).toList(growable: false));
      }
    } finally {
      calloc.free(buffer);
      calloc.free(read);
    }
    return out.toBytes();
  }

  static void _close(int handle) => _dll
      .lookupFunction<Int32 Function(IntPtr), int Function(int)>(
        'WinHttpCloseHandle',
      )(handle);

  static int _lastError() => DynamicLibrary.open('kernel32.dll')
      .lookupFunction<Uint32 Function(), int Function()>('GetLastError')();

  /// 复用的 WinHTTP 会话
  ///
  /// 注册类书源（如番茄 FQ_registerOne）依赖服务端下发的 Cookie 串联后续
  /// 请求，而 Cookie 只在同一 session 内自动维护，故不能每次新建。
  static int? _sessionCache;

  static int _sharedSession() {
    final cached = _sessionCache;
    if (cached != null && cached != 0) return cached;
    final agent = 'legava-spike'.toNativeUtf16();
    try {
      final handle = _open(agent);
      _sessionCache = handle;
      return handle;
    } finally {
      malloc.free(agent);
    }
  }

  /// 同步发起一次 HTTP 请求（阻塞直到响应读完）
  static SyncHttpResponse request(
    String url, {
    String method = 'GET',
    Map<String, String>? headers,
    List<int>? body,
  }) {
    final uri = Uri.parse(url);
    final secure = uri.scheme == 'https';
    final port = uri.hasPort ? uri.port : (secure ? 443 : 80);
    final path = uri.hasQuery
        ? '${uri.path.isEmpty ? '/' : uri.path}?${uri.query}'
        : (uri.path.isEmpty ? '/' : uri.path);

    final hostPtr = uri.host.toNativeUtf16();
    final verbPtr = method.toNativeUtf16();
    final pathPtr = path.toNativeUtf16();

    var conn = 0;
    var request = 0;
    try {
      final session = _sharedSession();
      if (session == 0) throw StateError('WinHttpOpen 失败: ${_lastError()}');
      conn = _connect(session, hostPtr, port);
      if (conn == 0) throw StateError('WinHttpConnect 失败: ${_lastError()}');
      // WINHTTP_FLAG_SECURE = 0x00800000
      request = _openRequest(conn, verbPtr, pathPtr, secure ? 0x00800000 : 0);
      if (request == 0) {
        throw StateError('WinHttpOpenRequest 失败: ${_lastError()}');
      }

      Pointer<Utf16> headersPtr = nullptr;
      if (headers != null && headers.isNotEmpty) {
        headersPtr = headers.entries
            .map((e) => '${e.key}: ${e.value}')
            .join('\r\n')
            .toNativeUtf16();
      }
      Pointer<Uint8> bodyPtr = nullptr;
      var bodyLength = 0;
      if (body != null && body.isNotEmpty) {
        bodyLength = body.length;
        bodyPtr = calloc<Uint8>(bodyLength);
        bodyPtr.asTypedList(bodyLength).setAll(0, body);
      }
      try {
        if (_sendRequest(request, headersPtr, bodyPtr, bodyLength) == 0) {
          throw StateError('WinHttpSendRequest 失败: ${_lastError()}');
        }
        if (_receiveResponse(request) == 0) {
          throw StateError('WinHttpReceiveResponse 失败: ${_lastError()}');
        }
        final code = _queryStatusCode(request);
        final headers = _queryRawHeaders(request);
        final bytes = _readAll(request);
        return SyncHttpResponse(
          code,
          utf8.decode(bytes, allowMalformed: true),
          bytes,
          headers,
        );
      } finally {
        if (headersPtr != nullptr) malloc.free(headersPtr);
        if (bodyPtr != nullptr) calloc.free(bodyPtr);
      }
    } finally {
      if (request != 0) _close(request);
      if (conn != 0) _close(conn);
      malloc.free(hostPtr);
      malloc.free(verbPtr);
      malloc.free(pathPtr);
    }
  }
}
