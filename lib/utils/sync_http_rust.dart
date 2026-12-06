import 'dart:convert';
import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'app_charset.dart'; // AppCharset（GBK/Big5/EUC-KR 等）
import 'rust_lib.dart'; // RustLib（原生库统一入口）
import '../helpers/http/cookie_store.dart'; // cookieStore（进程级持久 Cookie）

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

/// v2：额外返回最终 URL 与是否重定向（`legava_http_request_ex2`）
typedef NativeRequestEx2 = Int32 Function(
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
  Pointer<Pointer<Uint8>> outFinalUrl,
  Pointer<IntPtr> outFinalUrlLen,
  Pointer<Int32> outRedirected,
);
typedef DartRequestEx2 = int Function(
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
  Pointer<Pointer<Uint8>> outFinalUrl,
  Pointer<IntPtr> outFinalUrlLen,
  Pointer<Int32> outRedirected,
);

/// 流式下载（`legava_http_open` / `read` / `cancel` / `close`）
typedef NativeOpen = Int32 Function(
  Pointer<Utf8> url,
  Pointer<Utf8> method,
  Pointer<Utf8> headers,
  Pointer<Uint8> body,
  IntPtr bodyLen,
  Pointer<Utf8> optionsJson,
  Pointer<Uint64> outId,
  Pointer<Int32> outStatus,
  Pointer<Pointer<Uint8>> outHeaders,
  Pointer<IntPtr> outHeadersLen,
  Pointer<Int64> outTotal,
  Pointer<Pointer<Uint8>> outFinalUrl,
  Pointer<IntPtr> outFinalUrlLen,
);
typedef DartOpen = int Function(
  Pointer<Utf8> url,
  Pointer<Utf8> method,
  Pointer<Utf8> headers,
  Pointer<Uint8> body,
  int bodyLen,
  Pointer<Utf8> optionsJson,
  Pointer<Uint64> outId,
  Pointer<Int32> outStatus,
  Pointer<Pointer<Uint8>> outHeaders,
  Pointer<IntPtr> outHeadersLen,
  Pointer<Int64> outTotal,
  Pointer<Pointer<Uint8>> outFinalUrl,
  Pointer<IntPtr> outFinalUrlLen,
);
typedef NativeStreamRead = Int32 Function(
  Uint64 id,
  Pointer<Uint8> buf,
  IntPtr cap,
);
typedef DartStreamRead = int Function(int id, Pointer<Uint8> buf, int cap);
typedef NativeStreamCancel = Void Function(Uint64 id);
typedef DartStreamCancel = void Function(int id);
typedef NativeRequestCancel = Void Function(Uint64 id);
typedef DartRequestCancel = void Function(int id);
typedef NativeStreamClose = Int32 Function(Uint64 id);
typedef DartStreamClose = int Function(int id);

typedef NativeLastError = Pointer<Utf8> Function();

/// 全局自定义 Hosts（进程级，跨 isolate 共享）
typedef NativeSetCustomHosts = Int32 Function(Pointer<Utf8> hosts);
typedef DartSetCustomHosts = int Function(Pointer<Utf8> hosts);

typedef NativeVoid = Void Function();
typedef DartVoid = void Function();

/// 按 DynamicLibrary 实例缓存已解析的 FFI 符号。
///
/// `lookupFunction` 每次都会动态生成 Dart 闭包，在封面/漫画热路径上重复调用
/// 有明显开销。库实例变化（测试注入/热重载）时自动重建。
class _RustSymbols {
  _RustSymbols(this.library);

  final DynamicLibrary library;

  DartSetCustomHosts? _setCustomHosts;
  DartVoid? _clearCookies;
  DartFree? _free;
  DartRequestEx2? _requestEx2;
  DartRequestEx? _requestEx;
  NativeLastError? _lastError;
  DartOpen? _open;
  DartStreamCancel? _streamCancel;
  DartRequestCancel? _requestCancel;
  DartStreamRead? _streamRead;
  DartStreamClose? _streamClose;

