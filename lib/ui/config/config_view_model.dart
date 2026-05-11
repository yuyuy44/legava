/// 配置 ViewModel - 对应原 Android 项目的 ConfigViewModel.kt
library;

import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';

/// 配置状态
class ConfigState {
  const ConfigState();
}

/// 配置 ViewModel
class ConfigViewModel extends StateNotifier<ConfigState> {
  ConfigViewModel() : super(const ConfigState());

  /// 更新 WebDav 配置
  Future<void> upWebDavConfig() async {
    // TODO: 实现 WebDav.upConfig()
    try {
      // await AppWebDav.upConfig();
      print('TODO: 实现 WebDav.upConfig()');
    } catch (e) {
      print('更新 WebDav 配置失败: $e');
    }
  }

  /// 清除缓存
  Future<void> clearCache() async {
    // TODO: 实现 BookHelp.clearCache() 和 FileUtils.delete(cacheDir)
    try {
      // await BookHelp.clearCache();
      // TODO: 实现 FileUtils.delete(cacheDir)
      print('TODO: 实现清除缓存功能');
    } catch (e) {
      print('清除缓存失败: $e');
    }
  }

  /// 清除 WebView 数据
  Future<void> clearWebViewData() async {
    // TODO: 实现清除 WebView 数据
    try {
      print('TODO: 实现清除 WebView 数据');
      // TODO: 延迟3秒后重启应用
    } catch (e) {
      print('清除 WebView 数据失败: $e');
    }
  }

  /// 压缩数据库
  Future<void> shrinkDatabase() async {
    try {
      await appDb.shrinkDatabase();
      print('压缩数据库成功');
      // TODO: 显示成功提示
    } catch (e) {
      print('压缩数据库失败: $e');
    }
  }
}

/// ConfigViewModel Provider
final configViewModelProvider =
    StateNotifierProvider<ConfigViewModel, ConfigState>(
      (ref) => ConfigViewModel(),
    );
