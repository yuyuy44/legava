/// 共享接收器活动 - 对应原项目 SharedReceiverActivity.kt
///
/// Flutter 中使用 app_links 包处理 Deep Links 和系统级分享
///
/// 注意：此功能主要适用于 Android/iOS 平台
/// Windows 平台不支持系统级分享
library;

import 'dart:async';
import 'dart:convert'; // jsonDecode
import 'package:app_links/app_links.dart';
import 'package:dio/dio.dart'; // Dio
import '../constants/event_bus.dart' as event_constants; // EventBus constants
import '../helpers/http/http_helper.dart'; // HttpHelper
import '../utils/event_bus_extensions.dart'; // EventBus class + eventBus instance

/// 共享接收器
class SharedReceiverActivity {
  static AppLinks? _appLinks;
  static StreamSubscription<Uri>? _linkSubscription;

  /// 处理分享的文本（对应原项目 dispose Line 44-59）
  static Future<void> handleSharedText(String text) async {
    if (text.trim().isEmpty) {
      return;
    }

    // 提取 URL（对应原项目 Line 48-53）
    final urls = text.split(RegExp(r'\s+'));
    final result = <String>[];

    for (final url in urls) {
      final trimmedUrl = url.trim();
      if (trimmedUrl.startsWith(RegExp(r'http'))) {
        result.add(trimmedUrl);
      }
    }

    if (result.isNotEmpty) {
      // 有 URL，跳转到主界面并添加书源（对应原项目 Line 55）
      print('检测到 ${result.length} 个 URL');
      print('URLs: ${result.join('\n')}');

      // 发送事件通知 UI 层导航到主页并导入书源
      eventBus.emit(event_constants.EventBus.navigateToMain, result);
    } else {
      // 没有 URL，启动搜索（对应原项目 Line 57）
      print('搜索文本: $text');

      // 发送事件通知 UI 层导航到搜索页
      eventBus.emit(event_constants.EventBus.navigateToSearch, text);
    }
  }

  /// 处理朗读请求（对应原项目 initIntent Line 38-40）
  static Future<void> handleReadAloudRequest() async {
    // 触发朗读功能（对应原项目 MediaButtonReceiver.readAloud(appCtx, false)）
    print('触发朗读功能');

    // 发送事件通知 ReadAloud 服务启动朗读
    eventBus.emit(event_constants.EventBus.readAloudPlay, {
      'play': true,
      'chapterIndex': 0,
      'paragraphIndex': 0,
    });
  }

  /// 注册共享接收器
  ///
  /// 在 Android 中通过 Intent Filter 配置
  /// 在 iOS 中通过 Universal Links 配置
  /// 在 Flutter 中使用 app_links 包监听 Deep Links
  static void register() {
    _appLinks = AppLinks();

    // 监听所有传入的 links（对应原项目 onCreate + initIntent）
    _linkSubscription = _appLinks!.uriLinkStream.listen(
      (uri) {
        print('收到 Deep Link: $uri');

        // 处理 link
        _handleDeepLink(uri);
      },
      onError: (err) {
        print('处理 Deep Link 失败: $err');
      },
    );

    // 检查初始 link（应用从后台唤醒时）
    _checkInitialLink();

    print('SharedReceiverActivity 已注册');
  }

  /// 取消注册共享接收器
  static void unRegister() {
    _linkSubscription?.cancel();
    _linkSubscription = null;
    _appLinks = null;

    print('SharedReceiverActivity 已取消注册');
  }

  /// 检查初始 link
  static Future<void> _checkInitialLink() async {
    try {
      final initialLink = await _appLinks?.getInitialLink();
      if (initialLink != null) {
        print('检测到初始 Deep Link: $initialLink');
        _handleDeepLink(initialLink);
      }
    } catch (e) {
      print('检查初始 link 失败: $e');
    }
  }

