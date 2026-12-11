/// 共享接收器活动 - 对应原项目 SharedReceiverActivity.kt
///
/// Flutter 中使用 app_links 包处理 Deep Links 和系统级分享
///
/// 注意：此功能主要适用于 Android/iOS 平台
/// Windows 平台不支持系统级分享
library;

import 'dart:async';

import '../../constants/app_schemes.dart';

import 'package:app_links/app_links.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/app_log.dart'; // AppLog
import '../constants/app_pattern.dart'; // AppPattern
import '../constants/event_bus.dart';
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
    final urls = text.split(AppPattern.spaceRegex);
    final result = <String>[];

    for (final url in urls) {
      final trimmedUrl = url.trim();
      if (trimmedUrl.startsWith(RegExp(r'http'))) {
        result.add(trimmedUrl);
      }
    }

    if (result.isNotEmpty) {
      // 有 URL，导航到在线导入页面（对应原项目 Line 55: startActivity<MainActivity>）
      _navigateToOnLineImport(result.first);
    } else {
      // 没有 URL，导航到搜索页（对应原项目 Line 57: startActivity<SearchActivity>）
      _navigateToSearch(text);
    }
  }

  /// 处理朗读请求（对应原项目 initIntent Line 38-40）
  static Future<void> handleReadAloudRequest() async {
    // 触发朗读功能（对应原项目 MediaButtonReceiver.readAloud(appCtx, false)）

    // 发送事件通知 ReadAloud 服务启动朗读
    // ReadAloud 模型已监听此事件，无需修改
    postEvent(EventBus.readAloudPlay, {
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
        // 处理 link
        _handleDeepLink(uri);
      },
      onError: (err) {
        AppLog().put('处理 Deep Link 失败', error: err);
      },
    );

    // 检查初始 link（应用从后台唤醒时）
    unawaited(_checkInitialLink());
  }

  /// 取消注册共享接收器
  static void unRegister() {
    unawaited(_linkSubscription?.cancel());
    _linkSubscription = null;
    _appLinks = null;
  }

  /// 检查初始 link
  static Future<void> _checkInitialLink() async {
    try {
      final initialLink = await _appLinks?.getInitialLink();
      if (initialLink != null) {
        _handleDeepLink(initialLink);
      }
    } catch (e) {
      AppLog().put('检查初始 link 失败', error: e);
    }
  }

  /// 处理 Deep Link（对应原项目 initIntent）
  ///
  /// 不再通过事件总线发送事件，而是直接导航到对应页面执行操作
  static void _handleDeepLink(Uri uri) {
    final scheme = uri.scheme;

    // iOS 文件分享的 file:// 由 IosFileReceiver 复制到 inbox 后走接收窗口。
    // app_links 冷启动时也会把它当 initialLink 送来，按文本处理会误跳搜索页。
    if (scheme == 'file') return;

    // 根据不同的 link 类型处理
    if (isInternalScheme(scheme)) {
      // legado:// 或 yuedu:// 协议的 links（对应原项目 Line 318, 505）
      // 直接导航到在线导入页面，由 OnLineImportActivity 解析并处理
      _navigateToOnLineImport(uri.toString());
    } else if (scheme == 'http' || scheme == 'https') {
      // HTTP/HTTPS links，可能是书源 URL，导航到在线导入页面
      _navigateToOnLineImport(uri.toString());
    } else {
      // 其他协议，尝试作为文本处理
      unawaited(handleSharedText(uri.toString()));
    }
  }

  /// 导航到在线导入页面
  ///
  /// 对应原项目: `startActivity<OnLineImportActivity>` { data = uri }
  /// 冷启动时 Navigator context 尚未就绪，先存着，稍后重试
  static String? _pendingImportUrl;
  static Timer? _pendingImportTimer;

  static void _navigateToOnLineImport(String url) {
    final context = navigatorKey.currentContext;
    if (context != null) {
      _pendingImportUrl = null;
      _pendingImportTimer?.cancel();
      _pendingImportTimer = null;
      Navigator.of(context).push(
        MaterialPageRoute(builder: (context) => OnLineImportActivity(url: url)),
      );
      return;
    }

    // 通过 URL scheme 冷启动时，Flutter 侧还没挂载好 Navigator，
    // 直接放弃会把这次导入丢掉——故暂存并轮询等待
    _pendingImportUrl = url;
    _pendingImportTimer?.cancel();
    var attempts = 0;
    _pendingImportTimer = Timer.periodic(const Duration(milliseconds: 200), (
      timer,
    ) {
      attempts++;
      final ctx = navigatorKey.currentContext;
      if (ctx != null) {
        timer.cancel();
        _pendingImportTimer = null;
        final pending = _pendingImportUrl;
        _pendingImportUrl = null;
        if (pending != null) {
          Navigator.of(ctx).push(
            MaterialPageRoute(
              builder: (context) => OnLineImportActivity(url: pending),
            ),
          );
        }
      } else if (attempts >= 50) {
        // 约 10 秒仍未就绪则放弃
        timer.cancel();
        _pendingImportTimer = null;
        _pendingImportUrl = null;
        AppLog().put('等待 Navigator context 超时，导入链接已丢弃');
      }
    });
  }

  /// 导航到搜索页
  ///
  /// 对应原项目: `startActivity<SearchActivity>` { putExtra("key", keyword) }
  static void _navigateToSearch(String keyword) {
    final context = navigatorKey.currentContext;
    if (context == null) {
      AppLog().put('Navigator context 不可用，无法导航到搜索页');
      return;
    }

    unawaited(
      appRouter.push('/search?keyword=${Uri.encodeComponent(keyword)}'),
    );
  }
}
