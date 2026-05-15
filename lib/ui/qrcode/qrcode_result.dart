/// 二维码扫码结果契约 - 对应原 Android 项目的 QrCodeResult.kt
library;

import 'package:flutter/material.dart';
import 'package:legado_flutter/ui/app_router.dart'; // navigatorKey
import 'qrcode_activity.dart'; // QrCodeActivity

/// 二维码扫码结果契约
///
/// 用于通过 go_router 进行页面跳转并返回扫码结果
class QrCodeResult {
  /// 启动二维码扫码页面（对应原项目 QrCodeResult.launch）
  ///
  /// @param context BuildContext（可选，如果不提供则使用全局 navigatorKey）
  /// @return 扫码结果字符串，如果用户取消则返回 null
  static Future<String?> launch([BuildContext? context]) async {
    // 使用 go_router 导航到二维码扫码页面
    final result = await navigatorKey.currentState?.push<String>(
      MaterialPageRoute(builder: (context) => const QrCodeActivity()),
    );

    return result;
  }
}