  /// 处理 Deep Link（对应原项目 initIntent）
  static void _handleDeepLink(Uri uri) {
    final scheme = uri.scheme;
    final host = uri.host;
    final path = uri.path;
    final queryParameters = uri.queryParameters;

    print('Scheme: $scheme, Host: $host, Path: $path');
    print('Query Parameters: $queryParameters');

    // 根据不同的 link 类型处理
    if (scheme == 'legado' || scheme == 'yuedu') {
      // legado:// 或 yuedu:// 协议的 links（对应原项目 Line 318, 505）
      _handleLegadoLink(host, path, queryParameters);
    } else if (scheme == 'http' || scheme == 'https') {
      // HTTP/HTTPS links，可能是书源 URL
      handleSharedText(uri.toString());
    } else {
      // 其他协议，尝试作为文本处理
      handleSharedText(uri.toString());
    }
  }

  /// 处理 legado:// 或 yuedu:// 协议的 links
  ///
  /// 对应原项目 OnLineImportActivity.kt Line 51-102
  ///
  /// 标准格式: legado://import/{path}?src={url}
  /// path 类型: bookSource, rssSource, replaceRule, textTocRule, httpTTS, dictRule, theme, readConfig, addToBookshelf
  ///
  /// 兼容格式: legado://importonline/{host}?src={url}
  /// host 类型: booksource, rsssource, replace
  static void _handleLegadoLink(
    String? host,
    String? path,
    Map<String, String> params,
  ) {
    final url = params['src'];
    if (url == null || url.isEmpty) {
      print('错误: 缺少 src 参数');
      return;
    }

    print('导入 URL: $url');

    // 标准格式: legado://import/{path}?src={url}
    if (path != null && path.startsWith('/import/')) {
      final importPath = path.substring(8); // 移除 '/import/' 前缀
      _handleImportPath(importPath, url);
      return;
    }

    // 兼容格式: legado://importonline/{host}?src={url}
    if (host == 'importonline') {
      final importHost = params['host'] ?? path;
      _handleImportOnlineHost(importHost, url);
      return;
    }

    // 未知格式，尝试自动判断
    print('未知的 legado 协议格式，尝试自动判断类型');
    _autoDetermineType(url);
  }

  /// 自动判断导入类型（对应原项目 OnLineImportViewModel.determineType + BaseAssociationViewModel.importJson）
  static Future<void> _autoDetermineType(String url) async {
    try {
      print('开始自动判断导入类型: $url');

      // 下载 URL 内容（对应原项目 Line 80-87）
      final dio = HttpHelper().dio;
      final response = await dio.get(
        url,
        options: Options(responseType: ResponseType.bytes),
      );

      final bytes = response.data as List<int>;
      final contentType = response.headers.value('content-type')?.toLowerCase();

      print('Content-Type: $contentType');

      // 根据 Content-Type 判断（对应原项目 Line 88-92）
      if (contentType == 'application/zip' ||
          contentType == 'application/octet-stream') {
        // ZIP 文件 → 阅读配置
        print('检测到 ZIP 文件，导入阅读配置');
        eventBus.emit(event_constants.EventBus.importReadConfig, url);
        return;
      }

      // 其他类型 → 解析 JSON（对应原项目 Line 93-106）
      final jsonString = utf8.decode(bytes);
      final jsonData = jsonDecode(jsonString);

      // 判断 JSON 结构（对应原项目 BaseAssociationViewModel.importJson Line 22-44）
      String? detectedType;

      if (jsonData is List && jsonData.isNotEmpty) {
        // 数组格式，检查第一个元素
        final firstItem = jsonData[0];
        if (firstItem is Map<String, dynamic>) {
          detectedType = _detectTypeFromMap(firstItem);
        }
      } else if (jsonData is Map<String, dynamic>) {
        // 对象格式
        detectedType = _detectTypeFromMap(jsonData);
      }

      if (detectedType != null) {
        print('检测到类型: $detectedType');
        _emitImportEvent(detectedType, url);
      } else {
        print('无法识别的 JSON 格式');
      }
    } catch (e) {
      print('自动判断类型失败: $e');
      // 降级处理：默认当作书源
      print('降级处理：默认为书源导入');
      eventBus.emit(event_constants.EventBus.importBookSource, url);
    }
  }

