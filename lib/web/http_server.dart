/// HTTP 服务器 - 对应原项目 app/web/HttpServer.kt
///
/// 提供 HTTP API 接口，处理 GET/POST/OPTIONS 请求
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io' as io; // 使用别名避免与 HttpServer 类名冲突
import 'package:shelf/shelf.dart' as shelf;
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_multipart/shelf_multipart.dart'; // multipart/form-data 支持

import '../api/controller/book_controller.dart'; // BookController
import '../api/controller/book_source_controller.dart'; // BookSourceController
import '../api/controller/rss_source_controller.dart'; // RssSourceController
import '../api/controller/replace_rule_controller.dart'; // ReplaceRuleController
import 'utils/assets_web.dart'; // AssetsWeb

/// HTTP 服务器类（对应原项目 HttpServer）
class HttpServer {
  final int port;
  bool _isRunning = false;
  io.HttpServer? _server; // shelf_io.serve 返回的服务器引用

  /// AssetsWeb 实例（对应原项目 AssetsWeb）
  final AssetsWeb _assetsWeb = AssetsWeb();

  HttpServer(this.port);

  /// 启动 HTTP 服务器
  Future<void> start() async {
    if (_isRunning) return;

    final handler = const shelf.Pipeline()
        .addMiddleware(shelf.logRequests())
        .addMiddleware(_corsMiddleware())
        .addHandler(_handleRequest);

    _server = await shelf_io.serve(
      handler,
      io.InternetAddress.anyIPv4,
      port,
      shared: true,
    );

    _isRunning = true;

    // ignore: avoid_print
    print('HTTP 服务器启动: port=$port');
  }

  /// 停止 HTTP 服务器
  Future<void> stop() async {
    if (!_isRunning) return;

    // 关闭服务器（对应原项目 Line 148-150）
    await _server?.close(force: true);
    _server = null;
    _isRunning = false;

    // ignore: avoid_print
    print('HTTP 服务器已停止');
  }

  /// 是否正在运行
  bool get isRunning => _isRunning;

  /// 处理 HTTP 请求（对应原项目 serve 方法 Line 25-146）
  Future<shelf.Response> _handleRequest(shelf.Request request) async {
    final uri = request.url.path;
    final method = request.method;

    final startAt = DateTime.now().millisecondsSinceEpoch;
    // ignore: avoid_print
    print('$method - $uri - ${request.url.query} - Start($startAt)');

    try {
      shelf.Response response;

      if (method == 'OPTIONS') {
        // CORS 预检请求（对应原项目 Line 39-45）
        response = shelf.Response.ok(
          '',
          headers: {
            'Access-Control-Allow-Methods': 'POST',
            'Access-Control-Allow-Headers': 'content-type',
            'Access-Control-Allow-Origin': request.headers['origin'] ?? '*',
          },
        );
      } else if (method == 'POST') {
        // POST 请求（对应原项目 Line 48-71）
        response = await _handlePostRequest(request, uri);
      } else if (method == 'GET') {
        // GET 请求（对应原项目 Line 74-91）
        response = await _handleGetRequest(request, uri);
      } else {
        response = shelf.Response.notFound('Method not allowed');
      }

      // ignore: avoid_print
      print('$method - $uri - ${request.url.query} - End($startAt)');
      return response;
    } catch (e) {
      // ignore: avoid_print
      print('$method - $uri - ${request.url.query} - Error End($startAt)\n$e');
      return shelf.Response.internalServerError(body: e.toString());
    }
  }

  /// 处理 POST 请求
  Future<shelf.Response> _handlePostRequest(
    shelf.Request request,
    String uri,
  ) async {
    final body = await request.readAsString();

    switch (uri) {
      case '/saveBookSource':
        // 保存单个书源（对应原项目 Line 49-52）
        final result = await BookSourceController.saveSource(body);
        return _jsonResponse(result.toJson());
      case '/saveBookSources':
        // 保存多个书源（对应原项目 Line 53-56）
        final result = await BookSourceController.saveSources(body);
        return _jsonResponse(result.toJson());
      case '/deleteBookSources':
        // 删除书源（对应原项目 Line 57-60）
        final result = await BookSourceController.deleteSources(body);
        return _jsonResponse(result.toJson());
      case '/saveBook':
        // 保存书籍（对应原项目 Line 61-64）
        final result = await BookController.saveBook(body);
        return _jsonResponse(result.toJson());
      case '/deleteBook':
        // 删除书籍（对应原项目 Line 65-68）
        final result = await BookController.deleteBook(body);
        return _jsonResponse(result.toJson());
      case '/saveBookProgress':
        // 保存阅读进度（对应原项目 Line 69-72）
        final result = await BookController.saveBookProgress(body);
        return _jsonResponse(result.toJson());
      case '/addLocalBook':
        // 添加本地书籍（对应原项目 Line 73-76）
        // 使用 shelf_multipart 解析 multipart/form-data
        try {
          // 检查是否为 multipart 请求
          final formData = request.formData();

          if (formData == null) {
            return _jsonResponse({
              'isSuccess': false,
              'errorMsg': 'Content-Type 必须为 multipart/form-data',
            });
          }

          // 读取所有 form-data 参数
          List<int>? fileBytes;
          String? fileName;
          final parameters = <String, List<String>>{};
          final files = <String, String>{};

          await for (final field in formData.formData) {
            if (field.name == 'fileName') {
              // 读取文本字段
              fileName = await field.part.readString();
              parameters['fileName'] = [fileName];
            } else if (field.name == 'fileData') {
              // 读取文件字段
              fileBytes = await field.part.readBytes();

              // 保存为临时文件
              if (fileName != null) {
                final tempDir = await io.Directory.systemTemp.createTemp(
                  'legado_upload_',
                );
                final tempFile = io.File('${tempDir.path}/$fileName');
                await tempFile.writeAsBytes(fileBytes);
                files['fileData'] = tempFile.path;
              }
            }
          }

          // 调用 BookController.addLocalBook
          final result = await BookController.addLocalBook(parameters, files);
          return _jsonResponse(result.toJson());
        } on FormatException catch (e) {
          // multipart 解析失败
          return _jsonResponse({
            'isSuccess': false,
            'errorMsg': '请求格式错误：${e.message}',
          });
        } catch (e) {
          return _jsonResponse({'isSuccess': false, 'errorMsg': '文件上传失败: $e'});
        }
      case '/saveReadConfig':
        // 保存阅读配置（对应原项目 Line 77-80）
        final result = BookController.saveWebReadConfig(body);
        return _jsonResponse(result.toJson());
      case '/saveRssSource':
        // 保存单个RSS源（对应原项目 Line 81-84）
        final result = await RssSourceController.saveSource(body);
        return _jsonResponse(result.toJson());
      case '/saveRssSources':
        // 保存多个RSS源（对应原项目 Line 85-88）
        final result = await RssSourceController.saveSources(body);
        return _jsonResponse(result.toJson());
      case '/deleteRssSources':
        // 删除RSS源（对应原项目 Line 89-92）
        final result = await RssSourceController.deleteSources(body);
        return _jsonResponse(result.toJson());
      case '/saveReplaceRule':
        // 保存替换规则（对应原项目 Line 93-96）
        final result = await ReplaceRuleController.saveRule(body);
        return _jsonResponse(result.toJson());
      case '/deleteReplaceRule':
        // 删除替换规则（对应原项目 Line 97-100）
        final result = await ReplaceRuleController.delete(body);
        return _jsonResponse(result.toJson());
      case '/testReplaceRule':
        // 测试替换规则（对应原项目 Line 101-104）
        final result = await ReplaceRuleController.testRule(body);
        return _jsonResponse(result.toJson());
      default:
        return shelf.Response.notFound('Not found');
    }
  }

