/// HTTP 响应类 - 对应原 Android 项目的 StrResponse.kt
///
/// 封装 HTTP 请求的响应信息，支持 http 和 Dio 两种客户端
library;

import 'dart:convert'; // utf8
import 'dart:typed_data'; // Uint8List

import 'package:dio/dio.dart';
import 'package:http/http.dart' as http;

import '../../utils/app_charset.dart'; // AppCharset（Charset.forName 对齐）
import '../../utils/sync_http_rust.dart'; // SyncHttpResponse（Rust 单栈响应）
import 'decompress_interceptor.dart'; // DecompressInterceptor.decode
import '../../utils/encoding_detect.dart'; // EncodingDetect（HTML meta 探测）

/// HTTP 响应
class StrResponse {
  /// Dio 原始响应（如果使用 Dio）
  final Response? dioResponse;

  /// http 原始响应（如果使用 http 包）
  final http.Response? httpResponse;

  /// 响应体（字符串）
  final String? body;

  /// 错误响应体
  final String? errorBody;

  /// 最终 URL（处理重定向后）
  final String url;

  /// 状态码
  final int code;

  /// 状态消息
  final String message;

  /// 原始响应头（Rust 单栈路径用；Dio 路径为 null）
  ///
  /// `headers` getter 优先返回它——Rust 路径没有 `dioResponse`，
  /// 不补这个字段书源里 `response.headers` 会拿到空 Map。
  final Map<String, String>? rawHeaders;

  /// 请求耗时（毫秒）
  ///
  /// 对应上游 `StrResponse.callTime()`：成功时为耗时毫秒数，错误时为
  /// -1..-7 的错误码。本端目前只记录实际耗时，错误响应为 0。
  final int callTime;

  StrResponse({
    this.dioResponse,
    this.rawHeaders,
    this.httpResponse,
    this.body,
    this.errorBody,
    required this.url,
    required this.code,
    required this.message,
    this.callTime = 0,
  });

  /// 转为注入 JS 的 bindings 结构
  ///
  /// 原项目（Rhino）把响应对象直接放入 bindings，规则普遍通过 `result.body`
  /// 访问响应体。这里提供等价的字段，供 AnalyzeRule 注入为 JS 对象，
  /// 否则 `result.body` 会取到 undefined。
  Map<String, dynamic> toJsonBindings() => {
    'body': body,
    'errorBody': errorBody,
    'url': url,
    'code': code,
    'message': message,
    'headers': headers,
    'callTime': callTime,
  };

  /// content-type 里的 charset 参数
  static final RegExp _charsetRegex = RegExp(
    r'''charset\s*=\s*["']?([^;"'\s]+)''',
    caseSensitive: false,
  );

  /// 解码正文（对齐上游 `OkHttpUtils.ResponseBody.text()`）
  ///
  /// 顺序：响应头 charset → HTML `<meta>` 声明（EncodingDetect）→ UTF-8。
  ///
  /// 只看响应头是不够的：大量 GBK 站点的 `Content-Type` 不带 charset，
  /// 只在页面里写 `<meta http-equiv="Content-Type" content="text/html;
  /// charset=gb2312">`。这类站点此前整页乱码（书名/正文全成 `��Ʒ`），
  /// 规则再正确也解析不出内容。
  static String _decodeBody(Uint8List bytes, String? contentType) {
    // 上游先 removeUTF8BOM，避免正文首个字符是 \uFEFF
    if (bytes.length >= 3 &&
        bytes[0] == 0xEF &&
        bytes[1] == 0xBB &&
        bytes[2] == 0xBF) {
      bytes = Uint8List.sublistView(bytes, 3);
    }

    var charsetName = contentType == null
        ? null
        : _charsetRegex.firstMatch(contentType)?.group(1);
    if (charsetName == null || charsetName.isEmpty) {
      charsetName = EncodingDetect.getHtmlEncodeSync(bytes);
    }
    if (charsetName == null || charsetName.isEmpty) {
      return utf8.decode(bytes, allowMalformed: true);
    }
    final encoding = AppCharset.getByName(charsetName, utf8);
    if (encoding == null) {
      return utf8.decode(bytes, allowMalformed: true);
    }
    try {
      return encoding.decode(bytes);
    } catch (_) {
      return utf8.decode(bytes, allowMalformed: true);
    }
  }