  /// 从 Map 中检测类型（对应原项目 BaseAssociationViewModel.importJson Line 22-44）
  static String? _detectTypeFromMap(Map<String, dynamic> map) {
    if (map.containsKey('bookSourceUrl')) {
      return 'booksource';
    }
    if (map.containsKey('sourceUrl')) {
      return 'rsssource';
    }
    if (map.containsKey('pattern')) {
      return 'replacerule';
    }
    if (map.containsKey('themeName')) {
      return 'theme';
    }
    if (map.containsKey('showRule')) {
      return 'dictrule';
    }
    if (map.containsKey('name') && map.containsKey('rule')) {
      return 'texttocrule';
    }
    if (map.containsKey('name') && map.containsKey('url')) {
      return 'httptts';
    }
    return null;
  }

  /// 根据类型发送对应的事件
  static void _emitImportEvent(String type, String url) {
    switch (type) {
      case 'booksource':
        eventBus.emit(event_constants.EventBus.importBookSource, url);
        break;
      case 'rsssource':
        eventBus.emit(event_constants.EventBus.importRssSource, url);
        break;
      case 'replacerule':
        eventBus.emit(event_constants.EventBus.importReplaceRule, url);
        break;
      case 'theme':
        eventBus.emit(event_constants.EventBus.importTheme, url);
        break;
      case 'dictrule':
        eventBus.emit(event_constants.EventBus.importDictRule, url);
        break;
      case 'texttocrule':
        eventBus.emit(event_constants.EventBus.importTxtTocRule, url);
        break;
      case 'httptts':
        eventBus.emit(event_constants.EventBus.importHttpTts, url);
        break;
      default:
        print('未知的导入类型: $type');
    }
  }

  /// 处理标准格式路径（对应原项目 Line 57-86）
  static void _handleImportPath(String path, String url) {
    switch (path.toLowerCase()) {
      case 'booksource':
        print('导入书源: $url');
        eventBus.emit(event_constants.EventBus.importBookSource, url);
        break;

      case 'rsssource':
        print('导入 RSS 源: $url');
        eventBus.emit(event_constants.EventBus.importRssSource, url);
        break;

      case 'replacerule':
        print('导入替换规则: $url');
        eventBus.emit(event_constants.EventBus.importReplaceRule, url);
        break;

      case 'texttocrule':
        print('导入 TXT 目录规则: $url');
        eventBus.emit(event_constants.EventBus.importTxtTocRule, url);
        break;

      case 'httptts':
        print('导入 HTTP TTS: $url');
        eventBus.emit(event_constants.EventBus.importHttpTts, url);
        break;

      case 'dictrule':
        print('导入字典规则: $url');
        eventBus.emit(event_constants.EventBus.importDictRule, url);
        break;

      case 'theme':
        print('导入主题: $url');
        eventBus.emit(event_constants.EventBus.importTheme, url);
        break;

      case 'readconfig':
        print('导入阅读配置: $url');
        // 发送事件通知 UI 层下载并解析阅读配置
        // 对应原项目: viewModel.getBytes(url) -> importReadConfig()
        eventBus.emit(event_constants.EventBus.importReadConfig, url);
        break;

      case 'addtobookshelf':
        print('添加到书架: $url');
        // 发送事件通知 UI 层显示添加对话框
        // 对应原项目: showDialogFragment(AddToBookshelfDialog(url, true))
        eventBus.emit(event_constants.EventBus.addToBookshelf, url);
        break;

      default:
        print('未知的导入类型: $path');
        // 尝试自动判断
        _autoDetermineType(url);
    }
  }

  /// 处理兼容格式 host（对应原项目 Line 87-100）
  static void _handleImportOnlineHost(String? host, String url) {
    switch (host?.toLowerCase()) {
      case 'booksource':
        print('导入书源: $url');
        eventBus.emit(event_constants.EventBus.importBookSource, url);
        break;

      case 'rsssource':
        print('导入 RSS 源: $url');
        eventBus.emit(event_constants.EventBus.importRssSource, url);
        break;

      case 'replace':
        print('导入替换规则: $url');
        eventBus.emit(event_constants.EventBus.importReplaceRule, url);
        break;

      default:
        print('未知的 importonline host: $host，尝试自动判断');
        _autoDetermineType(url);
    }
  }
}