  DartSetCustomHosts get setCustomHosts => _setCustomHosts ??= library
      .lookupFunction<NativeSetCustomHosts, DartSetCustomHosts>(
        'legava_http_set_custom_hosts',
      );
  DartVoid get clearCookies => _clearCookies ??= library
      .lookupFunction<NativeVoid, DartVoid>('legava_http_clear_cookies');
  DartFree get free => _free ??= library.lookupFunction<NativeFree, DartFree>(
    'legava_bytes_free',
  );
  DartRequestEx2 get requestEx2 =>
      _requestEx2 ??= library.lookupFunction<NativeRequestEx2, DartRequestEx2>(
        'legava_http_request_ex2',
      );
  DartRequestEx get requestEx => _requestEx ??= library
      .lookupFunction<NativeRequestEx, DartRequestEx>('legava_http_request_ex');
  NativeLastError get lastError =>
      _lastError ??= library.lookupFunction<NativeLastError, NativeLastError>(
        'legava_http_last_error',
      );
  DartOpen get open => _open ??= library.lookupFunction<NativeOpen, DartOpen>(
    'legava_http_open',
  );
  DartStreamCancel get streamCancel => _streamCancel ??= library
      .lookupFunction<NativeStreamCancel, DartStreamCancel>(
        'legava_http_cancel',
      );
  DartRequestCancel get requestCancel => _requestCancel ??= library
      .lookupFunction<NativeRequestCancel, DartRequestCancel>(
        'legava_http_cancel_request',
      );
  DartStreamRead get streamRead => _streamRead ??= library
      .lookupFunction<NativeStreamRead, DartStreamRead>('legava_http_read');
  DartStreamClose get streamClose => _streamClose ??= library
      .lookupFunction<NativeStreamClose, DartStreamClose>('legava_http_close');
}

_RustSymbols? _symbols;

_RustSymbols _symbolsFor(DynamicLibrary library) {
  final current = _symbols;
  if (current != null && current.library == library) return current;
  final created = _RustSymbols(library);
  _symbols = created;
  return created;
}

/// Rust 实现的跨平台同步 HTTP（ureq + rustls）
///
/// 书源规则大量依赖「同步 HTTP」语义（原项目 Rhino 用 runBlocking 实现），
/// 而 Dart 的 HTTP 栈是异步的。这里用 Rust 提供一份三端通用实现，
/// 避免为 Windows / iOS / Android 各写一套原生代码。
///
/// - Windows：加载 `legava_http.dll`（cdylib，与 exe 同目录）
/// - Android：加载 `liblegava_http.so`（cdylib，打进 `jniLibs/<abi>/`）
/// - iOS：静态链接，`DynamicLibrary.process()` 直接取符号
///
/// 行为约定（与上游 OkHttp 对齐，详见 rust/legava_http/src/lib.rs）：
/// - **原样回字节**，不按 charset 转码、不按 Content-Encoding 解压；
///   番茄系书源自己看 `Content-Encoding` 再套 `GZIPInputStream`。
/// - 4xx/5xx 也回正文（错误正文里有风控提示/登录跳转）。
/// - 进程内共享 cookie jar，跨请求保留登录态。
/// - 同步请求并发上限 16，避免批量抓取打满 fd。
class RustSyncHttp {
  RustSyncHttp._();

  /// 最近一次失败的详细信息（原生侧错误码本身说明不了原因）
  static String? _lastError;

  /// 最近一次失败的详细信息；成功时为 null
  static String? get lastError => _lastError;

  /// 原生库是否可用
  static bool get isAvailable => RustLib.isAvailable;

  /// 原生库版本号；不可用或取不到时返回 null
  static String? get version => RustLib.version;

  /// 最近一次成功写入原生侧的 Hosts，值没变时跳过 FFI 调用
  static String? _lastAppliedHosts;