  /// 从 Dio Response 创建
  factory StrResponse.fromDioResponse(Response response, {int callTime = 0}) {
    final data = response.data;
    final contentType = response.headers.value('content-type');
    String? body;
    if (data is String) {
      body = data;
    } else if (data is Uint8List) {
      // 解压拦截器（DecompressInterceptor）解压后 response.data 为 Uint8List
      // 需要正确解码为字符串，否则 Uint8List.toString() 会返回 "[60, 104, ...]"
      body = _decodeBody(data, contentType);
    } else if (data is List<int>) {
      body = _decodeBody(Uint8List.fromList(data), contentType);
    } else if (data != null) {
      body = data.toString();
    }
    return StrResponse(
      dioResponse: response,
      body: body,
      url: response.realUri.toString(),
      code: response.statusCode ?? 0,
      message: response.statusMessage ?? '',
      callTime: callTime,
    );
  }

  /// 从 Rust 同步 HTTP 的响应创建（单栈路径）
  ///
  /// 与 [StrResponse.fromDioResponse] 的差别：
  /// - Rust 侧**故意不解压**（番茄系书源要自己读 `Content-Encoding` 再套
  ///   GZIPInputStream），所以这里要显式走一遍解压
  /// - 解压与 charset 解码都复用 Dio 路径的同一份实现，避免两个栈行为分叉
  /// - `dioResponse` 为 null；需要 `redirects` / `realUri` 的调用方改用
  ///   [redirected] / [url]
  factory StrResponse.fromRust(
    SyncHttpResponse r, {
    int callTime = 0,
    String? url,
  }) {
    final contentType = r.headers['content-type'];
    final contentEncoding = r.headers['content-encoding'] ?? '';
    var bytes = r.bodyBytes;
    if (contentEncoding.isNotEmpty) {
      try {
        final decoded = DecompressInterceptor.decode(bytes, contentEncoding);
        if (decoded != null) bytes = decoded;
      } catch (_) {
        // 解压失败按原样解码，至少还能看到部分正文
      }
    }
    final resolved = (url != null && url.isNotEmpty)
        ? url
        : (r.finalUrl.isEmpty ? '' : r.finalUrl);
    return StrResponse(
      body: _decodeBody(bytes, contentType),
      url: resolved,
      code: r.code,
      message: '',
      callTime: callTime,
      rawHeaders: r.headers,
    );
  }

  /// 从 http.Response 创建
  factory StrResponse.fromHttpResponse(
    http.Response response, {
    int callTime = 0,
  }) {
    return StrResponse(
      httpResponse: response,
      body: response.body,
      url: response.request?.url.toString() ?? '',
      code: response.statusCode,
      message: response.reasonPhrase ?? '',
      callTime: callTime,
    );
  }

  /// 创建错误响应
  factory StrResponse.error({required String url, required String error}) {
    return StrResponse(
      body: '',
      errorBody: error,
      url: url,
      code: 0,
      message: error,
    );
  }

  /// 获取响应头
  Map<String, String> get headers {
    final raw = rawHeaders;
    if (raw != null && raw.isNotEmpty) return raw;
    if (dioResponse != null) {
      return dioResponse!.headers.map.map((k, v) => MapEntry(k, v.join(',')));
    } else if (httpResponse != null) {
      return httpResponse!.headers;
    }
    return {};
  }

  /// 是否成功（2xx）
  bool get isSuccessful => code >= 200 && code < 300;

  /// 获取内容类型
  String? get contentType => headers['content-type'];

  @override
  String toString() {
    return 'StrResponse{code: $code, url: $url}';
  }
}
