/// 网络变化监听器 - 对应原项目 NetworkChangedListener.kt
///
/// Flutter 中使用 connectivity_plus 包监听网络变化
library;

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

/// 网络变化监听器
class NetworkChangedListener {
  /// 网络变化回调
  VoidCallback? onNetworkChanged;

  StreamSubscription<List<ConnectivityResult>>? _subscription;

  /// 注册监听器
  void register() {
    _subscription = Connectivity().onConnectivityChanged.listen((results) {
      // 当网络连接状态改变时触发回调
      onNetworkChanged?.call();
    });
  }

  /// 取消注册监听器
  void unRegister() {
    unawaited(_subscription?.cancel());
    _subscription = null;
  }

  /// 检查当前网络是否可用
  static Future<bool> isNetworkAvailable() async {
    final results = await Connectivity().checkConnectivity();
    return results.any((result) => result != ConnectivityResult.none);
  }
}
