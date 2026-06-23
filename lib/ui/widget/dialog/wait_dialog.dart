/// 等待对话框 - 对应原项目的 WaitDialog.kt
///
/// 功能：显示加载等待提示
library;

import 'package:flutter/material.dart';

/// 等待对话框
class WaitDialog extends StatelessWidget {
  /// 提示文字
  final String message;

  /// 取消回调（可选，提供时显示取消按钮，对应原项目 setOnCancelListener）
  final VoidCallback? onCancel;

  const WaitDialog({
    super.key,
    this.message = '加载中...',
    this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      content: Row(
        children: [
          const CircularProgressIndicator(),
          const SizedBox(width: 16),
          Expanded(child: Text(message)),
          // 取消按钮（对应原项目 setOnCancelListener，桌面端无返回键时使用）
          if (onCancel != null)
            TextButton(
              onPressed: onCancel,
              child: const Text('取消'),
            ),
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
  // 防止重复触发取消回调（返回键和取消按钮可能同时触发）
  var cancelled = false;
  void handleCancel() {
    if (cancelled) return;
    cancelled = true;
    onCancel?.call();
  }

  showDialog(
    context: context,
    barrierDismissible: false, // 对应原项目 setCanceledOnTouchOutside(false)
    builder: (dialogContext) => PopScope(
      // 允许返回键/Escape关闭对话框（对应原项目 setOnCancelListener）
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          handleCancel();
        }
      },
      child: WaitDialog(
        message: message,
        onCancel: onCancel != null
            ? () {
                Navigator.of(dialogContext).pop();
                handleCancel();
              }
            : null,
      ),
    ),
  );
}

/// 隐藏等待对话框
void hideWaitDialog(BuildContext context) {
  Navigator.of(context).pop();
}
