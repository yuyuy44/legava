/// HTTP 请求辅助类 - 对应原 Android 项目的 HttpHelper.kt
///
/// 基于 Dio 实现，提供完整的 HTTP 功能：
/// - 自动 Cookie 管理（dio_cookie_manager）
/// - SSL 配置（允许不安全连接）
/// - 请求拦截器（User-Agent、Keep-Alive等）
/// - 代理支持
/// - 超时控制
/// - Talker HTTP 日志拦截（彩色日志、自动记录）
library;

import 'dart:async';
import 'dart:convert'; // base64 编码
import 'dart:io'; // HttpClient

import 'package:dio/dio.dart';
import 'package:dio/io.dart'; // IOHttpClientAdapter
import 'package:socks5_proxy/socks_client.dart'; // SOCKS5 代理客户端

import '../../helpers/config/app_config.dart'; // AppConfig（读取是否信任任意证书）
import '../concurrent_rate_limiter.dart'; // ConcurrentRateLimiter
import 'cookie_jar_wrapper.dart'; // Cookie 管理封装
import 'decompress_interceptor.dart'; // HTTP 响应解压拦截器
import 'http_cookie_interceptor.dart';
import 'http_log_interceptor.dart'; // HTTP 日志拦截器
import 'str_response.dart';

/// HTTP 请求辅助类（单例）
class HttpHelper {
  static final HttpHelper _instance = HttpHelper._internal();
  factory HttpHelper() => _instance;
  HttpHelper._internal() {
    _initDio();
  }

  /// Dio 实例（默认，无代理）
  late Dio _dio;

  /// 漫画专用 Dio 实例（对应原项目 okHttpClientManga）
  /// 带进度监听和速率限制
  Dio? _dioManga;

  /// 漫画进度回调（对应原项目 ProgressResponseBody.LISTENER）
  /// key: url, value: 进度回调
  final Map<String, void Function(int received, int total)>
  _mangaProgressListeners = {};

  /// 漫画速率限制器（对应原项目 ReadManga.rateLimiter）
  ConcurrentRateLimiter? _mangaRateLimiter;

  /// 代理 Dio 实例缓存
  final Map<String, Dio> _proxyDioCache = {};

  /// Cookie Jar 包装器
  late CookieJarWrapper _cookieJar;

  /// 默认超时时间（毫秒）
  static const int defaultTimeout = 15000;

  /// 读取超时时间（毫秒）
  static const int readTimeout = 60000;

  /// 默认 User-Agent
  static const String defaultUserAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36';

  /// 当前生效的 User-Agent
  ///
  /// 对应原项目 `AppConfig.userAgent`：用户在设置里改过后所有请求都跟着变。
  /// AppConfig 未初始化时退回 [defaultUserAgent]。
  static String get currentUserAgent {
    try {
      return AppConfig.instance.userAgent;
    } catch (_) {
      return defaultUserAgent;
    }
  }

  /// HTTPS 证书校验回调
  ///
  /// 原实现在 4 处 HttpClient 上无条件写死 `=> true`，等同于全局关闭 TLS 校验，
  /// 任何书源/代理都可以被中间人替换内容，且用户无从关闭。
  /// 改为受 AppConfig.allowInsecureHttps 控制：默认开启以兼容自签名证书的书源，
  /// 用户可在「其他设置」中关闭以恢复严格校验。
  static bool _badCertificateCallback(
    X509Certificate cert,
    String host,
    int port,
  ) {
    return AppConfig.instance.allowInsecureHttps;
  }

