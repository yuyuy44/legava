/// 配置 ViewModel - 对应原 Android 项目的 ConfigViewModel.kt
library;

import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/helpers/app_webdav.dart';
import 'package:legava/helpers/book/book_help.dart';
import 'package:legava/constants/app_log.dart'; // AppLog
import 'package:legava/utils/file_utils.dart'; // FileUtils
import 'package:path_provider/path_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'config_view_model.g.dart';

/// 配置状态
class ConfigState {
  const ConfigState();
}

/// 配置 ViewModel
@Riverpod(keepAlive: true)
class ConfigViewModel extends _$ConfigViewModel {

  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  @override
  ConfigState build() => const ConfigState();

  /// 更新 WebDav 配置（对应原项目 Line 18-22）
  Future<void> upWebDavConfig() async {
    try {
      await AppWebDav().upConfig();
    } catch (e) {
      AppLog().put('更新 WebDav 配置失败', error: e);
    }
  }

  /// 清除缓存（对应原项目 Line 24-31）
  Future<void> clearCache() async {
    try {
      // 1. 清除 BookHelp 缓存（对应原项目 Line 26）
      await BookHelp.clearCache();

      // 2. 清理应用缓存目录（对应原项目 Line 27）
      //
      // 只清本应用创建的缓存子目录，**不能**删整个系统临时目录：
      // getTemporaryDirectory() 返回的就是 Windows 的 %TEMP%，里面还有
      // media_kit、flutter_cache_manager 等依赖的运行时文件，整体删除会让
      // 它们之后写入全部失败（errno 5 拒绝访问，且重启无效）。
      await FileUtils.clearCache();
    } catch (e) {
      AppLog().put('清除缓存失败', error: e);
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

      // 4. 延迟3秒后重启应用（对应原项目 Line 38-39）
      await Future.delayed(const Duration(seconds: 3));
      restartApp();
    } catch (e) {
      AppLog().put('清除 WebView 数据失败', error: e);
      rethrow;
    }
  }

  /// 压缩数据库（对应原项目 Line 43-49）
  Future<void> shrinkDatabase() async {
    try {
      await _appDb.shrinkDatabase();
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
  /// - Desktop (Windows/macOS): 使用 Process.start 重新启动
  /// - Android/iOS: 使用 SystemNavigator.pop() 优雅退出（而非 exit(0)）
  void restartApp() {
    // 对于桌面平台，可以尝试重新启动
    if (Platform.isWindows || Platform.isMacOS) {
      try {
        // 获取当前可执行文件路径
        final executable = Platform.resolvedExecutable;
        // 启动新进程
        unawaited(Process.start(executable, []));
        // 退出当前进程
        exit(0);
      } catch (e) {
        AppLog().put('重启应用失败', error: e);
        exit(0);
      }
    } else {
      // 移动平台：使用 SystemNavigator.pop() 优雅退出
      // 比 exit(0) 更安全，允许 Flutter 引擎正常清理资源
      // exit(0) 会立即终止进程，可能导致数据丢失
      unawaited(SystemNavigator.pop());
    }
  }
}

