/// 配置 ViewModel - 对应原 Android 项目的 ConfigViewModel.kt
library;

import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/helpers/app_webdav.dart';
import 'package:legado_flutter/helpers/book/book_help.dart';
import 'package:legado_flutter/constants/app_log.dart'; // AppLog
import 'package:path_provider/path_provider.dart';

/// 配置状态
class ConfigState {
  const ConfigState();
}

/// 配置 ViewModel
class ConfigViewModel extends StateNotifier<ConfigState> {
  ConfigViewModel() : super(const ConfigState());

  /// 更新 WebDav 配置（对应原项目 Line 18-22）
  Future<void> upWebDavConfig() async {
    try {
      await AppWebDav().upConfig();
      print('更新 WebDav 配置成功');
    } catch (e) {
      print('更新 WebDav 配置失败: $e');
    }
  }

  /// 清除缓存（对应原项目 Line 24-31）
  Future<void> clearCache() async {
    try {
      // 1. 清除 BookHelp 缓存（对应原项目 Line 26）
      await BookHelp.clearCache();

      // 2. 删除应用缓存目录（对应原项目 Line 27）
      final cacheDir = await getTemporaryDirectory();
      if (await cacheDir.exists()) {
        await cacheDir.delete(recursive: true);
      }

      print('清除缓存成功');
    } catch (e) {
      print('清除缓存失败: $e');
      rethrow;
    }
  }

  /// 清除 WebView 数据（对应原项目 Line 33-41）
  Future<void> clearWebViewData() async {
    try {
      // 1. 获取应用文档目录
      final appDir = await getApplicationDocumentsDirectory();

      // 2. 删除 webview 目录（对应原项目 Line 35）
      final webviewDir = Directory('${appDir.path}/webview');
      if (await webviewDir.exists()) {
        await webviewDir.delete(recursive: true);
      }

      // 3. 删除 hws_webview 目录（对应原项目 Line 36）
      final hwsWebviewDir = Directory('${appDir.path}/hws_webview');
      if (await hwsWebviewDir.exists()) {
        await hwsWebviewDir.delete(recursive: true);
      }

      print('清除 WebView 数据成功');

      // 4. 延迟3秒后重启应用（对应原项目 Line 38-39）
      await Future.delayed(const Duration(seconds: 3));
      restartApp();
    } catch (e) {
      print('清除 WebView 数据失败: $e');
      rethrow;
    }
  }

  /// 压缩数据库（对应原项目 Line 43-49）
  Future<void> shrinkDatabase() async {
    try {
      await appDb.shrinkDatabase();
      AppLog().put('Config: 压缩数据库成功');
    } catch (e) {
      AppLog().put('Config: 压缩数据库失败', error: e);
      rethrow;
    }
  }

  /// 重启应用（对应原项目 ContextExtensions.kt Line 209-222）
  ///
  /// 注意：语言切换场景不再使用此方法，改为通过 localeNotifier 动态切换。
  /// 此方法仅在 clearWebViewData 等真正需要重启的场景使用。
  ///
  /// 平台差异：
  /// - Desktop (Windows/Linux/macOS): 使用 Process.start 重新启动
  /// - Android/iOS: 使用 SystemNavigator.pop() 优雅退出（而非 exit(0)）
  void restartApp() {
    print('重启应用');

    // 对于桌面平台，可以尝试重新启动
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      try {
        // 获取当前可执行文件路径
        final executable = Platform.resolvedExecutable;
        // 启动新进程
        Process.start(executable, []);
        // 退出当前进程
        exit(0);
      } catch (e) {
        print('重启应用失败: $e');
        exit(0);
      }
    } else {
      // 移动平台：使用 SystemNavigator.pop() 优雅退出
      // 比 exit(0) 更安全，允许 Flutter 引擎正常清理资源
      // exit(0) 会立即终止进程，可能导致数据丢失
      SystemNavigator.pop();
    }
  }
}

/// ConfigViewModel Provider
final configViewModelProvider =
    StateNotifierProvider<ConfigViewModel, ConfigState>(
      (ref) => ConfigViewModel(),
    );
