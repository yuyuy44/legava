/// 等待对话框 - 对应原项目的 WaitDialog.kt
///
/// 功能：显示加载等待提示
library;

import 'package:flutter/material.dart';

/// 等待对话框
class WaitDialog extends StatelessWidget {
  /// 提示文字
  final String message;

  const WaitDialog({super.key, this.message = '加载中...'});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      content: Row(
        children: [
          const CircularProgressIndicator(),
          const SizedBox(width: 16),
          Text(message),
        ],
      ),
    );
  }
}

/// 显示等待对话框
Future<void> showWaitDialog(
  BuildContext context, {
  String message = '加载中...',
  VoidCallback? onCancel, // 取消回调（对应原项目 setOnCancelListener）
}) async {
  showDialog(
    context: context,
    barrierDismissible: true, // 允许点击背景关闭，触发取消回调
    builder: (dialogContext) => PopScope(
      canPop: true, // 允许关闭对话框
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          // 用户点击返回键时触发取消回调
          onCancel?.call();
        }
      },
      child: WaitDialog(message: message),
    ),
  ).then((_) {
    // 对话框关闭时触发取消回调（包括点击背景关闭）
    if (onCancel != null) {
      onCancel();
    }
  });
}

/// 隐藏等待对话框
void hideWaitDialog(BuildContext context) {
  Navigator.of(context).pop();
}
