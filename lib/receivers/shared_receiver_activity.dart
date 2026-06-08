/// 共享接收器活动 - 对应原项目 SharedReceiverActivity.kt
///
/// Flutter 中使用 app_links 包处理 Deep Links 和系统级分享
///
/// 注意：此功能主要适用于 Android/iOS 平台
/// Windows 平台不支持系统级分享
library;

import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import '../constants/event_bus.dart' as event_constants;
import '../utils/event_bus_extensions.dart'; // EventBus class + eventBus instance
import '../ui/app_router.dart'; // navigatorKey, appRouter
import '../ui/association/on_line_import_activity.dart'; // OnLineImportActivity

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
      // 有 URL，导航到在线导入页面（对应原项目 Line 55: startActivity<MainActivity>）
      print('检测到 ${result.length} 个 URL');
      _navigateToOnLineImport(result.first);
    } else {
      // 没有 URL，导航到搜索页（对应原项目 Line 57: startActivity<SearchActivity>）
      print('搜索文本: $text');
      _navigateToSearch(text);
    }
  }

  /// 处理朗读请求（对应原项目 initIntent Line 38-40）
  static Future<void> handleReadAloudRequest() async {
    // 触发朗读功能（对应原项目 MediaButtonReceiver.readAloud(appCtx, false)）
    print('触发朗读功能');

    // 发送事件通知 ReadAloud 服务启动朗读
    // ReadAloud 模型已监听此事件，无需修改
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
  ///
  /// 不再通过事件总线发送事件，而是直接导航到对应页面执行操作
  static void _handleDeepLink(Uri uri) {
    final scheme = uri.scheme;

    print('Scheme: $scheme, Host: ${uri.host}, Path: ${uri.path}');

    // 根据不同的 link 类型处理
    if (scheme == 'legado' || scheme == 'yuedu') {
      // legado:// 或 yuedu:// 协议的 links（对应原项目 Line 318, 505）
      // 直接导航到在线导入页面，由 OnLineImportActivity 解析并处理
      _navigateToOnLineImport(uri.toString());
    } else if (scheme == 'http' || scheme == 'https') {
      // HTTP/HTTPS links，可能是书源 URL，导航到在线导入页面
      _navigateToOnLineImport(uri.toString());
    } else {
      // 其他协议，尝试作为文本处理
      handleSharedText(uri.toString());
    }
  }

  /// 导航到在线导入页面
  ///
  /// 对应原项目: `startActivity<OnLineImportActivity>` { data = uri }
  static void _navigateToOnLineImport(String url) {
    final context = navigatorKey.currentContext;
    if (context == null) {
      print('错误: Navigator context 不可用，无法导航到在线导入页面');
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => OnLineImportActivity(url: url),
      ),
    );
  }

  /// 导航到搜索页
  ///
  /// 对应原项目: `startActivity<SearchActivity>` { putExtra("key", keyword) }
  static void _navigateToSearch(String keyword) {
    final context = navigatorKey.currentContext;
    if (context == null) {
      print('错误: Navigator context 不可用，无法导航到搜索页');
      return;
    }

    appRouter.push('/search?keyword=${Uri.encodeComponent(keyword)}');
  }
}
