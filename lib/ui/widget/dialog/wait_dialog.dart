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
    barrierDismissible: false, // 对应原项目不可点击外部关闭
    builder: (dialogContext) => PopScope(
      canPop: false, // 不允许返回键关闭
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          onCancel?.call();
        }
      },
      child: WaitDialog(message: message),
    ),
  );
}

/// 隐藏等待对话框
void hideWaitDialog(BuildContext context) {
  Navigator.of(context).pop();
}
