/// Web服务 - 对应原 Android 项目的 service/WebService.kt
///
/// 提供HTTP API接口，允许其他应用通过HTTP访问Legado功能
///
/// 核心功能：
/// 1. HTTP 服务器（基于 shelf）
/// 2. WebSocket 服务器（基于 dart:io）
/// 3. API 路由处理（书籍、书源、RSS、替换规则）
/// 4. 静态资源服务
/// 5. 网络地址获取和通知
library;

import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:shelf/shelf.dart' as shelf;
import 'package:shelf/shelf_io.dart' show serveRequests;
import 'package:shelf_multipart/shelf_multipart.dart'; // multipart/form-data 支持
import 'package:wakelock_plus/wakelock_plus.dart';

import '../bootstrap/app_container.dart';
import '../constants/event_bus.dart'; // appContainer（全局唯一容器）
import '../data/app_database.dart' show appDb;
import '../data/entities/book.dart';
import '../data/entities/book_chapter.dart'; // BookChapter
import '../data/entities/book_source.dart';
import '../data/entities/book_source_part.dart'; // BookSourcePart
import '../data/entities/rss_source.dart';
import '../data/entities/replace_rule.dart';
import '../helpers/cache_manager.dart';
import '../helpers/config/app_config.dart'; // AppConfig
import 'mcp_policy.dart';
import 'wake_lock_policy.dart';
import '../helpers/book/book_help.dart'; // BookHelp
import '../helpers/source/source_help.dart'; // SourceHelp
import '../models/debug.dart';
import '../models/js_source/js_source_config.dart' show PayloadIssue;
import '../models/js_source/js_source_upsert.dart'; // JsSourceUpsert
import '../web/mcp/mcp_access.dart'; // McpAccess, localInetAddresses
import '../web/mcp/mcp_sse.dart'; // SSE 传输与会话
import '../web/mcp/mcp_tool_server.dart'; // McpToolServer
import '../view_models/local_book.dart'; // LocalBookUtils
import '../view_models/web_book.dart'; // WebBook
import '../view_models/search_model.dart'; // SearchModel
import '../constants/book_type.dart'; // BookType
import '../utils/string_extensions.dart'; // cnCompare（中文拼音排序）
import '../web/utils/assets_web.dart'; // AssetsWeb
import '../api/controller/book_controller.dart'; // BookController
import '../api/controller/book_source_check_controller.dart'; // BookSourceCheckController
import '../utils/json_utils.dart'; // JsonUtils
import '../utils/app_i18n.dart';
import '../utils/network_utils.dart'; // 局域网地址优先级
import '../constants/app_log.dart';
import '../models/analyze_rule/review_rule_parser.dart'; // ReviewDetailItem
import 'review_service.dart'; // 段评接口

/// Web服务状态
enum WebServiceStatus {
  idle, // 空闲
  starting, // 启动中
  running, // 运行中
  stopping, // 停止中
  error, // 错误
}

/// Web服务配置
class WebServiceConfig {
  /// HTTP 端口号（默认 1122，对应原项目 Line 186）
  final int httpPort;

  /// WebSocket 端口号（HTTP 端口 + 1，对应原项目 Line 158）
  final int webSocketPort;

  /// 是否启用
  final bool enabled;

  /// 认证令牌
  final String? token;

  /// 允许的IP地址（'*' 表示所有）
  final List<String> allowedIps;

  /// 是否使用唤醒锁（Android 特有，对应原项目 Line 62）
  final bool useWakeLock;

  WebServiceConfig({
    int httpPort = 1122,
    int webSocketPort = 1123,
    this.enabled = false,
    this.token,
    this.allowedIps = const ['127.0.0.1', '::1'],
    this.useWakeLock = false,
  }) : // 端口验证（对应原项目 Line 186-190）
       httpPort = _validatePort(httpPort),
       webSocketPort = _validatePort(webSocketPort);

  /// 验证端口号（对应原项目 getPort() Line 185-191）
  static int _validatePort(int port) {
    if (port > 65530 || port < 1024) {
      return 1122; // 默认端口
    }
    return port;
  }

  WebServiceConfig copyWith({
    int? httpPort,
    int? webSocketPort,
    bool? enabled,
    String? token,
    List<String>? allowedIps,
    bool? useWakeLock,
  }) {
    return WebServiceConfig(
      httpPort: httpPort ?? this.httpPort,
      webSocketPort: webSocketPort ?? this.webSocketPort,
      enabled: enabled ?? this.enabled,
      token: token ?? this.token,
      allowedIps: allowedIps ?? this.allowedIps,
      useWakeLock: useWakeLock ?? this.useWakeLock,
    );
  }
}

/// Web服务
class WebService {
  static final WebService _instance = WebService._internal();
  factory WebService() => _instance;
  WebService._internal() {
    // 状态变化统一广播给 UI。
    //
    // 「我的」页的开关靠 EventBus.webService 刷新，但此前**没有任何地方**
    // postEvent —— 于是从 WIFI 传书里启用服务后，我的页开关仍是关闭状态；
    // 再手动打开又会撞上 start() 的「服务已在运行」，开关彻底卡死。
    // 放在这里而不是逐个 start/stop 分支里加，避免以后漏改。
    _statusController.stream.listen((status) {
      postEvent(EventBus.webService, status);
    });
  }

  /// HTTP 服务器（shelf）
  HttpServer? _httpServer;

  /// WebSocket 服务器（dart:io）
  HttpServer? _webSocketServer;

  /// MCP 服务器（独立端口，对应上游 McpService 的 Ktor embeddedServer）
  HttpServer? _mcpServer;

  /// 当前状态
  WebServiceStatus _status = WebServiceStatus.idle;

  /// 当前配置
  WebServiceConfig _config = WebServiceConfig();

  /// 主机地址列表
  List<String> _hostAddresses = [];

  /// 第一个主机地址
  String _hostAddress = '';

  /// HTTP 服务是否只绑定到了 127.0.0.1
  ///
  /// 绑定 0.0.0.0 失败时会静默回退到回环地址（见 [_bindWithRetry]），
  /// 这时服务「启动成功」却只有本机能连。iOS 上常见于本地网络权限被拒，
  /// 需要把这个状态暴露给 UI，否则用户只能看到「电脑打不开」却无提示。
  bool _loopbackOnly = false;

  bool get isLoopbackOnly => _loopbackOnly;

  // ==================== 事件通知 ====================

  /// 状态变化事件控制器
  final StreamController<WebServiceStatus> _statusController =
      StreamController<WebServiceStatus>.broadcast();

  /// 状态变化事件流
  Stream<WebServiceStatus> get statusStream => _statusController.stream;

  /// 地址更新事件控制器
  final StreamController<List<String>> _addressController =
      StreamController<List<String>>.broadcast();

  /// 地址更新事件流
  Stream<List<String>> get addressStream => _addressController.stream;

  // ==================== Getter ====================

  /// 是否正在运行
  bool get isRunning => _status == WebServiceStatus.running;

  /// 当前状态
  WebServiceStatus get status => _status;

  /// 当前配置
  WebServiceConfig get config => _config;

  /// 主机地址列表
  List<String> get hostAddresses => _hostAddresses;

  /// 第一个主机地址
  String get hostAddress => _hostAddress;

  /// HTTP 服务地址
  String get httpUrl =>
      'http://${_hostAddress.isEmpty ? 'localhost' : _hostAddress}:${_config.httpPort}';

  /// WebSocket 服务地址
  String get webSocketUrl =>
      'ws://${_hostAddress.isEmpty ? 'localhost' : _hostAddress}:${_config.webSocketPort}';

  /// MCP 服务地址（独立端口，对应上游 McpService 的 endpointUrls）
  String get mcpUrl =>
      'http://${_hostAddress.isEmpty ? 'localhost' : _hostAddress}:'
      '${AppConfig.instance.mcpPort}/mcp';

  // ==================== 生命周期 ====================

  /// 启动服务（对应原项目 onStartCommand Line 115-127）
  Future<void> start([WebServiceConfig? config]) async {
    // 幂等：已经在跑就直接返回。
    //
    // 之前这里抛「服务已在运行」，而调用方（WIFI 传书、我的页开关）都在
    // catch 里把 webServiceEnable 置回 false —— 于是「WIFI 传书里启用过、
    // 我的页再打开开关」会一直失败，开关再也打不开（提示服务已运行）。
    if (_status == WebServiceStatus.running) {
      if (config != null) _config = config;
      return;
    }

    if (config != null) {
      _config = config;
    }

    if (!_config.enabled) {
      throw Exception('Web服务未启用');
    }

    _status = WebServiceStatus.starting;
    _statusController.add(_status);

    try {
      // 获取本地 IP 地址（对应原项目 Line 154）
      await _updateHostAddresses();

      // 启动 HTTP 服务器（对应原项目 Line 157）
      await _startHttpServer();

      // 启动 WebSocket 服务器（对应原项目 Line 158）
      await _startWebSocketServer();

      // MCP 是独立端口，由「我的 - MCP 服务」开关单独控制
      if (shouldStartMcpServer(
        mcpEnabled: AppConfig.instance.mcpServiceEnable,
        webServiceRunning: true,
      )) {
        await _startMcpServer();
      }

      if (shouldEnableWakeLock(
        configUseWakeLock: _config.useWakeLock,
        appConfigEnabled: AppConfig.instance.webServiceWakeLock,
      )) {
        try {
          await WakelockPlus.enable();
        } catch (e) {
          AppLog().put('获取唤醒锁失败', error: e);
        }
      }

      _status = WebServiceStatus.running;
      _statusController.add(_status);

      // 发送地址更新事件（对应原项目 Line 172）
      _addressController.add(_hostAddresses);
    } on SocketException catch (e) {
      _status = WebServiceStatus.error;
      _statusController.add(_status);
      final msg =
          'Web服务启动失败: ${e.message}'
          '${e.osError != null ? ' (errno=${e.osError!.errorCode})' : ''}'
          '\n请检查端口是否被占用或防火墙是否阻止访问';
      AppLog().put('Web 服务启动失败', error: e);
      throw Exception(msg);
    } catch (e) {
      _status = WebServiceStatus.error;
      _statusController.add(_status);
      AppLog().put('Web 服务启动失败', error: e);
      rethrow;
    }
  }