  /// 把全局自定义 Hosts 同步到 Rust。
  ///
  /// Rust 的静态状态是**进程级**的，主 isolate 写一次，所有 worker isolate
  /// 的请求都能读到；不必把整张表塞进每次请求的 options。
  /// 原生库不可用或旧产物缺符号时静默忽略（纯 Dart 环境本来也没有 HTTP 栈）。
  /// 返回 0 表示成功；-1 表示原生库不可用 / 旧 DLL 缺符号；
  /// 其它值为 Rust 侧错误码（UTF-8 或 JSON 格式错误）。
  static int setCustomHosts(String hosts) {
    if (_lastAppliedHosts == hosts) return 0;
    final lib = RustLib.instance;
    if (lib == null) return -1;
    try {
      final ptr = hosts.toNativeUtf8();
      final code = _symbolsFor(lib).setCustomHosts(ptr);
      calloc.free(ptr);
      if (code == 0) _lastAppliedHosts = hosts;
      return code;
    } catch (_) {
      // 旧 DLL 没有该符号：降级为无自定义 Hosts，不影响其它请求
      return -1;
    }
  }

  /// 清空原生侧的 cookie jar（对应上游「清除 Cookie」）
  static void clearCookies() {
    final lib = RustLib.instance;
    if (lib == null) return;
    try {
      _symbolsFor(lib).clearCookies();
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
    int? cancelId,
    String? dnsIp,
  }) {
    _lastError = null;
    final lib = RustLib.instance;
    if (lib == null) {
      _lastError = '原生库不可用';
      return null;
    }

    final urlPtr = url.toNativeUtf8();
    final methodPtr = method.toNativeUtf8();

    // Cookie 持久化：Rust 侧的 jar 是进程内 OnceLock（重启即丢），上游
    // CookieStore 落 Room。让 Dart 的 cookieStore（已持久化到数据库）成为
    // 持久层——请求前注入，响应后回写。
    //
    // 只在调用方没自己给 Cookie 头时注入：显式指定的登录态优先级更高，
    // 且注入后 Rust 的 `!has_cookie` 分支不会再重复塞一份。
    // cookies: false 是「完全禁用 Cookie」的开关，持久层也要跟着关
    final headerText = withPersistedCookie(
      url,
      headers,
      enabled: cookies != false,
    );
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
    if (cancelId != null) optionMap['cancelId'] = cancelId;
    if (dnsIp != null && dnsIp.isNotEmpty) optionMap['dnsIp'] = dnsIp;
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
    final finalUrlOutPtr = calloc<Pointer<Uint8>>();
    final finalUrlLenPtr = calloc<IntPtr>();
    final redirectedPtr = calloc<Int32>();

    SyncHttpResponse? result;
    try {
      final symbols = _symbolsFor(lib);
      final free = symbols.free;

      // 优先用 v2（带最终 URL / 重定向标记）；旧产物没有该符号时回落 v1，
      // 只是拿不到 finalUrl（Android/iOS 的 .so/.a 没重新构建时走这条）。
      int rc;
      if (lib.providesSymbol('legava_http_request_ex2')) {
        final fn = symbols.requestEx2;
        rc = fn(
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
          finalUrlOutPtr,
          finalUrlLenPtr,
          redirectedPtr,
        );
      } else {
        final fn = symbols.requestEx;
        rc = fn(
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
      }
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
      var rawHeadersText = '';
      final hLen = headersLenPtr.value;
      if (hLen > 0 && headersOutPtr.value != nullptr) {
        final text = utf8.decode(
          headersOutPtr.value.asTypedList(hLen),
          allowMalformed: true,
        );
        rawHeadersText = text;
        respHeaders = parseHeaders(text);
        free(headersOutPtr.value, hLen);
      }

      // 最终 URL（重定向后）；旧产物没有该符号时为空串
      var finalUrl = '';
      final uLen = finalUrlLenPtr.value;
      if (uLen > 0 && finalUrlOutPtr.value != nullptr) {
        finalUrl = utf8.decode(
          finalUrlOutPtr.value.asTypedList(uLen),
          allowMalformed: true,
        );
        free(finalUrlOutPtr.value, uLen);
      }

      result = SyncHttpResponse(
        status,
        bodyBytes,
        respHeaders,
        finalUrl: finalUrl.isEmpty ? url : finalUrl,
        redirected: redirectedPtr.value != 0,
        rawHeaders: rawHeadersText,
      );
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
      calloc.free(finalUrlOutPtr);
      calloc.free(finalUrlLenPtr);
      calloc.free(redirectedPtr);
    }
    if (result != null && cookies != false) {
      final target = result.finalUrl.isNotEmpty ? result.finalUrl : url;
      persistResponseCookies(target, result.rawHeaders);
    }
    return result;
  }

  /// 请求头文本：在没有显式 Cookie 头时补上持久化的登录态
  ///
  /// 上游 `CookieStore` 把 Cookie 按二级域名落库，本端 Rust 的 jar 只是
  /// 进程内 OnceLock。重启后 Rust jar 为空，若不注入这里，所有走同步栈的
  /// 请求（java.ajax / pkgSyncHttp / 下载）都会丢登录态。
  static String withPersistedCookie(
    String url,
    Map<String, String>? headers, {
    bool enabled = true,
  }) {
    final effective = <String, String>{...?headers};
    final hasCookie = effective.keys.any((k) => k.toLowerCase() == 'cookie');
    if (enabled && !hasCookie) {
      try {
        final persisted = cookieStore.getCookie(url);
        if (persisted != null && persisted.isNotEmpty) {
          effective['Cookie'] = persisted;
        }
      } catch (_) {
        // 存储未初始化时不阻断请求
      }
    }
    if (effective.isEmpty) return '';
    return effective.entries.map((e) => '${e.key}: ${e.value}').join('\n');
  }

  /// 把响应里的 Set-Cookie 回写持久化 CookieStore
  ///
  /// `respHeaders` 是合并后的 Map，多值 Set-Cookie 会被拼坏；必须用原始
  /// 头文本逐条取。只取 `name=value`，属性（Path/Expires/Secure）由
  /// CookieStore 按上游的二级域名语义处理。
  static void persistResponseCookies(String url, String rawHeaders) {
    if (rawHeaders.isEmpty ||
        !rawHeaders.toLowerCase().contains('set-cookie')) {
      return;
    }
    final pairs = <String>[];
    for (final line in rawHeaders.split('\n')) {
      final idx = line.indexOf(':');
      if (idx <= 0) continue;
      if (line.substring(0, idx).trim().toLowerCase() != 'set-cookie') {
        continue;
      }
      final nameValue = line.substring(idx + 1).trim().split(';').first.trim();
      if (nameValue.contains('=')) pairs.add(nameValue);
    }
    if (pairs.isEmpty) return;
    try {
      cookieStore.replaceCookie(url, pairs.join('; '));
    } catch (_) {
      // Cookie 落库失败不应影响请求结果
    }
  }

  /// 读取原生侧的错误详情（指针归库所有，必须立刻复制）
  static String? _readLastError(DynamicLibrary lib) {
    try {
      final fn = _symbolsFor(lib).lastError;
      final ptr = fn();
      if (ptr == nullptr) return null;
      final text = ptr.toDartString();
      return text.isEmpty ? null : text;
    } catch (_) {
      return null;
    }
  }

  /// 打开一个流式响应（下载用）
  ///
  /// 为什么不用 [request]：书籍文件几十上百 MB，整包进内存会 OOM，而且没有
  /// 中间进度、取消只能等整包读完。这里返回句柄，由调用方按块读。
  static RustStream? openStream(
    String url, {
    String method = 'GET',
    Map<String, String>? headers,
    List<int>? body,
    Duration? timeout,
    bool? followRedirects,
    String? proxy,
    String? userAgent,
  }) {
    _lastError = null;
    final lib = RustLib.instance;
    if (lib == null) {
      _lastError = '原生库不可用';
      return null;
    }

    final urlPtr = url.toNativeUtf8();
    final methodPtr = method.toNativeUtf8();
    // 下载路径同样要带持久化登录态
    final headerText = withPersistedCookie(url, headers);
    final headersPtr = headerText.toNativeUtf8();

    final optionMap = <String, dynamic>{};
    if (timeout != null) optionMap['timeoutMs'] = timeout.inMilliseconds;
    if (followRedirects != null) optionMap['followRedirects'] = followRedirects;
    if (proxy != null && proxy.isNotEmpty) optionMap['proxy'] = proxy;
    if (userAgent != null && userAgent.isNotEmpty) {
      optionMap['userAgent'] = userAgent;
    }
    final optionsPtr = (optionMap.isEmpty ? '' : jsonEncode(optionMap))
        .toNativeUtf8();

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

    final idPtr = calloc<Uint64>();
    final statusPtr = calloc<Int32>();
    final headersOutPtr = calloc<Pointer<Uint8>>();
    final headersLenPtr = calloc<IntPtr>();
    final totalPtr = calloc<Int64>();
    final finalUrlOutPtr = calloc<Pointer<Uint8>>();
    final finalUrlLenPtr = calloc<IntPtr>();

    try {
      final symbols = _symbolsFor(lib);
      final fn = symbols.open;
      final free = symbols.free;
      final rc = fn(
        urlPtr,
        methodPtr,
        headersPtr,
        bodyPtr,
        bodyLen,
        optionsPtr,
        idPtr,
        statusPtr,
        headersOutPtr,
        headersLenPtr,
        totalPtr,
        finalUrlOutPtr,
        finalUrlLenPtr,
      );
      if (rc != 0) {
        _lastError = _readLastError(lib) ?? '错误码 $rc';
        return null;
      }

      var respHeaders = const <String, String>{};
      final hLen = headersLenPtr.value;
      if (hLen > 0 && headersOutPtr.value != nullptr) {
        respHeaders = parseHeaders(
          utf8.decode(
            headersOutPtr.value.asTypedList(hLen),
            allowMalformed: true,
          ),
        );
        free(headersOutPtr.value, hLen);
      }

      var finalUrl = url;
      final uLen = finalUrlLenPtr.value;
      if (uLen > 0 && finalUrlOutPtr.value != nullptr) {
        finalUrl = utf8.decode(
          finalUrlOutPtr.value.asTypedList(uLen),
          allowMalformed: true,
        );
        free(finalUrlOutPtr.value, uLen);
      }

      return RustStream._(
        id: idPtr.value,
        status: statusPtr.value,
        headers: respHeaders,
        totalBytes: totalPtr.value,
        finalUrl: finalUrl,
      );
    } catch (e) {
      _lastError = '$e';
      return null;
    } finally {
      malloc.free(urlPtr);
      malloc.free(methodPtr);
      malloc.free(headersPtr);
      malloc.free(optionsPtr);
      if (bodyAlloc != nullptr) malloc.free(bodyAlloc);
      calloc.free(idPtr);
      calloc.free(statusPtr);
      calloc.free(headersOutPtr);
      calloc.free(headersLenPtr);
      calloc.free(totalPtr);
      calloc.free(finalUrlOutPtr);
      calloc.free(finalUrlLenPtr);
    }
  }

  /// 请求取消某个流（**可以在任意 isolate 调用**：标志在 Rust 侧共享）
  ///
  /// 故意不碰流的锁，所以即使 read 正阻塞在 socket 上也能立刻生效。
  static void cancelStream(int id) {
    final lib = RustLib.instance;
    if (lib == null) return;
    try {
      _symbolsFor(lib).streamCancel(id);
    } catch (_) {
      // 旧产物没有该符号
    }
  }

  /// 取消一个普通请求（封面这类一次性请求）
  ///
  /// 同样**可以在任意 isolate 调用**：Rust 侧的标志是进程级共享的，
  /// 主 isolate 直接翻一下就能让 worker 里阻塞的读循环在下一个 64KB 边界放弃。
  /// 只能中断「读响应体」阶段——建连 / 等响应头是同步阻塞的，打不断。
  static void cancelRequest(int id) {
    final lib = RustLib.instance;
    if (lib == null) return;
    try {
      _symbolsFor(lib).requestCancel(id);
    } catch (_) {
      // 旧产物没有该符号
    }
  }

  /// 解析 `Key: Value\n` 格式的响应头（键统一小写，便于按名查找）
  static Map<String, String> parseHeaders(String text) {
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
  SyncHttpResponse(
    this.code,
    this.bodyBytes,
    this.headers, {
    String? finalUrl,
    this.redirected = false,
    this.rawHeaders = '',
  }) : finalUrl = finalUrl ?? '';

  final int code;

  /// 原始响应字节（二进制场景用它，不要走 [body]）
  final Uint8List bodyBytes;

  /// 响应头（键小写）
  final Map<String, String> headers;

  /// 重定向后的最终 URL（无重定向时等于请求 URL）
  ///
  /// 对应 Dio 的 `Response.realUri`：`web_book` 用它判断
  /// 「服务端把地址换了」，从而决定是否把新地址写回书源。
  final String finalUrl;

  /// 是否发生过重定向（ureq 不暴露完整跳转链，只能判定有没有）
  final bool redirected;

  /// 原始响应头文本（`Key: Value\n`，同名多值重复出现）
  ///
  /// [headers] 是合并后的 Map，`Set-Cookie` 多值会被拼在一起无法还原；
  /// 需要逐条处理 `Set-Cookie`（写 CookieStore）时必须用这个。
  final String rawHeaders;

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

/// 流式响应句柄（下载用）
///
/// 用法：`openStream` 拿到句柄后循环 [read]，结束（空 [Uint8List]）或出错
/// （null）时 [close]。取消在**任意 isolate** 调用 [cancel] 都能立刻生效。
class RustStream {
  RustStream._({
    required this.id,
    required this.status,
    required this.headers,
    required this.totalBytes,
    required this.finalUrl,
  });

  final int id;

  /// HTTP 状态码（4xx/5xx 也会正常打开，由调用方判断）
  final int status;
  final Map<String, String> headers;

  /// `Content-Length`；未知时为 -1
  final int totalBytes;

  /// 重定向后的最终 URL
  final String finalUrl;

  bool _closed = false;

  /// 读一块。
  ///
  /// - 返回非空 `Uint8List`：本次读到的数据
  /// - 返回**空** `Uint8List`：读完了（EOF）
  /// - 返回 `null`：出错或被取消（原因见 [RustSyncHttp.lastError]）
  Uint8List? read([int capacity = 64 * 1024]) {
    if (_closed) return null;
    final lib = RustLib.instance;
    if (lib == null) return null;
    final buf = calloc<Uint8>(capacity);
    try {
      final fn = _symbolsFor(lib).streamRead;
      final n = fn(id, buf, capacity);
      if (n > 0) {
        return Uint8List.fromList(buf.asTypedList(n));
      }
      if (n == 0) return Uint8List(0);
      return null;
    } catch (_) {
      return null;
    } finally {
      calloc.free(buf);
    }
  }

  /// 请求取消（下一次 [read] 会返回 null）
  void cancel() => RustSyncHttp.cancelStream(id);

  /// 关闭句柄并归还并发许可（重复调用安全）
  void close() {
    if (_closed) return;
    _closed = true;
    final lib = RustLib.instance;
    if (lib == null) return;
    try {
      _symbolsFor(lib).streamClose(id);
    } catch (_) {
      // 旧产物没有该符号
    }
  }
}