  /// 初始化 Dio
  void _initDio() {
    // 创建 Cookie Jar 包装器
    _cookieJar = CookieJarWrapper();

    // 创建 Dio 实例
    _dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(milliseconds: defaultTimeout),
        sendTimeout: const Duration(milliseconds: defaultTimeout),
        receiveTimeout: const Duration(milliseconds: readTimeout),
        followRedirects: true,
        maxRedirects: 5,
        headers: {
          // User-Agent 不在此写死：由请求拦截器按 AppConfig.userAgent 补全，
          // 否则用户在设置里配置的 UA 永远被这里的默认值覆盖
          // （对应原项目 HttpHelper.kt:73-77 只是「缺失时」才添加）。
          'Keep-Alive': '300',
          'Connection': 'Keep-Alive',
          'Cache-Control': 'no-cache',
        },
      ),
    );

    // 域级 Cookie（NetworkUtils.getSubDomain，对齐原项目 CookieManager）
    // 使用自定义拦截器替代 dio_cookie_manager 的 CookieManager：
    // dio_cookie_manager 在 onResponse 中调用 cookieJar.saveFromResponse，
    // 当服务器返回无效的 Set-Cookie 日期（如 Expires=session）时，
    // cookie_jar 包抛出 HttpException，导致整个响应处理链中断。
    // 自定义拦截器使用 try-catch 包裹解析逻辑，对无效日期宽容处理。
    _dio.interceptors.add(createHttpCookieInterceptor());
    // HTTP 响应解压拦截器（对应原项目 DecompressInterceptor）
    _dio.interceptors.add(decompressInterceptor);
    // HTTP 日志拦截器（对应原项目 HttpLogInterceptor，受 recordHttpLog 控制）
    _dio.interceptors.add(const HttpLogInterceptor());

    // HTTP 日志：TalkerDioLogger 已移除。
    // 原因：Talker 的 useConsoleLogs=true 会导致 TalkerDioLogger 在每次 HTTP 请求时
    // 向控制台输出请求/响应摘要，换源等并行场景下（64并发）产生大量日志导致 IDE 严重卡顿。
    // 调试时的 HTTP 详情已由 Debug.log 系统在调试面板打开时输出，无需 TalkerDioLogger。

    // 添加请求拦截器
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          // 自动添加 User-Agent（对应原项目 HttpHelper.kt 行 73-77）
          // UA 头缺失时补 AppConfig.userAgent（用户可在设置里改）
          // 如果 UA 头值为字符串 "null"，移除该头
          if (!options.headers.containsKey('User-Agent')) {
            options.headers['User-Agent'] = currentUserAgent;
          } else if (options.headers['User-Agent'] == 'null') {
            options.headers.remove('User-Agent');
          }
          return handler.next(options);
        },
        onError: (error, handler) async {
          // 对齐原项目 retryOnConnectionFailure(true)
          // 在 SSL 握手失败（HandshakeException）或连接被拒绝时自动重试
          // Windows 上 SChannel SSL 实现与 Android BoringSSL 行为不同，
          // 某些服务器首次握手会被主动断开，重试可成功
          final isRetryableError =
              error.error is HandshakeException ||
              error.error is SocketException ||
              error.type == DioExceptionType.connectionError;

          final retryCount =
              (error.requestOptions.extra['retryCount'] as int?) ?? 0;

          if (isRetryableError && retryCount < 3) {
            error.requestOptions.extra['retryCount'] = retryCount + 1;
            // 短暂等待后重试
            await Future.delayed(
              Duration(milliseconds: 500 * (retryCount + 1)),
            );
            try {
              final response = await _dio.fetch(error.requestOptions);
              return handler.resolve(response);
            } catch (e) {
              return handler.next(
                DioException(
                  requestOptions: error.requestOptions,
                  error: e,
                  type: DioExceptionType.connectionError,
                ),
              );
            }
          }

          // HTTP 错误已由 Talker 日志拦截器记录（原项目无额外日志）
          return handler.next(error);
        },
      ),
    );

    // 配置 SSL
    // 对齐原项目 unsafeTrustManager，但改为读取用户配置：
    // 原先无条件信任所有证书，用户无法关闭。现在由 AppConfig.allowInsecureHttps
    // 控制，默认开启以兼容自签名证书的书源，可在「其他设置」中关闭。
    // 使用 createHttpClient（dio 5.x 推荐API）替代已废弃的 onHttpClientCreate
    (_dio.httpClientAdapter as IOHttpClientAdapter).createHttpClient = () {
      final client = HttpClient();
      client.badCertificateCallback = _badCertificateCallback;
      return client;
    };
  }

  /// 获取 Dio 实例
  Dio get dio => _dio;

  /// 获取漫画专用 Dio 实例（对应原项目 okHttpClientManga）
  ///
  /// 基于默认 Dio 创建，额外添加：
  /// 1. 速率限制拦截器（对应原项目 ReadManga.rateLimiter.withLimitBlocking）
  /// 2. 进度监听拦截器（对应原项目 ProgressResponseBody）
  ///
  /// 原项目 okHttpClientManga 在 interceptors 位置1依次插入：
  /// - ProgressResponseBody（进度监听，包装 Response.body）
  /// - rateLimiter.withLimitBlocking（速率限制，阻塞等待许可）
  Dio getMangaDio({ConcurrentRateLimiter? rateLimiter}) {
    if (_dioManga != null && _mangaRateLimiter == rateLimiter) {
      return _dioManga!;
    }

    // 保存速率限制器引用
    _mangaRateLimiter = rateLimiter;

    // 基于默认 Dio 创建漫画专用实例
    _dioManga = Dio(_dio.options);

    // 域级 Cookie（对齐原项目 CookieManager，使用自定义拦截器替代 dio_cookie_manager）
    _dioManga!.interceptors.add(createHttpCookieInterceptor());

    // 速率限制拦截器（对应原项目 ReadManga.rateLimiter.withLimitBlocking）
    // 原项目在 interceptors 位置1插入，在请求发出前阻塞等待速率许可
    if (rateLimiter != null) {
      _dioManga!.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) async {
            // 对齐原项目: rateLimiter.withLimitBlocking { chain.proceed(chain.request()) }
            // 阻塞等待速率限制许可，获得许可后才继续请求
            await rateLimiter.withLimit(() async {
              // 仅做限流等待，不修改请求
              return null;
            });
            return handler.next(options);
          },
        ),
      );
    }

    // 进度监听拦截器（对应原项目 ProgressResponseBody）
    // 原项目通过包装 Response.body 实现，Dio 通过 onReceiveProgress 回调实现
    // 这里在响应拦截器中通知完成状态，实际下载进度通过 Dio 的 onReceiveProgress 参数传递
    _dioManga!.interceptors.add(
      InterceptorsWrapper(
        onResponse: (response, handler) {
          final url = response.requestOptions.uri.toString();
          final listener = _mangaProgressListeners[url];
          if (listener != null) {
            final contentLength = response.headers.value('content-length');
            final total = contentLength != null
                ? int.tryParse(contentLength) ?? 0
                : 0;
            // 通知下载完成（对应原项目 ProgressResponseBody 读取完毕后的回调）
            listener(total, total);
          }
          return handler.next(response);
        },
      ),
    );

    // HTTP 响应解压拦截器
    _dioManga!.interceptors.add(decompressInterceptor);

    // TalkerDioLogger 已移除（原因见 _dio 初始化处注释）

    // 添加请求拦截器
    _dioManga!.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (!options.headers.containsKey('User-Agent')) {
            options.headers['User-Agent'] = currentUserAgent;
          }
          return handler.next(options);
        },
        onError: (error, handler) {
          // HTTP 错误已由 Talker 日志拦截器记录（原项目无额外日志）
          return handler.next(error);
        },
      ),
    );

    // 配置 SSL（同主 Dio，使用 createHttpClient 替代已废弃的 onHttpClientCreate）
    (_dioManga!.httpClientAdapter as IOHttpClientAdapter).createHttpClient =
        () {
          final client = HttpClient();
          client.badCertificateCallback = _badCertificateCallback;
          return client;
        };

    return _dioManga!;
  }

  /// 使用漫画专用 Dio 发送 GET 请求（带进度回调）
  ///
  /// 对应原项目使用 okHttpClientManga 发送请求的场景
  /// [onReceiveProgress] 下载进度回调，对应原项目 ProgressResponseBody.LISTENER
  Future<StrResponse> getManga(
    String url, {
    Map<String, String>? headers,
    Map<String, dynamic>? queryParameters,
    int? timeout,
    bool followRedirects = true,
    String? proxy,
    ConcurrentRateLimiter? rateLimiter,
    void Function(int received, int total)? onReceiveProgress,
  }) async {
    final stopwatch = Stopwatch()..start();
    try {
      // 注册进度监听（对应原项目 ProgressManager.LISTENER）
      if (onReceiveProgress != null) {
        registerMangaProgressListener(url, onReceiveProgress);
      }

      final dio = getMangaDio(rateLimiter: rateLimiter);

      final response = await dio.get(
        url,
        queryParameters: queryParameters,
        options: Options(
          headers: headers,
          followRedirects: followRedirects,
          receiveTimeout: timeout != null
              ? Duration(milliseconds: timeout)
              : null,
        ),
        onReceiveProgress: onReceiveProgress,
      );

      return StrResponse.fromDioResponse(
        response,
        callTime: stopwatch.elapsedMilliseconds,
      );
    } catch (e) {
      return _createErrorResponse(url, e.toString());
    } finally {
      // 清理进度监听
      if (onReceiveProgress != null) {
        removeMangaProgressListener(url);
      }
    }
  }

  /// 注册漫画下载进度监听（对应原项目 ProgressManager.LISTENER）
  void registerMangaProgressListener(
    String url,
    void Function(int received, int total) listener,
  ) {
    _mangaProgressListeners[url] = listener;
  }

  /// 移除漫画下载进度监听
  void removeMangaProgressListener(String url) {
    _mangaProgressListeners.remove(url);
  }

  /// 获取 Cookie Jar
  CookieJarWrapper get cookieJar => _cookieJar;

  /// 发送 GET 请求
  Future<StrResponse> get(
    String url, {
    Map<String, String>? headers,
    Map<String, dynamic>? queryParameters,
    int? timeout,
    int? callTimeout, // 对应原项目 OkHttp callTimeout（整个请求超时）
    bool followRedirects = true,
    String? proxy, // 代理地址
  }) async {
    final stopwatch = Stopwatch()..start();
    try {
      // 获取 Dio 实例（带代理或不带）
      final dio = proxy != null ? getProxyDio(proxy) : _dio;

      final ctt = _createCallTimeoutToken(callTimeout);

      try {
        final response = await dio.get(
          url,
          queryParameters: queryParameters,
          cancelToken: ctt?.token,
          options: Options(
            headers: headers,
            followRedirects: followRedirects,
            // 对齐原项目 OkHttp 行为：不根据 Content-Type 自动解析响应体
            // 使用 ResponseType.bytes 返回 Uint8List，由 StrResponse.fromDioResponse
            // 负责 UTF-8 解码（allowMalformed: true）
            // 注意：ResponseType.plain 会导致 dio 内部 utf8.decode（不带 allowMalformed）
            // 遇到非法 UTF-8 字节时抛出 DioException [unknown]: null
            responseType: ResponseType.bytes,
            receiveTimeout: timeout != null
                ? Duration(milliseconds: timeout)
                : null,
          ),
        );

        return StrResponse.fromDioResponse(
          response,
          callTime: stopwatch.elapsedMilliseconds,
        );
      } finally {
        ctt?.timer.cancel();
      }
    } catch (e) {
      // 对齐原项目 OkHttp：非 2xx 也照常把响应体交出去。
      //
      // OkHttpUtils.newCallResponse 重试后仍不成功时 `return response`，
      // 错误页（如 502 的 Cloudflare 页）会作为 body 传给规则解析。
      // 而 Dio 默认对非 2xx 抛 DioException，此前这里一律返回**空 body** 的
      // 错误响应，于是「只用 baseUrl、不看响应体」的源（如小宝库各分类，
      // 数据全编码在分类 URL 里）在目标站 5xx 时直接失败，
      // 而原项目仍能解析出条目。
      if (e is DioException && e.response != null) {
        return StrResponse.fromDioResponse(
          e.response!,
          callTime: stopwatch.elapsedMilliseconds,
        );
      }
      // 不输出完整堆栈到控制台，避免换源等并行场景下大量错误输出导致 IDE 卡顿
      // 错误信息已通过 _createErrorResponse 返回给调用方处理
      return _createErrorResponse(url, e.toString());
    }
  }

  /// 发送 HEAD 请求（只取响应头，不读取响应体）
  Future<StrResponse> head(
    String url, {
    Map<String, String>? headers,
    Map<String, dynamic>? queryParameters,
    int? timeout,
    int? callTimeout,
    bool followRedirects = true,
    String? proxy,
  }) async {
    final stopwatch = Stopwatch()..start();
    try {
      final dio = proxy != null ? getProxyDio(proxy) : _dio;
      final ctt = _createCallTimeoutToken(callTimeout);
      try {
        final response = await dio.head(
          url,
          queryParameters: queryParameters,
          cancelToken: ctt?.token,
          options: Options(
            headers: headers,
            followRedirects: followRedirects,
            receiveTimeout: timeout != null
                ? Duration(milliseconds: timeout)
                : null,
          ),
        );
        return StrResponse.fromDioResponse(
          response,
          callTime: stopwatch.elapsedMilliseconds,
        );
      } finally {
        ctt?.timer.cancel();
      }
    } catch (e) {
      if (e is DioException && e.response != null) {
        return StrResponse.fromDioResponse(
          e.response!,
          callTime: stopwatch.elapsedMilliseconds,
        );
      }
      return _createErrorResponse(url, e.toString());
    }
  }

  /// 发送 POST 请求
  ///
  /// **重定向**：`dart:io` 的 HttpClient 只对 GET/HEAD 自动跟随跳转，
  /// POST 收到 301/302/303 会原样返回（Dio 还会因 validateStatus 抛异常，
  /// 变成 code=0 的空响应）。上游 OkHttp 是跟随的：
  /// - 301/302/303 → 改成 GET 并丢弃 body（RFC 7231 / 浏览器行为）；
  /// - 307/308 → 保持方法与 body 重发。
  ///
  /// 例：`m.jpxs123.top` 的搜索接口 POST 后会 302 到结果页，
  /// 不跟随就只能拿到空 body（表现为「获取网页内容失败」）。
  Future<StrResponse> post(
    String url, {
    Map<String, String>? headers,
    dynamic data,
    Map<String, dynamic>? queryParameters,
    int? timeout,
    int? callTimeout, // 对应原项目 OkHttp callTimeout（整个请求超时）
    bool followRedirects = true,
    String? proxy, // 代理地址
  }) async {
    final stopwatch = Stopwatch()..start();
    try {
      // 获取 Dio 实例（带代理或不带）
      final dio = proxy != null ? getProxyDio(proxy) : _dio;

      final ctt = _createCallTimeoutToken(callTimeout);

      try {
        var currentUrl = url;
        var currentData = data;
        var currentMethod = 'POST';
        // 最多跟随 5 跳，避免重定向环
        for (var hop = 0; hop <= 5; hop++) {
          final response = await dio.request<dynamic>(
            currentUrl,
            data: currentData,
            // 跳转地址自带查询串，后续 hop 不再重复带原始参数
            queryParameters: hop == 0 ? queryParameters : null,
            cancelToken: ctt?.token,
            options: Options(
              method: currentMethod,
              headers: headers,
              followRedirects: false,
              // 3xx 交给下面手动处理，不要抛异常
              validateStatus: (status) => status != null && status < 400,
              // 对齐原项目 OkHttp 行为：不根据 Content-Type 自动解析响应体
              responseType: ResponseType.bytes,
              receiveTimeout: timeout != null
                  ? Duration(milliseconds: timeout)
                  : null,
            ),
          );

          final status = response.statusCode ?? 0;
          final location = _locationOf(response.headers.map);
          if (followRedirects && location != null && _isRedirectStatus(status)) {
            final nextUrl = _resolveLocation(currentUrl, location);
            if (status == 307 || status == 308) {
              // 保持方法与 body
              currentUrl = nextUrl;
            } else {
              // 301/302/303 → GET，丢弃 body
              currentMethod = 'GET';
              currentData = null;
              currentUrl = nextUrl;
            }
            continue;
          }

          return StrResponse.fromDioResponse(
            response,
            callTime: stopwatch.elapsedMilliseconds,
          );
        }
        return _createErrorResponse(url, '重定向次数过多');
      } finally {
        ctt?.timer.cancel();
      }
    } catch (e) {
      // 非 2xx 也把响应体交出去（与 get 保持一致）
      if (e is DioException && e.response != null) {
        return StrResponse.fromDioResponse(
          e.response!,
          callTime: stopwatch.elapsedMilliseconds,
        );
      }
      return _createErrorResponse(url, e.toString());
    }
  }

  /// 是否为可跟随的重定向状态码
  bool _isRedirectStatus(int status) =>
      status == 301 ||
      status == 302 ||
      status == 303 ||
      status == 307 ||
      status == 308;

  /// 取响应头里的 Location（大小写不敏感）
  String? _locationOf(Map<String, List<String>> headers) {
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == 'location') {
        final value = entry.value.isNotEmpty ? entry.value.first : '';
        if (value.trim().isNotEmpty) return value.trim();
      }
    }
    return null;
  }

  /// 把 Location 解析成绝对地址（支持相对路径）
  String _resolveLocation(String baseUrl, String location) {
    final uri = Uri.tryParse(location);
    if (uri != null && uri.hasScheme) return location;
    return Uri.parse(baseUrl).resolve(location).toString();
  }

  /// 发送 POST multipart/form-data 请求（文件上传）
  Future<StrResponse> postMultipart(
    String url, {
    Map<String, String>? headers,
    required FormData formData,
    int? timeout,
    int? callTimeout, // 对应原项目 OkHttp callTimeout（整个请求超时）
    bool followRedirects = true,
    String? proxy,
  }) async {
    final stopwatch = Stopwatch()..start();
    try {
      // 获取 Dio 实例（带代理或不带）
      final dio = proxy != null ? getProxyDio(proxy) : _dio;

      final ctt = _createCallTimeoutToken(callTimeout);

      try {
        final response = await dio.post(
          url,
          data: formData,
          cancelToken: ctt?.token,
          options: Options(
            headers: headers,
            followRedirects: followRedirects,
            receiveTimeout: timeout != null
                ? Duration(milliseconds: timeout)
                : null,
          ),
        );

        return StrResponse.fromDioResponse(
          response,
          callTime: stopwatch.elapsedMilliseconds,
        );
      } finally {
        ctt?.timer.cancel();
      }
    } catch (e) {
      return _createErrorResponse(url, e.toString());
    }
  }

  /// 发送 PUT 请求
  Future<StrResponse> put(
    String url, {
    Map<String, String>? headers,
    dynamic data,
    int? timeout,
    int? callTimeout, // 对应原项目 OkHttp callTimeout（整个请求超时）
  }) async {
    final stopwatch = Stopwatch()..start();
    try {
      final ctt = _createCallTimeoutToken(callTimeout);

      try {
        final response = await _dio.put(
          url,
          data: data,
          cancelToken: ctt?.token,
          options: Options(
            headers: headers,
            // 对齐原项目 OkHttp 行为：不根据 Content-Type 自动解析响应体
            responseType: ResponseType.bytes,
            receiveTimeout: timeout != null
                ? Duration(milliseconds: timeout)
                : null,
          ),
        );

        return StrResponse.fromDioResponse(
          response,
          callTime: stopwatch.elapsedMilliseconds,
        );
      } finally {
        ctt?.timer.cancel();
      }
    } catch (e) {
      return _createErrorResponse(url, e.toString());
    }
  }

  /// 发送 DELETE 请求
  Future<StrResponse> delete(
    String url, {
    Map<String, String>? headers,
    dynamic data,
    int? timeout,
    int? callTimeout, // 对应原项目 OkHttp callTimeout（整个请求超时）
  }) async {
    final stopwatch = Stopwatch()..start();
    try {
      final ctt = _createCallTimeoutToken(callTimeout);

      try {
        final response = await _dio.delete(
          url,
          data: data,
          cancelToken: ctt?.token,
          options: Options(
            headers: headers,
            // 对齐原项目 OkHttp 行为：不根据 Content-Type 自动解析响应体
            responseType: ResponseType.bytes,
            receiveTimeout: timeout != null
                ? Duration(milliseconds: timeout)
                : null,
          ),
        );

        return StrResponse.fromDioResponse(
          response,
          callTime: stopwatch.elapsedMilliseconds,
        );
      } finally {
        ctt?.timer.cancel();
      }
    } catch (e) {
      return _createErrorResponse(url, e.toString());
    }
  }

  /// 下载文件
  Future<String> download(
    String url,
    String savePath, {
    Map<String, String>? headers,
    Function(int received, int total)? onReceiveProgress,
  }) async {
    try {
      await _dio.download(
        url,
        savePath,
        options: Options(headers: headers),
        onReceiveProgress: onReceiveProgress,
      );
      return savePath;
    } catch (e) {
      throw Exception('Download failed: $e');
    }
  }

  /// 取消请求
  void cancelRequests({String? tag}) {
    // Dio 5.x 使用 CancelToken 类
    final cancelToken = CancelToken();
    cancelToken.cancel(tag ?? 'Cancelled by user');
  }

  /// 清除 Cookie
  void clearCookies() {
    unawaited(_cookieJar.clear());
  }

  /// 获取带代理的 Dio 实例（对应原项目 getProxyClient）
  ///
  /// 代理格式：
  /// - http://host:port - HTTP 代理
  /// - socks4://host:port - SOCKS4 代理
  /// - socks5://host:port - SOCKS5 代理
  /// - http://host:port@username@password - 带认证的代理
  Dio getProxyDio(String? proxy) {
    // 如果没有代理，返回默认 Dio
    if (proxy == null || proxy.isEmpty) {
      return _dio;
    }

    // 检查缓存
    if (_proxyDioCache.containsKey(proxy)) {
      return _proxyDioCache[proxy]!;
    }

    // 解析代理地址
    final proxyConfig = _parseProxyUrl(proxy);
    if (proxyConfig == null) {
      return _dio;
    }

    // 创建带代理的 Dio 实例
    final proxyDio = _createProxyDio(proxyConfig);

    // 缓存
    _proxyDioCache[proxy] = proxyDio;

    return proxyDio;
  }

  /// 解析代理 URL（对应原项目的 Regex 解析）
  ProxyConfig? _parseProxyUrl(String proxyUrl) {
    // 正则表达式: (http|socks4|socks5)://(.*):(\d{2,5})(@.*@.*)?
    final regex = RegExp(
      r'(http|socks4|socks5)://([^:]+):(\d{2,5})(?:@([^@]+)@([^@]+))?',
    );
    final match = regex.firstMatch(proxyUrl);

    if (match == null) {
      return null;
    }

    final type = match.group(1)!; // http, socks4, socks5
    final host = match.group(2)!;
    final port = int.tryParse(match.group(3)!);
    final username = match.group(4); // 可选
    final password = match.group(5); // 可选

    if (host.isEmpty || port == null) {
      return null;
    }

    return ProxyConfig(
      type: type == 'http' ? ProxyType.http : ProxyType.socks,
      host: host,
      port: port,
      username: username,
      password: password,
    );
  }

  /// 创建带代理的 Dio 实例
  Dio _createProxyDio(ProxyConfig config) {
    // 创建新的 Dio 实例，基于默认配置
    final proxyDio = Dio(_dio.options);

    // 域级 Cookie（对齐原项目 CookieManager，使用自定义拦截器替代 dio_cookie_manager）
    proxyDio.interceptors.add(createHttpCookieInterceptor());

    // TalkerDioLogger 已移除（原因见 _dio 初始化处注释）

    // 添加代理认证拦截器（如果需要）
    if (config.username != null && config.password != null) {
      proxyDio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            // 添加 Proxy-Authorization 头
            final credentials = base64Encode(
              utf8.encode('${config.username}:${config.password}'),
            );
            options.headers['Proxy-Authorization'] = 'Basic $credentials';
            return handler.next(options);
          },
        ),
      );
    }

    // 添加相同的请求拦截器
    proxyDio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (!options.headers.containsKey('User-Agent')) {
            options.headers['User-Agent'] = currentUserAgent;
          }
          return handler.next(options);
        },
      ),
    );

    // 配置代理
    if (config.type == ProxyType.http) {
      // HTTP 代理：使用 Dio 内置支持
      proxyDio.httpClientAdapter = IOHttpClientAdapter(
        createHttpClient: () {
          final client = HttpClient();
          client.findProxy = (uri) {
            return 'PROXY ${config.host}:${config.port}';
          };

          // SSL 配置
          client.badCertificateCallback = _badCertificateCallback;

          return client;
        },
      );
    } else {
      // SOCKS 代理：使用 socks5_proxy 包
      proxyDio.httpClientAdapter = IOHttpClientAdapter(
        createHttpClient: () {
          final client = HttpClient();

          // 配置 SOCKS 代理（支持认证）
          final settings = ProxySettings(
            InternetAddress(config.host),
            config.port,
            username: config.username, // 可选的用户名
            password: config.password, // 可选的密码
          );

          // 将 SOCKS 客户端分配给 HttpClient
          SocksTCPClient.assignToHttpClient(client, [settings]);

          // SSL 配置
          client.badCertificateCallback = _badCertificateCallback;

          return client;
        },
      );
    }

    return proxyDio;
  }

  /// 清除代理缓存
  void clearProxyCache() {
    for (final dio in _proxyDioCache.values) {
      dio.close();
    }
    _proxyDioCache.clear();
  }

  /// 关闭客户端
  void close() {
    _dio.close();
    _dioManga?.close();
    clearProxyCache();
  }

  /// 创建错误响应
  StrResponse _createErrorResponse(String url, String error) {
    return StrResponse.error(url: url, error: error);
  }

  /// 创建 callTimeout 的 CancelToken（对应原项目 OkHttp callTimeout）
  ///
  /// OkHttp 的 callTimeout 是整个请求的超时（包括连接、发送、接收）。
  /// Dio 没有直接对应的字段，使用 CancelToken + Timer 实现。
  /// 调用方需在请求结束后调用返回值的 timer.cancel() 以避免内存泄漏。
  _CallTimeoutToken? _createCallTimeoutToken(int? callTimeout) {
    if (callTimeout == null) return null;

    final cancelToken = CancelToken();
    final timer = Timer(Duration(milliseconds: callTimeout), () {
      if (!cancelToken.isCancelled) {
        cancelToken.cancel('callTimeout: ${callTimeout}ms');
      }
    });

    return _CallTimeoutToken(cancelToken, timer);
  }
}

/// 代理配置
class ProxyConfig {
  final ProxyType type;
  final String host;
  final int port;
  final String? username;
  final String? password;

  ProxyConfig({
    required this.type,
    required this.host,
    required this.port,
    this.username,
    this.password,
  });
}

/// 代理类型
enum ProxyType { http, socks }

/// callTimeout 辅助类，封装 CancelToken 和 Timer
///
/// 对应原项目 OkHttp 的 callTimeout（整个请求的超时，包括连接、发送、接收）。
/// Dio 没有直接对应的字段，使用 CancelToken + Timer 实现。
class _CallTimeoutToken {
  final CancelToken token;
  final Timer timer;

  _CallTimeoutToken(this.token, this.timer);
}