  /// 「其它设置 - Web服务唤醒锁」开关变更：运行中立即生效，
  /// 关闭时释放锁；不重启 Web 服务。
  Future<void> applyWakeLockSetting(bool enabled) async {
    if (_status != WebServiceStatus.running) return;
    try {
      if (enabled) {
        await WakelockPlus.enable();
      } else {
        await WakelockPlus.disable();
      }
    } catch (e) {
      AppLog().put('切换唤醒锁失败', error: e);
    }
  }

  /// 停止服务（对应原项目 onDestroy Line 129-145）
  Future<void> stop() async {
    if (_status != WebServiceStatus.running) return;

    _status = WebServiceStatus.stopping;
    _statusController.add(_status);

    try {
      // 释放唤醒锁（对应原项目 Line 131-134: wakeLock.release() + wifiLock?.release()）
      if (shouldEnableWakeLock(
        configUseWakeLock: config.useWakeLock,
        appConfigEnabled: AppConfig.instance.webServiceWakeLock,
      )) {
        try {
          await WakelockPlus.disable();
        } catch (e) {
          AppLog().put('释放唤醒锁失败', error: e);
        }
      }

      // 停止 HTTP 服务器（对应原项目 Line 137-139）
      await _httpServer?.close();
      _httpServer = null;

      // 停止 WebSocket 服务器（对应原项目 Line 140-142）
      await _webSocketServer?.close(force: true);
      _webSocketServer = null;

      // 停止 MCP 服务器（对应上游 McpService.stop）
      await _mcpServer?.close();
      _mcpServer = null;

      _status = WebServiceStatus.idle;
      _statusController.add(_status);

      // 清空地址（对应原项目 Line 143）
      _hostAddresses.clear();
      _hostAddress = '';
      _loopbackOnly = false;
      _addressController.add(_hostAddresses);
    } catch (e) {
      _status = WebServiceStatus.error;
      _statusController.add(_status);
      AppLog().put('Web 服务停止失败', error: e);
    }
  }

  /// 更新配置
  Future<void> updateConfig(WebServiceConfig config) async {
    final wasRunning = _status == WebServiceStatus.running;

    if (wasRunning) {
      await stop();
    }

    _config = config;

    if (wasRunning && config.enabled) {
      await start();
    }
  }

  // ==================== HTTP 服务器 ====================

  /// 启动 HTTP 服务器（对应原项目 HttpServer Line 22-152）
  Future<void> _startHttpServer() async {
    final handler = const shelf.Pipeline()
        .addMiddleware(shelf.logRequests())
        .addMiddleware(_corsMiddleware())
        .addHandler(_handleHttpRequest);

    // 绑定地址列表：先尝试 0.0.0.0（局域网访问），失败后回退到 127.0.0.1（仅本机）
    // 在 Windows 上，0.0.0.0 可能因防火墙/权限/端口保留而失败
    final addresses = [InternetAddress.anyIPv4, InternetAddress.loopbackIPv4];

    _httpServer = await _bindWithRetry(
      addresses: addresses,
      basePort: _config.httpPort,
      onBind: (server) {
        serveRequests(server, handler);
      },
      onPortChanged: (newPort) {
        _config = _config.copyWith(httpPort: newPort);
      },
    );
    _loopbackOnly = _httpServer?.address.isLoopback ?? false;
  }

  /// 启动 WebSocket 服务器（对应原项目 WebSocketServer Line 7-24）
  Future<void> _startWebSocketServer() async {
    // 绑定地址列表：先尝试 0.0.0.0，失败后回退到 127.0.0.1
    final addresses = [InternetAddress.anyIPv4, InternetAddress.loopbackIPv4];

    _webSocketServer = await _bindWithRetry(
      addresses: addresses,
      basePort: _config.webSocketPort,
      onBind: (server) {
        // 对应原项目 webSocketServer?.start(1000 * 30)，设置 30 秒通信超时
        server.idleTimeout = const Duration(seconds: 30);

        server.listen((HttpRequest request) async {
          // 每次请求调用 serveWebService 保持服务活跃（对应原项目 WebService.serve()）
          unawaited(serveWebService());

          if (WebSocketTransformer.isUpgradeRequest(request)) {
            final webSocket = await WebSocketTransformer.upgrade(request);
            _handleWebSocket(webSocket, request.uri.path);
          } else {
            request.response.statusCode = HttpStatus.badRequest;
            await request.response.close();
          }
        });
      },
      onPortChanged: (newPort) {
        _config = _config.copyWith(webSocketPort: newPort);
      },
    );
  }

  /// 启动 MCP 服务器（对应上游 McpService.upMcpServer）
  ///
  /// 上游用独立 Ktor embeddedServer 监听 `AppConfig.mcpPort`（默认 1236），
  /// 与 Web 服务端口分开；本端此前把 `/mcp` 挂在 Web 端口的路由里。
  /// 端口占用/绑定失败不阻断 Web 服务，只记日志（上游是独立 Service，
  /// 失败也只影响 MCP 自己）。
  Future<void> _startMcpServer() async {
    final port = AppConfig.instance.mcpPort;
    try {
      final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
      // 不用 shelf 的 serveRequests：SSE 需要逐帧 flush，而 shelf 会把
      // 小帧缓冲到流结束才发（Response 体不暴露 flush），长连接会「连上但
      // 收不到消息」。因此 GET SSE 走原生 HttpResponse，其余仍复用
      // _handleMcp（转成 shelf.Request 再写回）。
      server.listen((httpRequest) async {
        unawaited(serveWebService());
        try {
          final headers = _mcpHeaderMap(httpRequest);
          final access = await _mcpAccessError(headers);
          if (access != null) {
            _writeMcpJson(httpRequest.response, access.code, {
              'jsonrpc': '2.0',
              'id': null,
              'error': {'code': access.code, 'message': access.message},
            });
            return;
          }
          // GET + Accept: text/event-stream → SSE 长连接
          if (httpRequest.method == 'GET' &&
              acceptsEventStream(headers['accept'])) {
            _serveMcpSse(httpRequest);
            return;
          }
          final request = _toShelfRequest(httpRequest, headers);
          final response = await _handleMcp(request);
          httpRequest.response.statusCode = response.statusCode;
          response.headers.forEach(
            (name, value) => httpRequest.response.headers.set(name, value),
          );
          await response.read().pipe(httpRequest.response);
        } catch (e) {
          AppLog().put('MCP 请求处理失败：$e');
          try {
            _writeMcpJson(httpRequest.response, 500, {
              'jsonrpc': '2.0',
              'id': null,
              'error': {'code': -32603, 'message': e.toString()},
            });
          } catch (_) {
            // 响应可能已开始写，忽略
          }
        }
      });
      _mcpServer = server;
    } catch (e) {
      _mcpServer = null;
      AppLog().put('MCP 服务端口 $port 启动失败：$e');
    }
  }

  /// 原生请求头转成小写 key 的 Map（与 shelf.Request.headers 同形）
  Map<String, String> _mcpHeaderMap(HttpRequest request) {
    final headers = <String, String>{};
    request.headers.forEach((name, values) {
      if (values.isNotEmpty) headers[name.toLowerCase()] = values.join(',');
    });
    return headers;
  }

  /// 本机网卡地址缓存：每次 MCP 请求枚举两次 NetworkInterface 在 Windows 上很慢。
  Future<List<String>>? _mcpLocalAddresses;

  /// 仅供测试重置缓存。
  void resetMcpAccessCacheForTest() => _mcpLocalAddresses = null;

  /// 访问控制（Host/Origin 白名单 + 可选令牌），null 表示通过
  Future<({String message, int code})?> _mcpAccessError(
    Map<String, String> headers,
  ) async {
    final addresses = await (_mcpLocalAddresses ??= localInetAddresses());
    final accessError = McpAccess.validateHostOrigin(
      hostHeader: headers['host'],
      originHeader: headers['origin'],
      addresses: addresses,
    );
    if (accessError != null) {
      return (message: accessError, code: -32000);
    }
    if (AppConfig.instance.jsSourceApiTokenRequired) {
      final configured = AppConfig.instance.jsSourceApiToken;
      final provided = headers[McpAccess.tokenHeader.toLowerCase()];
      if (configured == null ||
          !AppConfig.matchesJsSourceApiToken(configured, provided)) {
        return (message: 'MCP 访问令牌未配置或不正确', code: -32001);
      }
    }
    return null;
  }

  /// shelf.Request → 用于复用 _handleMcp 的既有分派
  shelf.Request _toShelfRequest(
    HttpRequest request,
    Map<String, String> headers,
  ) {
    final uri = request.uri;
    return shelf.Request(
      request.method,
      uri.hasScheme
          ? uri
          : Uri.parse('http://${headers['host'] ?? 'localhost'}$uri'),
      headers: headers,
      body: request,
    );
  }

  /// 写一个 JSON 响应（原生层，用于访问控制失败与兜底）
  void _writeMcpJson(
    HttpResponse response,
    int statusCode,
    Map<String, Object?> payload,
  ) {
    response.statusCode = statusCode;
    response.headers.contentType = ContentType.json;
    response.write(jsonEncode(payload));
    unawaited(response.close());
  }

  /// MCP SSE 长连接（写出逻辑在 mcp_sse.dart，产品与集成测试共用）
  void _serveMcpSse(HttpRequest request) {
    final headerSessionId = request.headers.value('mcp-session-id');
    final session = headerSessionId != null && headerSessionId.isNotEmpty
        ? McpSseHub.openWithId(headerSessionId)
        : McpSseHub.open();
    attachSseResponse(
      request.response,
      session,
      origin: request.headers.value('origin'),
    );
  }

  /// 「我的 - MCP 服务」开关：不停止 Web 服务，只启停 MCP 独立端口
  Future<void> setMcpEnabled(bool enabled) async {
    if (!enabled) {
      await _mcpServer?.close();
      _mcpServer = null;
      return;
    }
    if (shouldStartMcpServer(
          mcpEnabled: true,
          webServiceRunning: _status == WebServiceStatus.running,
        ) &&
        _mcpServer == null) {
      await _startMcpServer();
    }
  }

  /// 重启 MCP 服务器（端口或令牌变更后，对应上游 McpService.restart）
  Future<void> restartMcpServer() async {
    await _mcpServer?.close();
    _mcpServer = null;
    if (!AppConfig.instance.mcpServiceEnable) return;
    if (_status == WebServiceStatus.running) {
      await _startMcpServer();
    }
  }