  /// 处理 GET 请求
  Future<shelf.Response> _handleGetRequest(
    shelf.Request request,
    String uri,
  ) async {
    final params = request.url.queryParameters;
    // 转换为 Map<String, List<String>> 格式（对应原项目 parameters）
    final parameters = params.map((key, value) => MapEntry(key, [value]));

    switch (uri) {
      case '/getBookSource':
        // 获取单个书源（对应原项目 Line 75-78）
        final result = await BookSourceController.getSource(parameters);
        return _jsonResponse(result.toJson());
      case '/getBookSources':
        // 获取所有书源（对应原项目 Line 79-82）
        final result = await BookSourceController.sources;
        return _jsonResponse(result.toJson());
      case '/getBookshelf':
        // 获取书架（对应原项目 Line 83-86）
        final result = await BookController.bookshelf;
        return _jsonResponse(result.toJson());
      case '/getChapterList':
        // 获取章节列表（对应原项目 Line 87-90）
        final result = await BookController.getChapterList(parameters);
        return _jsonResponse(result.toJson());
      case '/refreshToc':
        // 刷新目录（对应原项目 Line 91-94）
        final result = await BookController.refreshToc(parameters);
        return _jsonResponse(result.toJson());
      case '/getBookContent':
        // 获取章节内容（对应原项目 Line 95-98）
        final result = await BookController.getBookContent(parameters);
        return _jsonResponse(result.toJson());
      case '/cover':
        // 获取封面（对应原项目 Line 99-102）
        final result = BookController.getCover(parameters);
        return _jsonResponse(result.toJson());
      case '/image':
        // 获取图片（对应原项目 Line 103-106）
        final result = BookController.getImg(parameters);
        return _jsonResponse(result.toJson());
      case '/getReadConfig':
        // 获取阅读配置（对应原项目 Line 107-110）
        final result = BookController.getWebReadConfig();
        return _jsonResponse(result.toJson());
      case '/getRssSource':
        // 获取单个RSS源（对应原项目 Line 111-114）
        final result = await RssSourceController.getSource(parameters);
        return _jsonResponse(result.toJson());
      case '/getRssSources':
        // 获取所有RSS源（对应原项目 Line 115-118）
        final result = await RssSourceController.sources;
        return _jsonResponse(result.toJson());
      case '/getReplaceRules':
        // 获取所有替换规则（对应原项目 Line 119-122）
        final result = await ReplaceRuleController.allRules;
        return _jsonResponse(result.toJson());
      default:
        // 尝试返回静态资源（对应原项目 Line 97-100）
        return await _serveStaticResource(uri);
    }
  }

  /// 提供静态资源（对应原项目 AssetsWeb.getResponse）
  Future<shelf.Response> _serveStaticResource(String uri) async {
    // 使用 AssetsWeb 模块提供静态资源服务
    return await _assetsWeb.getResponse(uri);
  }

  /// CORS 中间件（对应原项目 Line 41-44, 133-134）
  shelf.Middleware _corsMiddleware() {
    return (shelf.Handler innerHandler) {
      return (shelf.Request request) async {
        final response = await innerHandler(request);
        return response.change(
          headers: {
            'Access-Control-Allow-Methods': 'GET, POST',
            'Access-Control-Allow-Origin': request.headers['origin'] ?? '*',
          },
        );
      };
    };
  }

  /// JSON 响应
  shelf.Response _jsonResponse(Map<String, dynamic> data) {
    return shelf.Response.ok(
      jsonEncode(data),
      headers: {'Content-Type': 'application/json'},
    );
  }
}
