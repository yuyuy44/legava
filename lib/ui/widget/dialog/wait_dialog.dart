/// 等待对话框 - 对应原项目的 WaitDialog.kt (28行)
///
/// 功能：显示加载等待提示
/// 原项目 dialog_wait.xml 仅含 ThemeProgressBar + TextView，无按钮
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/utils/app_i18n.dart';

/// 等待对话框
class WaitDialog extends StatelessWidget {
  /// 提示文字
  final String message;

  const WaitDialog({
    super.key,
    this.message = '',
  });

  @override
  Widget build(BuildContext context) {
    // 对齐原项目 dialog_wait.xml: LinearLayout(wrap_content, horizontal, padding 20dp)
    return AlertDialog(
      content: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ThemeProgressBar pb（对齐原项目 XML Line 10-15: 30dp x 30dp, accent 色）
          SizedBox(
            width: 30,
            height: 30,
            child: CircularProgressIndicator(
              color: Color(ThemeConfig.getAccentColor()),
            ),
          ),
          const SizedBox(width: 16),
          // TextView tv_msg（对齐原项目 XML Line 17-24: primaryText 色）
          Flexible(
            child: Text(
              message.isEmpty ? AppI18n.t('loading') : message,
              style: TextStyle(color: Theme.of(context).textTheme.bodyMedium?.color),
            ),
          ),
        ],
      ),
    );
  }
}

/// 显示等待对话框
Future<void> showWaitDialog(
  BuildContext context, {
  String message = '',
  VoidCallback? onCancel, // 取消回调（对应原项目 setOnCancelListener）
}) async {
  // 防止重复触发取消回调（返回键和取消按钮可能同时触发）
  var cancelled = false;
  void handleCancel() {
    if (cancelled) return;
    cancelled = true;
    onCancel?.call();
  }

  unawaited(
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
        child: WaitDialog(message: message),
      ),
    ),
  );
}

/// 隐藏等待对话框
void hideWaitDialog(BuildContext context) {
  Navigator.of(context).pop();
}