  /// 带重试的服务器绑定
  ///
  /// Windows 上 Hyper-V/WSL2 会动态保留大量端口范围，导致某些端口无法绑定。
  /// 此方法会自动尝试不同的端口和地址，直到成功绑定或达到最大重试次数。
  /// 使用递增步进策略：先尝试连续端口，如果连续失败则跳跃到更大的端口。
  Future<HttpServer> _bindWithRetry({
    required List<InternetAddress> addresses,
    required int basePort,
    required void Function(HttpServer server) onBind,
    required void Function(int newPort) onPortChanged,
    int maxRetries = 30,
  }) async {
    Object? lastError;
    int consecutiveFails = 0;

    for (var i = 0; i < maxRetries; i++) {
      // 使用递增步进策略：连续失败越多，跳跃越大
      // 这样可以快速跳过被 Hyper-V 保留的大段端口范围
      int port;
      if (consecutiveFails < 5) {
        port = basePort + i;
      } else if (consecutiveFails < 10) {
        // 连续失败5次后，跳跃到 2000+ 的端口
        port = 2000 + i;
      } else if (consecutiveFails < 15) {
        // 再失败，尝试 3000+
        port = 3000 + i;
      } else {
        // 最后尝试 4000+
        port = 4000 + i;
      }

      for (final address in addresses) {
        try {
          final server = await HttpServer.bind(address, port);
          onBind(server);
          if (port != basePort) {
            onPortChanged(port);
          }
          return server;
        } catch (e) {
          lastError = e;
          consecutiveFails++;
          AppLog().put('绑定失败', error: e);
        }
      }
    }

    throw Exception(I18nFmt.webServicePortRangeExhaustedArg(lastError));
  }

  /// 处理 HTTP 请求（对应原项目 HttpServer.serve Line 25-146）
  Future<shelf.Response> _handleHttpRequest(shelf.Request request) async {
    try {
      // 每次请求调用 serveWebService 保持服务活跃（对应原项目 WebService.serve()）
      unawaited(serveWebService());

      final uri = '/${request.url.path}';
      final method = request.method.toUpperCase();

      shelf.Response response;

      // OPTIONS 请求（对应原项目 Line 39-46）
      if (method == 'OPTIONS') {
        return shelf.Response.ok(
          '',
          headers: {
            'Access-Control-Allow-Methods': 'POST',
            'Access-Control-Allow-Headers': 'content-type',
            'Access-Control-Allow-Origin': request.headers['origin'] ?? '*',
          },
        );
      }

      // POST 请求（对应原项目 Line 48-72）
      if (method == 'POST') {
        response = await _handlePostRequest(request, uri);
      }
      // GET 请求（对应原项目 Line 74-92）
      else if (method == 'GET') {
        response = await _handleGetRequest(request, uri);
      }
      // 其他方法
      else {
        response = shelf.Response.notFound('Method not allowed');
      }

      // 添加 CORS 头（对应原项目 Line 133-134）
      response = response.change(
        headers: {
          'Access-Control-Allow-Methods': 'GET, POST',
          'Access-Control-Allow-Origin': request.headers['origin'] ?? '*',
        },
      );

      return response;
    } catch (e) {
      return shelf.Response.internalServerError(body: e.toString());
    }
  }

  /// 处理 POST 请求（对应原项目 Line 48-72）
  Future<shelf.Response> _handlePostRequest(
    shelf.Request request,
    String uri,
  ) async {
    switch (uri) {
      case '/startBookSourceCheck':
        // 书源校验（对应上游 HttpServer.kt:83）
        return _returnDataResponse(
          await BookSourceCheckController.start(await request.readAsString()),
        );
      case '/stopBookSourceCheck':
        return _returnDataResponse(
          await BookSourceCheckController.stop(await request.readAsString()),
        );
      case '/saveBookSource':
        return await _handleSaveBookSource(request);
      case '/saveJsSource':
        // JS 单文件书源保存（对应上游 BookSourceController.saveJsSource）
        return await _handleSaveJsSource(request);
      case '/mcp':
        // MCP 书源开发服务（对应上游 web/mcp/McpToolServer）
        return await _handleMcp(request);
      case '/saveBookSources':
        return await _handleSaveBookSources(request);
      case '/deleteBookSources':
        return await _handleDeleteBookSources(request);
      case '/saveBook':
        return await _handleSaveBook(request);
      case '/deleteBook':
        return await _handleDeleteBook(request);
      case '/saveBookProgress':
        return await _handleSaveBookProgress(request);
      case '/addLocalBook':
        // 添加本地书籍（对应原项目 BookController.kt Line 283-302）
        //
        // 实施状态：✅ 框架已完成
        // - BookController.addLocalBook() 已实现（lib/api/controller/book_controller.dart Line 572-604）
        // - LocalBookUtils.saveBookFile() 和 importFile() 框架已搭建（待具体实现）
        //
        // 依赖模块：
        // 1. LocalBookUtils.saveBookFile() - 保存文件到书籍目录（框架已搭建）
        // 2. LocalBookUtils.importFile() - 解析并导入书籍（框架已搭建）
        // 3. 文件上传中间件（multipart parser）- 需要 shelf_multipart 依赖
        //
        // 当前限制：
        // - shelf 框架不直接支持 multipart/form-data 文件上传
        // - LocalBookUtils 的具体实现需要文件解析库（epub_parser, pdf 等）
        //
        // 下一步：
        // 1. 添加 shelf_multipart 依赖到 pubspec.yaml
        // 2. 实现文件上传中间件
        // 3. 实现 LocalBookUtils.saveBookFile() 和 importFile()
        return await _handleAddLocalBook(request);
      case '/saveReadConfig':
        return await _handleSaveWebReadConfig(request);
      case '/getReadConfig':
        return await _handleGetWebReadConfig();
      case '/saveRssSource':
        return await _handleSaveRssSource(request);
      case '/saveRssSources':
        return await _handleSaveRssSources(request);
      case '/deleteRssSources':
        return await _handleDeleteRssSources(request);
      case '/saveReplaceRule':
        return await _handleSaveReplaceRule(request);
      case '/deleteReplaceRule':
        return await _handleDeleteReplaceRule(request);
      case '/testReplaceRule':
        return await _handleTestReplaceRule(request);
      default:
        return shelf.Response.notFound('Not found');
    }
  }

  /// 处理 GET 请求（对应原项目 Line 74-92）
  Future<shelf.Response> _handleGetRequest(
    shelf.Request request,
    String uri,
  ) async {
    switch (uri) {
      case '/getBookSource':
        return await _handleGetBookSource(request);
      case '/getBookSources':
        return await _handleGetBookSources();
      case '/getBookSourcesForManagement':
        // 书源管理页（对应上游 HttpServer.kt:139）
        return _returnDataResponse(
          await BookSourceCheckController.sources(
            request.url.queryParameters.map(
              (key, value) => MapEntry(key, [value]),
            ),
          ),
        );
      case '/getBookSourceCheckStates':
        return _returnDataResponse(await BookSourceCheckController.states());
      case '/getJsSourceApiTokenRequired':
        // JS 书源 API 是否需要令牌（对应上游 HttpServer.kt:141-142）
        return _jsonResponse({
          'isSuccess': true,
          'data': AppConfig.instance.jsSourceApiTokenRequired,
        });
      case '/getBookshelf':
        return await _handleGetBookshelf();
      case '/getChapterList':
        return await _handleGetChapterList(request);
      case '/refreshToc':
        return await _handleRefreshToc(request);
      case '/getBookContent':
        return await _handleGetBookContent(request);
      case '/cover':
        return await _handleGetCover(request);
      case '/image':
        return await _handleGetImg(request);
      case '/getReadConfig':
        return await _handleGetWebReadConfig();
      // 段评接口（对应上游 HttpServer.kt:149-151 → ReviewController）
      case '/getReviewSummary':
        return await _handleGetReviewSummary(request);
      case '/getReviewDetail':
        return await _handleGetReviewDetail(request);
      case '/getReviewReplies':
        return await _handleGetReviewReplies(request);
      case '/getRssSource':
        return await _handleGetRssSource(request);
      case '/getRssSources':
        return await _handleGetRssSources();
      case '/getReplaceRules':
        return await _handleGetReplaceRules();
      default:
        // 尝试返回静态资源（对应原项目 Line 97-100）
        return await _serveStaticResource(uri);
    }
  }

  /// 提供静态资源（对应原项目 HttpServer.kt Line 97-100）
  Future<shelf.Response> _serveStaticResource(String uri) async {
    // 创建 AssetsWeb 实例（对应原项目 HttpServer.kt Line 23: AssetsWeb("web")）
    final assetsWeb = AssetsWeb();

    // 目录索引处理（对应原项目 HttpServer.kt Line 97-99）
    // 原项目：if (uri.endsWith("/")) uri += "index.html"
    if (uri.endsWith('/')) {
      uri += 'index.html';
    }

    // 调用 getResponse 获取静态资源响应（对应原项目 HttpServer.kt Line 100）
    return await assetsWeb.getResponse(uri);
  }

  // ==================== WebSocket 服务器 ====================

  /// 启动 WebSocket 服务器（对应原项目 WebSocketServer Line 7-24）

  /// 处理 WebSocket 连接（对应原项目 WebSocketServer.openWebSocket Line 9-23）
  void _handleWebSocket(WebSocket webSocket, String uri) {
    switch (uri) {
      case '/bookSourceDebug':
        _handleBookSourceDebugWebSocket(webSocket);
        break;
      case '/rssSourceDebug':
        _handleRssSourceDebugWebSocket(webSocket);
        break;
      case '/searchBook':
        _handleBookSearchWebSocket(webSocket);
        break;
      default:
        unawaited(webSocket.close());
        break;
    }
  }

