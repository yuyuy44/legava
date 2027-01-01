/// 平台自适应确认对话框（iOS 习惯：CupertinoAlertDialog）
///
/// iOS 使用圆角毛玻璃样式的 CupertinoAlertDialog，取消/破坏性按钮按系统
/// 规范横排；其它平台沿用项目原有 AlertDialog，避免改变 Android/Windows 观感。
library;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:material_ui/material_ui.dart';

import '../../../utils/app_toast.dart';

Future<bool> showAdaptiveConfirm({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmLabel,
  String? cancelLabel,
  bool destructive = false,
  Key? cancelKey,
  Key? confirmKey,
}) async {
  final cancel = cancelLabel ?? 'cancel';
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(title),
        content: AppToast.constrainedMessage(message),
        actions: [
          CupertinoDialogAction(
            key: cancelKey,
            isDefaultAction: true,
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(cancel),
          ),
          CupertinoDialogAction(
            key: confirmKey,
            isDestructiveAction: destructive,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: AppToast.constrainedMessage(message),
      actions: [
        TextButton(
          key: cancelKey,
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(cancel),
        ),
        TextButton(
          key: confirmKey,
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
