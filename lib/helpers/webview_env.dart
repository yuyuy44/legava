
/// WebView 环境管理 - 对应 flutter_inappwebview Windows/macOS 平台的 WebViewEnvironment
///
/// 在 Windows/macOS 平台上，所有 InAppWebView 实例应共享同一个 WebViewEnvironment，
/// 避免多次创建独立环境导致资源冲突和崩溃。
/// Android/iOS 平台不需要 WebViewEnvironment，返回 null。
library;

import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

class WebViewEnv {
  static WebViewEnvironment? _instance;

  /// 获取全局 WebViewEnvironment 实例
  ///
  /// 在 Windows/macOS 上创建并缓存共享的 WebViewEnvironment，
  /// 在 Android/iOS 上返回 null（不需要）。
  static Future<WebViewEnvironment?> getInstance() async {
    if (!Platform.isWindows && !Platform.isMacOS) {
      return null;
    }
    if (_instance != null) {
      return _instance;
    }
    try {
      _instance = await WebViewEnvironment.create(
        settings: WebViewEnvironmentSettings(),
      );
    } catch (e) {
      // WebViewEnvironment 创建失败时返回 null，InAppWebView 会自行创建环境
      debugPrint('WebViewEnv: 创建 WebViewEnvironment 失败: $e');
    }
    return _instance;
  }

  /// 获取已初始化的实例（同步访问，可能为 null 如果尚未初始化）
  static WebViewEnvironment? get instance => _instance;

  /// 释放资源（应用退出时调用）
  static void dispose() {
    unawaited(_instance?.dispose());
    _instance = null;
  }
}