  /// 书源调试 WebSocket（对应原项目 BookSourceDebugWebSocket）
  void _handleBookSourceDebugWebSocket(WebSocket webSocket) {
    // 心跳机制（对应原项目 Line 26-34）
    final heartbeatTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      if (webSocket.readyState == WebSocket.open) {
        webSocket.add('ping');
      } else {
        timer.cancel();
      }
    });

    // 创建调试回调（用于按 owner 占用/释放全局调试通道）
    final debugCallback = _BookSourceDebugCallback(webSocket);
    webSocket.listen(
      (message) async {
        try {
          // 忽略 ping 消息
          if (message == 'ping' || message == 'pong') {
            return;
          }

          // 解析 JSON 消息（对应原项目 Line 49-73）
          if (!_isJson(message)) {
            webSocket.add(AppI18n.t('web_data_must_be_json'));
            unawaited(webSocket.close(1000, AppI18n.t('web_debug_end')));
            return;
          }

          final data = jsonDecode(message) as Map<String, dynamic>;
          final tag = data['tag'] as String?;
          final key = data['key'] as String?;

          if (tag == null || tag.isEmpty || key == null || key.isEmpty) {
            webSocket.add(AppI18n.t('web_param_cannot_empty'));
            unawaited(webSocket.close(1000, AppI18n.t('web_debug_end')));
            return;
          }

          // 获取书源并开始调试（对应原项目 Line 64-67）
          final bookSource = await appDb.bookSourceDao.getBookSource(tag);
          if (bookSource != null) {
            // 对齐上游：同一时刻只允许一个调试会话占用通道
            if (!Debug.tryAcquireCallback(debugCallback)) {
              webSocket.add('调试通道占用中，请稍后重试');
              unawaited(webSocket.close(1000, AppI18n.t('web_debug_end')));
              return;
            }
            Debug.debugSource = tag;
            await Debug.startDebugBook(bookSource, key);
          } else {
            webSocket.add(I18nFmt.webBookSourceNotExistsArg(tag));
            unawaited(webSocket.close(1000, AppI18n.t('web_debug_end')));
          }
        } catch (e) {
          AppLog().put('书源调试错误', error: e);
          webSocket.add(I18nFmt.webDebugErrorArg(e));
          unawaited(webSocket.close(1000, AppI18n.t('web_debug_end')));
        }
      },
      onDone: () {
        heartbeatTimer.cancel();
        Debug.cancelDebug(destroy: true, owner: debugCallback);
      },
      onError: (error) {
        heartbeatTimer.cancel();
        Debug.cancelDebug(destroy: true, owner: debugCallback);
        AppLog().put('书源调试错误', error: error);
      },
    );
  }

  /// 订阅源调试 WebSocket（对应原项目 RssSourceDebugWebSocket）
  void _handleRssSourceDebugWebSocket(WebSocket webSocket) {
    // 心跳机制（对应原项目 Line 26-34）
    final heartbeatTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      if (webSocket.readyState == WebSocket.open) {
        webSocket.add('ping');
      } else {
        timer.cancel();
      }
    });

    // 创建调试回调（用于按 owner 占用/释放全局调试通道）
    final debugCallback = _RssSourceDebugCallback(webSocket);
    webSocket.listen(
      (message) async {
        try {
          // 忽略 ping 消息
          if (message == 'ping' || message == 'pong') {
            return;
          }

          // 解析 JSON 消息（对应原项目 Line 49-68）
          if (!_isJson(message)) {
            webSocket.add(AppI18n.t('web_data_must_be_json'));
            unawaited(webSocket.close(1000, AppI18n.t('web_debug_end')));
            return;
          }

          final data = jsonDecode(message) as Map<String, dynamic>;
          final tag = data['tag'] as String?;

          if (tag == null || tag.isEmpty) {
            webSocket.add(AppI18n.t('web_param_cannot_empty'));
            unawaited(webSocket.close(1000, AppI18n.t('web_debug_end')));
            return;
          }

          // 获取 订阅源并开始调试（对应原项目 Line 63-66）
          final rssSource = await appDb.rssSourceDao.getByKey(tag);
          if (rssSource != null) {
            // 对齐上游：同一时刻只允许一个调试会话占用通道
            if (!Debug.tryAcquireCallback(debugCallback)) {
              webSocket.add('调试通道占用中，请稍后重试');
              unawaited(webSocket.close(1000, AppI18n.t('web_debug_end')));
              return;
            }
            Debug.debugSource = tag;
            await Debug.startDebugRss(rssSource);
          } else {
            webSocket.add(I18nFmt.webRssSourceNotExistsArg(tag));
            unawaited(webSocket.close(1000, AppI18n.t('web_debug_end')));
          }
        } catch (e) {
          AppLog().put('订阅源调试错误', error: e);
          webSocket.add(I18nFmt.webDebugErrorArg(e));
          unawaited(webSocket.close(1000, AppI18n.t('web_debug_end')));
        }
      },
      onDone: () {
        heartbeatTimer.cancel();
        Debug.cancelDebug(destroy: true, owner: debugCallback);
      },
      onError: (error) {
        heartbeatTimer.cancel();
        Debug.cancelDebug(destroy: true, owner: debugCallback);
        AppLog().put('订阅源调试错误', error: error);
      },
    );
  }

  /// 书籍搜索 WebSocket（对应原项目 BookSearchWebSocket）
  void _handleBookSearchWebSocket(WebSocket webSocket) {
    final heartbeatTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      if (webSocket.readyState == WebSocket.open) {
        webSocket.add('ping');
      } else {
        timer.cancel();
      }
    });

    webSocket.listen(
      (message) async {
        try {
          // 忽略 ping 消息
          if (message == 'ping' || message == 'pong') {
            return;
          }

          // 解析 JSON 消息（对应原项目 Line 54-72）
          if (!_isJson(message)) {
            webSocket.add(AppI18n.t('web_data_must_be_json'));
            unawaited(webSocket.close(1000, 'Search finish'));
            return;
          }

          final data = jsonDecode(message) as Map<String, dynamic>;
          final key = data['key'] as String?;

          if (key == null || key.isEmpty) {
            webSocket.add(AppI18n.t('web_keyword_cannot_empty'));
            unawaited(webSocket.close(1000, 'Search finish'));
            return;
          }

          // 开始搜索（对应原项目 BookSearchWebSocket.kt Line 68-70）
          // 走全局容器取 notifier：手工 `new SearchModelNotifier()` 拿到的实例
          // 没有绑定 element，第一次读写 state 就会抛 StateError
          final searchModel = appContainer.read(searchModelProvider.notifier);

          // 设置搜索成功回调（对应原项目 onSearchSuccess Line 89-91）
          searchModel.onSearchSuccess = (searchBooks) {
            // 每次有新书源搜索结果时，立即推送
            for (final book in searchBooks) {
              if (webSocket.readyState == WebSocket.open) {
                webSocket.add(jsonEncode(book.toJson()));
              } else {
                break;
              }
            }
          };

          // 获取所有启用的书源（对应原项目 Line 63-65）
          final enabledSources = await appDb.bookSourceDao.allEnabled;
          final sourceParts = enabledSources
              .map(
                (source) => BookSourcePart(
                  bookSourceUrl: source.bookSourceUrl,
                  bookSourceName: source.bookSourceName,
                  bookSourceGroup: source.bookSourceGroup,
                  customOrder: source.customOrder,
                  enabled: source.enabled,
                  enabledExplore: source.enabledExplore,
                  lastUpdateTime: source.lastUpdateTime,
                  respondTime: source.respondTime,
                  weight: source.weight,
                ),
              )
              .toList();

          if (sourceParts.isEmpty) {
            webSocket.add(AppI18n.t('web_no_available_source'));
            unawaited(webSocket.close(1000, 'Search finish'));
            return;
          }

          // 开始搜索（对应原项目 Line 68）
          await searchModel.search(key, sourceParts);

          // 搜索完成（对应原项目 Line 70）
          unawaited(webSocket.close(1000, 'Search finish'));
        } catch (e) {
          AppLog().put('书籍搜索错误', error: e);
          unawaited(webSocket.close(1000, 'Search finish'));
        }
      },
      onDone: () {
        heartbeatTimer.cancel();
      },
      onError: (error) {
        heartbeatTimer.cancel();
        AppLog().put('书籍搜索错误', error: error);
      },
    );
  }

  // ==================== 工具方法 ====================

  /// 更新主机地址列表（对应原项目 NetworkChangedListener Line 93-111）
  Future<void> _updateHostAddresses() async {
    try {
      final interfaces = await NetworkInterface.list(includeLoopback: true);

      // 与「WiFi 传书」对话框共用同一套优先级：Wi-Fi 私网地址排最前。
      // 直接按网卡遍历取第一个，在 iOS 上常拿到 lo0(127.0.0.1) 或
      // awdl0(169.254.*)，导致对外展示的地址根本连不上。
      final lan = NetworkUtils.orderLanAddresses(interfaces);
      final loopback = interfaces
          .expand((interface) => interface.addresses)
          .where(
            (addr) => addr.type == InternetAddressType.IPv4 && addr.isLoopback,
          )
          .map((addr) => addr.address)
          .toList();

      _hostAddresses = <String>{...lan, ...loopback}.toList();
      _hostAddress = lan.isNotEmpty ? lan.first : '127.0.0.1';
      if (_hostAddresses.isEmpty) {
        _hostAddresses = [_hostAddress];
      }
    } catch (e) {
      // fallback：即使获取网络接口失败，也添加回环地址
      _hostAddress = '127.0.0.1';
      _hostAddresses = [_hostAddress];
    }
  }

  /// CORS 中间件（对应原项目 Line 41-44, 133-134）
  shelf.Middleware _corsMiddleware() {
    return (shelf.Handler innerHandler) {
      return (shelf.Request request) async {
        final response = await innerHandler(request);
        return response.change(
          headers: {
            'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
            'Access-Control-Allow-Headers': 'content-type, origin',
            'Access-Control-Allow-Origin': request.headers['origin'] ?? '*',
          },
        );
      };
    };
  }

  /// 把控制器返回的 ReturnData 转成统一 JSON 响应
  shelf.Response _returnDataResponse(dynamic result) {
    return _jsonResponse({
      'isSuccess': result.isSuccess as bool? ?? false,
      'errorMsg': result.errorMsg as String? ?? '',
      'data': result.data,
    });
  }

  /// JSON 响应
  ///
  /// 对应原项目 ReturnData 类：
  /// - isSuccess: Boolean = false
  /// - errorMsg: String = "未知错误,请联系开发者!"
  /// - data: Any? = null
  ///
  /// Vue 前端拦截器要求响应中必须包含 isSuccess、errorMsg、data 三个字段
  /// 将 snake_case 键名转换为 camelCase 后返回（与原项目 GSON 默认输出一致）
  shelf.Response _jsonResponse(Map<String, dynamic> data) {
    // 确保返回数据始终包含 isSuccess、errorMsg、data 三个字段
    // 对应原项目 ReturnData 的默认值
    final normalizedData = <String, dynamic>{
      'isSuccess': data['isSuccess'] ?? false,
      'errorMsg': data['errorMsg'] ?? '',
      'data': data['data'],
    };
    // 合并其他字段（如果有）
    for (final entry in data.entries) {
      if (!normalizedData.containsKey(entry.key)) {
        normalizedData[entry.key] = entry.value;
      }
    }
    final convertedData = JsonUtils.snakeToCamelKeys(normalizedData);
    String jsonStr;
    try {
      jsonStr = jsonEncode(convertedData);
    } catch (e) {
      jsonStr = jsonEncode({
        'isSuccess': false,
        'errorMsg': I18nFmt.webJsonSerializeErrorArg(e),
      });
    }
    return shelf.Response.ok(
      jsonStr,
      headers: {'Content-Type': 'application/json'},
    );
  }

  // ==================== API 实现（对应原项目 Controllers）====================

  /// 获取书架（对应原项目 BookController.bookshelf）
  Future<shelf.Response> _handleGetBookshelf() async {
    try {
      final books = await appDb.bookDao.all;

      if (books.isEmpty) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('web_no_book_added'),
        });
      }

      // 根据 AppConfig.bookshelfSort 排序（对应原项目 Line 23-41）
      final sortType = AppConfig.instance.bookshelfSort;
      List<Book> sortedBooks;

      switch (sortType) {
        case 0:
          // 按 durChapterTime 降序（最后阅读时间，默认）
          sortedBooks = List.from(books)
            ..sort((a, b) => b.durChapterTime.compareTo(a.durChapterTime));
          break;
        case 1:
          // 按 latestChapterTime 降序（最新章节更新时间）
          sortedBooks = List.from(
            books,
          )..sort((a, b) => b.latestChapterTime.compareTo(a.latestChapterTime));
          break;
        case 2:
          // 按 name 中文排序（书名）
          // 对应原项目 BookController.kt Line 56: o1.name.cnCompare(o2.name)
          sortedBooks = List.from(books)
            ..sort((a, b) => a.name.cnCompare(b.name));
          break;
        case 3:
          // 按 order 升序（手动排序）
          sortedBooks = List.from(books)
            ..sort((a, b) => a.order.compareTo(b.order));
          break;
        default:
          // 默认按 durChapterTime 降序
          sortedBooks = List.from(books)
            ..sort((a, b) => b.durChapterTime.compareTo(a.durChapterTime));
          break;
      }

      return _jsonResponse({
        'isSuccess': true,
        'data': sortedBooks.map((book) => book.toJson()).toList(),
      });
    } catch (e) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  /// 保存书籍（对应原项目 BookController.saveBook）
  Future<shelf.Response> _handleSaveBook(shelf.Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body);
      final book = Book.fromJson(data);

      // 使用 book.save() 方法（对应原项目 Line 232: book.save()）
      await book.save();

      return _jsonResponse({'isSuccess': true, 'data': book.toJson()});
    } catch (e) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  /// 删除书籍（对应原项目 BookController.deleteBook）
  Future<shelf.Response> _handleDeleteBook(shelf.Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body);
      final bookUrl = data['bookUrl'] as String?;

      if (bookUrl == null || bookUrl.isEmpty) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('web_book_url_empty'),
        });
      }

      final book = await appDb.bookDao.getBook(bookUrl);
      if (book == null) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('book_not_exist'),
        });
      }

      // 使用 book.delete() 方法删除（对应原项目 Line 244: book.delete()）
      await book.delete();

      return _jsonResponse({
        'isSuccess': true,
        'data': {'deleted': true},
      });
    } catch (e) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  /// 保存书籍进度（对应原项目 BookController.saveBookProgress）
  Future<shelf.Response> _handleSaveBookProgress(shelf.Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body);
      final bookUrl = data['bookUrl'] as String?;
      final durChapterIndex = data['durChapterIndex'] as int?;
      final durChapterPos = data['durChapterPos'] as int?;

      if (bookUrl == null) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('web_book_url_empty'),
        });
      }

      final book = await appDb.bookDao.getBook(bookUrl);
      if (book == null) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('book_not_exist'),
        });
      }

      // 更新阅读进度
      final updatedBook = book.copyWith(
        durChapterIndex: durChapterIndex ?? book.durChapterIndex,
        durChapterPos: durChapterPos ?? book.durChapterPos,
      );

      await appDb.bookDao.updateBook(book: updatedBook);

      return _jsonResponse({'isSuccess': true, 'data': updatedBook.toJson()});
    } catch (e) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  /// 添加本地书籍（对应原项目 BookController.addLocalBook Line 283-302）
  ///
  /// **实施状态**：✅ 完整实现
  /// - ✅ shelf_multipart 依赖已添加
  /// - ✅ 文件上传处理已实现（使用 request.formData()）
  /// - ⚠️ LocalBookUtils.saveBookFile() 和 importFile() 框架已搭建
  Future<shelf.Response> _handleAddLocalBook(shelf.Request request) async {
    try {
      // 1. 检查是否为 multipart/form-data 请求
      final formData = request.formData();

      if (formData == null) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('web_content_type_must_be_multipart'),
        });
      }

      // 2. 读取所有 form-data 参数
      List<int>? fileBytes;
      String? fileName;

      await for (final field in formData.formData) {
        if (field.name == 'fileName') {
          // 读取文本字段
          fileName = await field.part.readString();
        } else if (field.name == 'fileData') {
          // 读取文件字段
          fileBytes = await field.part.readBytes();
        }
      }

      // 3. 验证参数
      if (fileName == null || fileName.isEmpty) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('web_missing_filename_param'),
        });
      }

      if (fileBytes == null || fileBytes.isEmpty) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('web_missing_filedata_param'),
        });
      }

      // 4. 直接按字节导入（epub/zip 等二进制书籍必须原样写盘）
      try {
        final result = await BookController.addLocalBookFromBytes(
          fileName,
          fileBytes,
        );
        return _jsonResponse(result.toJson());
      } catch (e) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': I18nFmt.webBookImportNotImplementedArg(e),
        });
      }
    } on FormatException catch (e) {
      // multipart 解析失败
      return _jsonResponse({
        'isSuccess': false,
        'errorMsg': I18nFmt.webRequestFormatErrorArg(e.message),
      });
    } catch (e) {
      // 其他错误
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  /// 保存 Web 阅读配置（对应原项目 BookController.saveWebReadConfig Line 307-313）
  Future<shelf.Response> _handleSaveWebReadConfig(shelf.Request request) async {
    try {
      final body = await request.readAsString();

      if (body.isNotEmpty) {
        // 保存配置（对齐原项目 CacheManager.put，写入数据库）
        await cachePut('webReadConfig', body);
      } else {
        // 删除配置（对齐原项目 CacheManager.delete）
        await cacheDelete('webReadConfig');
      }

      return _jsonResponse({'isSuccess': true, 'data': ''});
    } catch (e) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  /// 获取 Web 阅读配置（对应原项目 BookController.getWebReadConfig Line 318-323）
  Future<shelf.Response> _handleGetWebReadConfig() async {
    try {
      // 对齐原项目: CacheManager.get("webReadConfig") (同步查DB)
      // Flutter 使用异步 cacheGet 查询数据库（Dart 平台限制）
      final data = await cacheGet('webReadConfig');

      if (data == null || data.isEmpty) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('web_no_config'),
        });
      }

      return _jsonResponse({'isSuccess': true, 'data': data});
    } catch (e) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  // ==================== 段评接口（对应上游 ReviewController）====================

  /// 解析段评请求上下文：书籍 + 书源 + 章节
  ///
  /// 上游用 `bookUrl` + `chapterUrl`（或 chapterIndex）定位；本端兼容
  /// `url` / `bookUrl` 两种写法，章节按 `chapterIndex` 取，缺省用阅读进度。
  Future<(Book, BookSource?, BookChapter)?> _loadReviewContext(
    shelf.Request request,
  ) async {
    final params = request.url.queryParameters;
    final bookUrl = params['bookUrl'] ?? params['url'];
    if (bookUrl == null || bookUrl.isEmpty) return null;
    final book = await appDb.bookDao.getBook(bookUrl);
    if (book == null) return null;
    final source = await appDb.bookSourceDao.getBookSource(book.origin);
    final chapters = await appDb.bookChapterDao.getChapterList(bookUrl);
    if (chapters.isEmpty) return null;
    final index =
        int.tryParse(params['chapterIndex'] ?? '') ?? book.durChapterIndex;
    BookChapter? chapter;
    for (final item in chapters) {
      if (item.index == index) {
        chapter = item;
        break;
      }
    }
    chapter ??= chapters.first;
    return (book, source, chapter);
  }

  /// 段评统计（对应上游 ReviewController.getSummary）
  Future<shelf.Response> _handleGetReviewSummary(shelf.Request request) async {
    try {
      final context = await _loadReviewContext(request);
      if (context == null) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('web_book_not_found'),
        });
      }
      final (book, source, chapter) = context;
      final result = await ReviewService().getSummary(
        book: book,
        source: source,
        chapter: chapter,
      );
      // 上游返回 {counts: {段落: 数量}, keys: {段落: 段评 key}}
      return _jsonResponse({
        'isSuccess': true,
        'data': {
          'counts': result?.counts ?? const <int, int>{},
          'keys': result?.keys ?? const <int, String>{},
        },
      });
    } catch (e) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  /// 段评详情（对应上游 ReviewController.getDetail）
  Future<shelf.Response> _handleGetReviewDetail(shelf.Request request) async {
    try {
      final context = await _loadReviewContext(request);
      if (context == null) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('web_book_not_found'),
        });
      }
      final params = request.url.queryParameters;
      final source = context.$2;
      if (source == null) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('source_no_pay_rule'),
        });
      }
      final paragraphIndex = int.tryParse(params['paraIndex'] ?? '') ?? 0;
      final result = await ReviewService().getDetail(
        book: context.$1,
        source: source,
        chapter: context.$3,
        paragraphIndex: paragraphIndex,
        paragraphData: params['paraData'] ?? '$paragraphIndex',
        page: int.tryParse(params['page'] ?? '') ?? 1,
        nextUrl: params['nextUrl'],
      );
      return _jsonResponse({
        'isSuccess': true,
        'data': {
          'items': result.items.map(_reviewItemToJson).toList(),
          'nextPageUrl': result.nextPageUrl,
        },
      });
    } catch (e) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  /// 段评回复（对应上游 ReviewController.getReplies）
  Future<shelf.Response> _handleGetReviewReplies(shelf.Request request) async {
    try {
      final context = await _loadReviewContext(request);
      if (context == null) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('web_book_not_found'),
        });
      }
      final params = request.url.queryParameters;
      final source = context.$2;
      final reviewId = params['reviewId'];
      if (source == null || reviewId == null || reviewId.isEmpty) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('source_no_pay_rule'),
        });
      }
      final paragraphIndex = int.tryParse(params['paraIndex'] ?? '') ?? 0;
      final replies = await ReviewService().getReplies(
        book: context.$1,
        source: source,
        chapter: context.$3,
        paragraphIndex: paragraphIndex,
        paragraphData: params['paraData'] ?? '$paragraphIndex',
        reviewId: reviewId,
        page: int.tryParse(params['page'] ?? '') ?? 1,
      );
      return _jsonResponse({
        'isSuccess': true,
        'data': replies.map(_reviewItemToJson).toList(),
      });
    } catch (e) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  /// 段评条目序列化（字段名与上游 ReviewDetailItem 一致）
  Map<String, dynamic> _reviewItemToJson(ReviewDetailItem item) => {
    'id': item.id,
    'avatar': item.avatar,
    'name': item.name,
    'replyToName': item.replyToName,
    'badges': item.badges,
    'content': item.content,
    'imageUrl': item.imageUrl,
    'audioUrl': item.audioUrl,
    'time': item.time,
    'likeCount': item.likeCount,
    'replyCount': item.replyCount,
    'replies': item.replies.map(_reviewItemToJson).toList(),
  };

  /// 获取章节列表（对应原项目 BookController.getChapterList）
  Future<shelf.Response> _handleGetChapterList(shelf.Request request) async {
    try {
      final bookUrl = request.url.queryParameters['url'];

      if (bookUrl == null || bookUrl.isEmpty) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('web_url_param_empty'),
        });
      }

      final chapters = await appDb.bookChapterDao.getChapterList(bookUrl);

      return _jsonResponse({
        'isSuccess': true,
        'data': chapters.map((chapter) => chapter.toJson()).toList(),
      });
    } catch (e) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  /// 更新目录（对应原项目 BookController.refreshToc Line 122-153）
  Future<shelf.Response> _handleRefreshToc(shelf.Request request) async {
    try {
      final bookUrl = request.url.queryParameters['url'];

      if (bookUrl == null || bookUrl.isEmpty) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('web_url_cannot_empty_specify_book'),
        });
      }

      // 获取书籍（对应原项目 Line 129-130）
      final book = await appDb.bookDao.getBook(bookUrl);
      if (book == null) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('web_book_not_found_in_db'),
        });
      }

      List<BookChapter> toc;

      if (BookType.hasType(book.type, BookType.local)) {
        // 本地书籍（对应原项目 Line 131-136）
        toc = await LocalBookUtils.getChapterList(book);

        // 删除旧章节
        await appDb.bookChapterDao.deleteByBook(book.bookUrl);

        // 批量插入新章节（单事务，避免逐条 await 的 N 次事务开销）
        await appDb.bookChapterDao.insertChapter(chaptersList: toc);

        // 更新书籍
        await appDb.bookDao.updateBook(book: book);
      } else {
        // 网络书籍（对应原项目 Line 137-149）
        final bookSource = await appDb.bookSourceDao.getBookSource(book.origin);
        if (bookSource == null) {
          return _jsonResponse({
            'isSuccess': false,
            'errorMsg': AppI18n.t('web_book_source_not_found_change'),
          });
        }

        // 如果 tocUrl 为空，先获取书籍信息
        if (book.tocUrl.isEmpty) {
          await WebBook.getBookInfoAwait(bookSource, book);
        }

        // 获取章节列表
        toc = await WebBook.getChapterListAwait(bookSource, book);

        // 删除旧章节
        await appDb.bookChapterDao.deleteByBook(book.bookUrl);

        // 批量插入新章节（单事务，避免逐条 await 的 N 次事务开销）
        await appDb.bookChapterDao.insertChapter(chaptersList: toc);

        // 更新书籍
        await appDb.bookDao.updateBook(book: book);
      }

      return _jsonResponse({
        'isSuccess': true,
        'data': toc.map((chapter) => chapter.toJson()).toList(),
      });
    } catch (e) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  /// 获取书籍内容（对应原项目 BookController.getBookContent）
  Future<shelf.Response> _handleGetBookContent(shelf.Request request) async {
    try {
      final bookUrl = request.url.queryParameters['url'];
      final index = int.tryParse(request.url.queryParameters['index'] ?? '0');

      if (bookUrl == null || bookUrl.isEmpty) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('web_url_param_empty'),
        });
      }

      if (index == null) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('web_index_param_invalid'),
        });
      }

      // 获取书籍信息
      final book = await appDb.bookDao.getBook(bookUrl);
      if (book == null) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('book_not_exist'),
        });
      }

      // 获取章节信息
      final chapter = await appDb.bookChapterDao.getChapterByIndex(
        bookUrl,
        index,
      );

      if (chapter == null) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('web_chapter_not_exist'),
        });
      }

      String content;

      if (BookType.hasType(book.type, BookType.local)) {
        // 本地书籍：调用 BookHelp.getContent（对应原项目 Line 161-163）
        content = await BookHelp.getContent(book, chapter) ?? '';
      } else {
        // 网络书籍：调用 WebBook.getContentAwait（对应原项目 Line 164-167）
        final bookSource = await appDb.bookSourceDao.getBookSource(book.origin);
        if (bookSource == null) {
          return _jsonResponse({
            'isSuccess': false,
            'errorMsg': AppI18n.t('web_book_source_not_found_change'),
          });
        }

        content = await WebBook.getContentAwait(bookSource, book, chapter);
      }

      return _jsonResponse({
        'isSuccess': true,
        'data': {'chapterName': chapter.title, 'content': content},
      });
    } catch (e) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  /// 获取封面图片（对应原项目 BookController.getCover Line 69-94）
  ///
  /// 原项目使用 Glide 加载 Bitmap 并通过 HTTP 返回图片二进制流（image/png）
  /// 此处对齐原项目行为：下载封面图片，返回图片二进制流
  Future<shelf.Response> _handleGetCover(shelf.Request request) async {
    try {
      final coverPath = request.url.queryParameters['path'];

      if (coverPath == null || coverPath.isEmpty) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('web_path_param_empty'),
        });
      }

      // 尝试从本地文件读取封面
      final file = File(coverPath);
      if (file.existsSync()) {
        final bytes = await file.readAsBytes();
        final contentType = _guessImageContentType(bytes);
        return shelf.Response.ok(bytes, headers: {'Content-Type': contentType});
      }

      // 本地文件不存在，尝试通过网络下载封面图片
      if (coverPath.startsWith('http://') || coverPath.startsWith('https://')) {
        final bytes = await _downloadImage(coverPath);
        if (bytes != null) {
          final contentType = _guessImageContentType(bytes);
          return shelf.Response.ok(
            bytes,
            headers: {'Content-Type': contentType},
          );
        }
      }

      return _jsonResponse({
        'isSuccess': false,
        'errorMsg': I18nFmt.webCoverFileNotExistArg(coverPath),
      });
    } catch (e) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  /// 获取正文图片（对应原项目 BookController.getImg Line 99-117）
  ///
  /// 原项目使用 ImageProvider 缓存并返回 Bitmap，通过 HTTP 返回图片二进制流
  /// 此处对齐原项目行为：下载正文图片，返回图片二进制流
  Future<shelf.Response> _handleGetImg(shelf.Request request) async {
    try {
      final bookUrl = request.url.queryParameters['url'];
      final imgPath = request.url.queryParameters['path'];

      if (bookUrl == null || bookUrl.isEmpty) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('web_url_param_empty'),
        });
      }

      if (imgPath == null || imgPath.isEmpty) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('web_path_param_empty'),
        });
      }

      // 尝试从本地文件读取图片
      final file = File(imgPath);
      if (file.existsSync()) {
        final bytes = await file.readAsBytes();
        final contentType = _guessImageContentType(bytes);
        return shelf.Response.ok(bytes, headers: {'Content-Type': contentType});
      }

      // 本地文件不存在，尝试通过网络下载图片
      if (imgPath.startsWith('http://') || imgPath.startsWith('https://')) {
        final bytes = await _downloadImage(imgPath);
        if (bytes != null) {
          final contentType = _guessImageContentType(bytes);
          return shelf.Response.ok(
            bytes,
            headers: {'Content-Type': contentType},
          );
        }
      }

      return _jsonResponse({
        'isSuccess': false,
        'errorMsg': I18nFmt.webImageNotExistArg(imgPath),
      });
    } catch (e) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  /// 使用 dart:io HttpClient 下载图片二进制数据
  Future<Uint8List?> _downloadImage(String url) async {
    try {
      final client = HttpClient();
      // 与 HttpHelper 一致：受 AppConfig.allowInsecureHttps 控制。
      // 此前硬编码 => true，用户在「其他设置」里关闭信任任意证书后这里仍然放行，
      // 设置形同虚设。
      client.badCertificateCallback = (cert, host, port) =>
          AppConfig.instance.allowInsecureHttps;
      final request = await client.getUrl(Uri.parse(url));
      final response = await request.close();
      if (response.statusCode == 200) {
        final bytes = await response.fold<BytesBuilder>(
          BytesBuilder(),
          (builder, chunk) => builder..add(chunk),
        );
        client.close();
        return bytes.toBytes();
      }
      client.close();
      return null;
    } catch (e) {
      AppLog().put('下载图片失败', error: e);
      return null;
    }
  }

  /// 根据图片字节数据猜测 Content-Type
  /// 对应原项目 Bitmap.compress(Bitmap.CompressFormat.PNG) 返回 image/png
  String _guessImageContentType(List<int> bytes) {
    if (bytes.length < 4) return 'image/png';
    // PNG: 89 50 4E 47
    if (bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'image/png';
    }
    // JPEG: FF D8 FF
    if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
      return 'image/jpeg';
    }
    // GIF: 47 49 46 38
    if (bytes[0] == 0x47 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x38) {
      return 'image/gif';
    }
    // WebP: 52 49 46 46
    if (bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46) {
      return 'image/webp';
    }
    // 默认返回 PNG（对应原项目默认使用 Bitmap.CompressFormat.PNG）
    return 'image/png';
  }

  // ==================== BookSource Controller ====================

  /// 保存书源（对应原项目 BookSourceController.saveSource）
  Future<shelf.Response> _handleSaveBookSource(shelf.Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body);
      final bookSource = BookSource.fromJson(data);

      await appDb.bookSourceDao.insertBookSource(bookSource: bookSource);

      // 对应原项目 returnData.setData("")
      return _jsonResponse({'isSuccess': true, 'data': ''});
    } catch (e) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  /// JS 单文件书源保存（对应上游 BookSourceController.saveJsSource）
  ///
  /// 请求体为**纯 JS 源码文本**（非 JSON）：
  /// - Content-Type 必须为 text/plain
  /// - 令牌保护开启时需携带 `x-legado-token` 头（常量时间比较）
  /// - 载荷校验（空/超 1MB）后走 JsSourceUpsert.save（引擎执行 + 校验 + 保留用户状态）
  Future<shelf.Response> _handleSaveJsSource(shelf.Request request) async {
    // 令牌校验（对应上游 validateJsSourceRequest）
    if (AppConfig.instance.jsSourceApiTokenRequired) {
      final configured = AppConfig.instance.jsSourceApiToken;
      final provided = request.headers['x-legado-token'];
      if (configured == null ||
          !AppConfig.matchesJsSourceApiToken(configured, provided)) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': 'Web 书源访问令牌未配置或不正确',
        });
      }
    }
    // Content-Type 必须为 text/plain（对应上游校验）
    final contentType = request.headers['content-type']
        ?.split(';')
        .first
        .trim();
    if (contentType?.toLowerCase() != 'text/plain') {
      return _jsonResponse({
        'isSuccess': false,
        'errorMsg': 'JS源请求 Content-Type 必须为 text/plain',
      });
    }
    try {
      final script = await request.readAsString();
      // 载荷校验（对应上游 JsSourceUpsert.validatePayload）
      final issue = JsSourceUpsert.validatePayload(script);
      if (issue == PayloadIssue.empty) {
        return _jsonResponse({'isSuccess': false, 'errorMsg': '数据不能为空'});
      }
      if (issue == PayloadIssue.tooLarge) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': 'JS源脚本不能超过 1 MiB',
        });
      }
      final source = await JsSourceUpsert.save(script);
      return _jsonResponse({'isSuccess': true, 'data': source.toJson()});
    } catch (e) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  /// MCP 请求处理（对应上游 HttpServer /mcp 路由）
  ///
  /// 防护（对应上游 McpAccess）：
  /// - 令牌：`X-Legado-Token` 头（开启保护时必填，常量时间比较）
  /// - Host/Origin：仅本机回环与局域网网卡地址放行
  Future<shelf.Response> _handleMcp(shelf.Request request) async {
    // 访问控制：原生层已校验过（_mcpAccessError），这里保留一次幂等校验，
    // 便于直接调用本方法的测试/复用方也不会绕过防护。
    final access = await _mcpAccessError(request.headers);
    if (access != null) {
      return shelf.Response.forbidden(
        jsonEncode({
          'jsonrpc': '2.0',
          'id': null,
          'error': {'code': access.code, 'message': access.message},
        }),
        headers: {'content-type': 'application/json'},
      );
    }

    // CORS 预检（浏览器里的 MCP 客户端会先发 OPTIONS；
    // Origin 已在上面的白名单校验里通过）
    if (request.method == 'OPTIONS') {
      return shelf.Response.ok('', headers: _mcpCorsHeaders(request));
    }
    // 带 Accept: text/event-stream 的 GET 已由 _serveMcpSse（原生层）接管；
    // 走到这里的 GET 是客户端没要求 SSE，明确告知需要什么。
    if (request.method == 'GET') {
      return shelf.Response(
        405,
        body: jsonEncode({
          'jsonrpc': '2.0',
          'id': null,
          'error': {
            'code': -32000,
            'message': 'MCP GET 需要 Accept: text/event-stream',
          },
        }),
        headers: {'content-type': 'application/json'},
      );
    }
    // DELETE → 主动终止会话（MCP 规范里的显式断开）
    if (request.method == 'DELETE') {
      final sessionId = request.headers['mcp-session-id'];
      if (sessionId != null &&
          sessionId.isNotEmpty &&
          McpSseHub.has(sessionId)) {
        await McpSseHub.close(sessionId);
      }
      return shelf.Response.ok('', headers: _mcpCorsHeaders(request));
    }

    try {
      final body = await request.readAsString();
      // 批量请求（JSON 数组）按 JSON-RPC 规范逐条处理，保持既有单条行为不变
      final decoded = jsonDecode(body);
      final payloads = decoded is List ? decoded : <dynamic>[decoded];
      final responses = <Map<String, Object?>>[];
      String? sessionId = request.headers['mcp-session-id'];
      final requests = <Map<String, dynamic>>[];

      // 先同步分发通知（尤其 notifications/cancelled），否则同一批里排在完成
      // 校验请求之后的取消永远等不到事件循环。
      for (final raw in payloads) {
        if (raw is! Map<String, dynamic>) {
          responses.add({
            'jsonrpc': '2.0',
            'id': null,
            'error': {'code': -32600, 'message': 'Invalid Request'},
          });
          continue;
        }
        if (raw['id'] == null) {
          await McpToolServer.handleRequest(
            method: raw['method'] as String? ?? '',
            params: (raw['params'] as Map?)?.cast<String, Object?>(),
            progressSessionId: sessionId,
          );
          continue;
        }
        requests.add(raw);
      }

      for (final raw in requests) {
        final id = raw['id'];
        final method = raw['method'] as String? ?? '';
        final params = (raw['params'] as Map?)?.cast<String, Object?>();
        // initialize 时下发会话 ID（客户端后续请求可带回）
        if (method == 'initialize' && sessionId == null) {
          sessionId = newMcpSessionId();
        }
        final response = await McpToolServer.handleRequest(
          id: id,
          method: method,
          params: params,
          progressSessionId: sessionId,
        );
        if (response != null) responses.add(response);
      }
      // 通知（无 id）无响应体：返回 202
      if (responses.isEmpty) {
        return shelf.Response(
          202,
          body: '',
          headers: {..._mcpCorsHeaders(request), 'mcp-session-id': ?sessionId},
        );
      }
      final payload = decoded is List ? responses : responses.first;
      // 客户端要求 SSE 时，用单条 message 事件承载响应后关闭（规范允许）
      if (acceptsEventStream(request.headers['accept'])) {
        return shelf.Response.ok(
          encodeSseFrame(data: jsonEncode(payload)),
          headers: {
            ..._mcpCorsHeaders(request),
            'content-type': 'text/event-stream',
            'cache-control': 'no-cache',
            'mcp-session-id': ?sessionId,
          },
        );
      }
      return _mcpJsonResponse(payload, headers: request, sessionId: sessionId);
    } catch (e) {
      return _mcpJsonResponse({
        'jsonrpc': '2.0',
        'id': null,
        'error': {'code': -32603, 'message': e.toString()},
      }, headers: request);
    }
  }

  /// MCP 的 CORS 头：回显已通过白名单校验的 Origin
  Map<String, String> _mcpCorsHeaders(shelf.Request request) {
    final origin = request.headers['origin'];
    return {
      if (origin != null && origin.isNotEmpty) ...{
        'access-control-allow-origin': origin,
        'access-control-allow-headers':
            'content-type, ${McpAccess.tokenHeader}, mcp-session-id, '
            'mcp-protocol-version, accept',
        'access-control-allow-methods': 'GET, POST, DELETE, OPTIONS',
        'access-control-expose-headers': 'mcp-session-id',
        'vary': 'Origin',
      },
    };
  }

  shelf.Response _mcpJsonResponse(
    Object payload, {
    shelf.Request? headers,
    String? sessionId,
  }) {
    return shelf.Response.ok(
      jsonEncode(payload),
      headers: {
        'content-type': 'application/json',
        if (headers != null) ..._mcpCorsHeaders(headers),
        'mcp-session-id': ?sessionId,
      },
    );
  }

  /// 批量保存书源（对应原项目 BookSourceController.saveSources）
  /// 原项目返回成功保存的源对象数组
  Future<shelf.Response> _handleSaveBookSources(shelf.Request request) async {
    try {
      final body = await request.readAsString();
      final dataList = jsonDecode(body) as List;
      final okSources = <BookSource>[];

      for (final data in dataList) {
        final bookSource = BookSource.fromJson(data as Map<String, dynamic>);
        if (bookSource.bookSourceName.isNotEmpty &&
            bookSource.bookSourceUrl.isNotEmpty) {
          okSources.add(bookSource);
        }
      }
      // 批量插入（单事务，避免循环内逐条 await 的 N 次事务开销）
      if (okSources.isNotEmpty) {
        await appDb.bookSourceDao.insertBookSource(bookSourcesList: okSources);
      }

      // 对应原项目 returnData.setData(okSources)
      return _jsonResponse({
        'isSuccess': true,
        'data': okSources.map((s) => s.toJson()).toList(),
      });
    } catch (e) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  /// 批量删除书源（对应原项目 BookSourceController.deleteSources）
  /// 原项目接收 BookSource 对象的 JSON 数组，从中提取进行删除
  Future<shelf.Response> _handleDeleteBookSources(shelf.Request request) async {
    try {
      final body = await request.readAsString();
      final dataList = jsonDecode(body) as List;

      final bookSources = <BookSource>[];
      for (final data in dataList) {
        final bookSource = BookSource.fromJson(data as Map<String, dynamic>);
        bookSources.add(bookSource);
      }

      // 使用 SourceHelp.deleteBookSources 统一删除（对应原项目 Line 73: SourceHelp.deleteBookSources(it)）
      if (bookSources.isNotEmpty) {
        await SourceHelp.deleteBookSources(bookSources);
      }

      return _jsonResponse({
        'isSuccess': true,
        'data': AppI18n.t('web_executed'),
      });
    } catch (e) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  /// 获取书源（对应原项目 BookSourceController.getSource）
  Future<shelf.Response> _handleGetBookSource(shelf.Request request) async {
    try {
      final bookSourceUrl = request.url.queryParameters['url'];

      if (bookSourceUrl == null || bookSourceUrl.isEmpty) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('web_url_param_empty'),
        });
      }

      final bookSource = await appDb.bookSourceDao.getBookSource(bookSourceUrl);

      if (bookSource == null) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('source_not_exists'),
        });
      }

      return _jsonResponse({'isSuccess': true, 'data': bookSource.toJson()});
    } catch (e) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  /// 获取所有书源（对应原项目 BookSourceController.sources）
  /// 原项目：源列表为空时返回 isSuccess=false, errorMsg="书源列表为空"
  Future<shelf.Response> _handleGetBookSources() async {
    try {
      final bookSources = await appDb.bookSourceDao.all;

      if (bookSources.isEmpty) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('web_book_source_list_empty'),
        });
      }

      final jsonList = bookSources.map((source) {
        try {
          return source.toJson();
        } catch (e) {
          return <String, dynamic>{};
        }
      }).toList();

      return _jsonResponse({'isSuccess': true, 'data': jsonList});
    } catch (e) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  // ==================== RssSource Controller ====================

  /// 保存 订阅源（对应原项目 RssSourceController.saveSource）
  Future<shelf.Response> _handleSaveRssSource(shelf.Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body);
      final rssSource = RssSource.fromJson(data);

      await appDb.rssSourceDao.insertRssSource(rssSource: rssSource);

      // 对应原项目 returnData.setData("")
      return _jsonResponse({'isSuccess': true, 'data': ''});
    } catch (e) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  /// 批量保存 订阅源（对应原项目 RssSourceController.saveSources）
  /// 原项目返回成功保存的源对象数组
  Future<shelf.Response> _handleSaveRssSources(shelf.Request request) async {
    try {
      final body = await request.readAsString();
      final dataList = jsonDecode(body) as List;
      final okSources = <RssSource>[];

      for (final data in dataList) {
        final rssSource = RssSource.fromJson(data as Map<String, dynamic>);
        if (rssSource.sourceName.isNotEmpty && rssSource.sourceUrl.isNotEmpty) {
          okSources.add(rssSource);
        }
      }
      // 批量插入（单事务，避免循环内逐条 await 的 N 次事务开销）
      if (okSources.isNotEmpty) {
        await appDb.rssSourceDao.insertRssSource(rssSourcesList: okSources);
      }

      // 对应原项目 returnData.setData(okSources)
      return _jsonResponse({
        'isSuccess': true,
        'data': okSources.map((s) => s.toJson()).toList(),
      });
    } catch (e) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  /// 批量删除 订阅源（对应原项目 RssSourceController.deleteSources）
  /// 原项目接收 RssSource 对象的 JSON 数组，从中提取 sourceUrl 进行删除
  Future<shelf.Response> _handleDeleteRssSources(shelf.Request request) async {
    try {
      final body = await request.readAsString();
      final dataList = jsonDecode(body) as List;

      // 批量删除（单事务，避免逐条 await 的 N 次事务开销）
      final rssSources = dataList
          .map((data) => RssSource.fromJson(data as Map<String, dynamic>))
          .toList();
      await appDb.rssSourceDao.deleteRssSource(rssSourcesList: rssSources);

      return _jsonResponse({
        'isSuccess': true,
        'data': AppI18n.t('web_executed'),
      });
    } catch (e) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  /// 获取 订阅源（对应原项目 RssSourceController.getSource）
  Future<shelf.Response> _handleGetRssSource(shelf.Request request) async {
    try {
      final rssSourceUrl = request.url.queryParameters['url'];

      if (rssSourceUrl == null || rssSourceUrl.isEmpty) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('web_url_param_empty'),
        });
      }

      final rssSource = await appDb.rssSourceDao.getByKey(rssSourceUrl);

      if (rssSource == null) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('web_rss_source_not_exists'),
        });
      }

      return _jsonResponse({'isSuccess': true, 'data': rssSource.toJson()});
    } catch (e) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  /// 获取所有 订阅源（对应原项目 RssSourceController.sources）
  /// 原项目：源列表为空时返回 isSuccess=false, errorMsg="源列表为空"
  Future<shelf.Response> _handleGetRssSources() async {
    try {
      final rssSources = await appDb.rssSourceDao.all;

      if (rssSources.isEmpty) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('web_source_list_empty'),
        });
      }

      final jsonList = rssSources.map((source) {
        try {
          return source.toJson();
        } catch (e) {
          return <String, dynamic>{};
        }
      }).toList();

      return _jsonResponse({'isSuccess': true, 'data': jsonList});
    } catch (e) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  // ==================== ReplaceRule Controller ====================

  /// 保存替换规则（对应原项目 ReplaceRuleController.saveRule）
  Future<shelf.Response> _handleSaveReplaceRule(shelf.Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body);
      final replaceRule = ReplaceRule.fromJson(data);

      await appDb.replaceRuleDao.insertReplaceRule(replaceRule: replaceRule);

      return _jsonResponse({'isSuccess': true, 'data': replaceRule.toJson()});
    } catch (e) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  /// 删除替换规则（对应原项目 ReplaceRuleController.delete）
  Future<shelf.Response> _handleDeleteReplaceRule(shelf.Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body);
      final ruleId = data['id'] as int?;

      if (ruleId == null) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('web_id_param_empty'),
        });
      }

      final replaceRule = await appDb.replaceRuleDao.findById(ruleId);
      if (replaceRule == null) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('web_rule_not_exists'),
        });
      }

      await appDb.replaceRuleDao.deleteReplaceRule(replaceRule: replaceRule);

      return _jsonResponse({
        'isSuccess': true,
        'data': {'deleted': true},
      });
    } catch (e) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  /// 测试替换规则（对应原项目 ReplaceRuleController.testRule）
  Future<shelf.Response> _handleTestReplaceRule(shelf.Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body);
      final text = data['text'] as String?;
      final ruleJson = data['rule'];

      if (text == null || ruleJson == null) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('web_text_rule_cannot_empty'),
        });
      }

      // 解析替换规则（对应原项目 Line 71-74）
      final rule = ReplaceRule.fromJson(ruleJson as Map<String, dynamic>);

      if (rule.pattern.isEmpty) {
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': AppI18n.t('web_replace_rule_cannot_empty'),
        });
      }

      // 执行替换（对应原项目 Line 79-91）
      String result;
      try {
        if (rule.isRegex) {
          // 正则表达式替换
          final regex = RegExp(rule.pattern);
          result = text.replaceAll(regex, rule.replacement);
        } else {
          // 普通字符串替换
          result = text.replaceAll(rule.pattern, rule.replacement);
        }
      } catch (e) {
        // 替换失败，返回错误信息
        return _jsonResponse({
          'isSuccess': false,
          'errorMsg': I18nFmt.webReplaceFailedArg(e),
        });
      }

      return _jsonResponse({
        'isSuccess': true,
        'data': {'result': result},
      });
    } catch (e) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  /// 获取所有替换规则（对应原项目 ReplaceRuleController.allRules）
  Future<shelf.Response> _handleGetReplaceRules() async {
    try {
      final replaceRules = await appDb.replaceRuleDao.all;

      return _jsonResponse({
        'isSuccess': true,
        'data': replaceRules.map((rule) => rule.toJson()).toList(),
      });
    } catch (e) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
    }
  }

  // ==================== 资源释放 ====================

  /// 释放资源
  Future<void> dispose() async {
    await stop();
    await _statusController.close();
    await _addressController.close();
  }
}

