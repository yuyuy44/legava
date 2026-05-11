/// 二维码扫码结果契约 - 对应原 Android 项目的 QrCodeResult.kt
library;

import 'package:flutter/material.dart';
import 'qrcode_activity.dart';

/// 二维码扫码结果契约
///
/// 用于通过 go_router 进行页面跳转并返回扫码结果
class QrCodeResult {
  /// 启动二维码扫码页面
  static Future<String?> launch(BuildContext context) async {
    // TODO: 实现完整的导航逻辑，需要集成 go_router
    // 当前使用 Navigator.push 作为临时方案
    final result = await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (context) => const QrCodeActivity()));

    return result as String?;
  }
}