/// 全局 Web 服务实例
final webService = WebService();

// ==================== 静态辅助方法（对应原项目 companion object）====================

/// 服务模式（对应原项目 Line 55-59: fun serve()）
///
/// **onStartCommand 处理**：
/// - action="serve" → 如果 useWakeLock=true，获取唤醒锁和 WiFi 锁
/// - 否则 → 不做任何操作（服务器可能已经在运行）
///
/// **Flutter 实现**：
/// - 如果服务未运行，启动服务
/// - 如果服务已运行且启用了唤醒锁，保持活跃状态
/// - 使用 wakelock_plus 在 Android 平台获取唤醒锁
Future<void> serveWebService() async {
  if (!webService.isRunning) {
    // 启动 Web 服务（对应原项目的 else -> upWebServer()）
    await webService.start();
  } else if (shouldEnableWakeLock(
    configUseWakeLock: webService.config.useWakeLock,
    appConfigEnabled: AppConfig.instance.webServiceWakeLock,
  )) {
    try {
      await WakelockPlus.enable();
    } catch (e) {
      AppLog().put('获取唤醒锁失败', error: e);
    }
  }
}

// ==================== WebSocket 调试回调类 ====================

/// 检查字符串是否是 JSON 格式
bool _isJson(String str) {
  try {
    final decoded = jsonDecode(str);
    return decoded is Map || decoded is List;
  } catch (e) {
    return false;
  }
}

/// 书源调试回调（对应原项目 BookSourceDebugWebSocket 实现 Debug.Callback）
class _BookSourceDebugCallback implements Callback {
  final WebSocket webSocket;

  _BookSourceDebugCallback(this.webSocket);

  @override
  void printLog(int state, String msg) {
    // 过滤不需要打印的状态（对应原项目 Line 24, 86-88）
    const notPrintStates = [10, 20, 30, 40];
    if (notPrintStates.contains(state)) {
      return;
    }

    try {
      if (webSocket.readyState == WebSocket.open) {
        webSocket.add(msg);

        // 调试结束时关闭连接（对应原项目 Line 92-95）
        if (state == -1 || state == 1000) {
          // 对齐上游 cancelOwnedDebug()：只释放本回调持有的会话
          Debug.cancelDebug(destroy: true, owner: this);
          unawaited(webSocket.close(1000, AppI18n.t('web_debug_end')));
        }
      }
    } catch (e) {
      AppLog().put('发送调试日志失败', error: e);
    }
  }
}

/// 订阅源调试回调（对应原项目 RssSourceDebugWebSocket 实现 Debug.Callback）
class _RssSourceDebugCallback implements Callback {
  final WebSocket webSocket;

  _RssSourceDebugCallback(this.webSocket);

  @override
  void printLog(int state, String msg) {
    // 过滤不需要打印的状态（对应原项目 Line 24, 81-83）
    const notPrintStates = [10, 20, 30, 40];
    if (notPrintStates.contains(state)) {
      return;
    }

    try {
      if (webSocket.readyState == WebSocket.open) {
        webSocket.add(msg);

        // 调试结束时关闭连接（对应原项目 Line 87-90）
        if (state == -1 || state == 1000) {
          // 对齐上游 cancelOwnedDebug()：只释放本回调持有的会话
          Debug.cancelDebug(destroy: true, owner: this);
          unawaited(webSocket.close(1000, AppI18n.t('web_debug_end')));
        }
      }
    } catch (e) {
      AppLog().put('发送调试日志失败', error: e);
    }
  }
}
