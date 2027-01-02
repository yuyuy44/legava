import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart';

import 'dart:async';

import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:toastification/toastification.dart';

import 'app_i18n.dart';
import 'app_navigator_key.dart';

/// 统一的轻量消息提示入口（对齐原项目 toastOnUi）
///
/// 上游用 Android Toast——真正的浮层，不参与布局、不依赖 Scaffold。
/// 本端此前到处直接调用 `ScaffoldMessenger.showSnackBar`，导致：
/// - 底部有工具栏/底栏的页面会被提示顶起，在无底栏页面也留空白；
/// - 无法统一调整样式、时长与位置。
///
/// 现在纯消息提示走 toastification 浮层（`ToastificationWrapper`
/// 已挂应用根部），不推挤布局；带操作按钮的消息仍需交互，保留
/// floating SnackBar。所有方法签名保持兼容，调用处无需改动。
class AppToast {
  AppToast._();

  /// 默认显示时长
  static const Duration defaultDuration = Duration(seconds: 2);

  /// 显示一条消息（无 context 重载，供脚本/异步回调使用）
  ///
  /// 短成功/提示信息走浮层 Toast；长文本或异常信息自动分流到独立错误弹窗，
  /// 避免「2 秒消失 + 1/3 屏高截断」导致日志看不清。
  static void showMessage(
    String message, {
    Duration duration = defaultDuration,
  }) {
    if (_shouldShowAsErrorDialog(message)) {
      showError(message);
      return;
    }
    _showFloating(message, duration);
  }

  /// 是否为需要弹窗展示的长消息/异常
  static bool _shouldShowAsErrorDialog(String message) =>
      message.length > 80 ||
      message.contains('\n') ||
      message.startsWith('Exception') ||
      message.startsWith('FormatException') ||
      message.startsWith('TypeError') ||
      message.contains('StackTrace');

  /// 独立错误弹窗：可滚动、可复制，最高 70% 屏高（不受 1/3 限制）
  static void showError(String message, {String? title}) {
    final ctx = appNavigatorKey.currentContext;
    if (ctx == null || !ctx.mounted) return;
    final maxHeight = MediaQuery.sizeOf(ctx).height * 0.7;
    final content = ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: SingleChildScrollView(
        child: SelectableText(
          message,
          style: TextStyle(
            color: Theme.of(ctx).colorScheme.onSurface,
            fontSize: 13,
          ),
        ),
      ),
    );
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      unawaited(
        showCupertinoDialog<void>(
          context: ctx,
          builder: (dialogCtx) => CupertinoAlertDialog(
            title: Text(title ?? AppI18n.t('error')),
            content: content,
            actions: [
              CupertinoDialogAction(
                isDefaultAction: true,
                onPressed: () => Navigator.of(dialogCtx).pop(),
                child: Text('confirm'.getString(dialogCtx)),
              ),
            ],
          ),
        ),
      );
      return;
    }
    unawaited(
      showDialog<void>(
        context: ctx,
        builder: (dialogCtx) => AlertDialog(
          title: Text(title ?? AppI18n.t('error')),
          content: SizedBox(width: double.maxFinite, child: content),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: Text('confirm'.getString(dialogCtx)),
            ),
          ],
        ),
      ),
    );
  }

  /// 显示一条消息（浮层，不依赖 context 是否有效）
  static void show(
    BuildContext context,
    String message, {
    Duration duration = defaultDuration,
    double bottomMargin = 12,
  }) {
    _showFloating(message, duration);
  }

  /// 使用已捕获的 ScaffoldMessengerState 显示消息
  ///
  /// 保留签名以兼容 await 前捕获 messenger 的异步安全写法；
  /// 浮层不依赖 messenger，这里仅忽略该参数。
  static void showMessenger(
    ScaffoldMessengerState messenger,
    String message, {
    Duration duration = defaultDuration,
    double bottomMargin = 12,
  }) {
    _showFloating(message, duration);
  }

  /// 显示带操作按钮的消息（保留 floating SnackBar 以承载按钮）
  static void showAction(
    BuildContext context, {
    required String message,
    required String actionLabel,
    required VoidCallback onAction,
    Duration duration = defaultDuration,
    double bottomMargin = 12,
  }) {
    _showActionSnackBar(
      context,
      message: message,
      actionLabel: actionLabel,
      onAction: onAction,
      duration: duration,
      bottomMargin: bottomMargin,
    );
  }

  /// 使用已捕获的 ScaffoldMessengerState 显示带操作按钮的消息
  static void showActionMessenger(
    ScaffoldMessengerState messenger, {
    required String message,
    required String actionLabel,
    required VoidCallback onAction,
    Duration duration = defaultDuration,
    double bottomMargin = 12,
  }) {
    messenger.showSnackBar(
      _buildActionSnackBar(
        message: message,
        actionLabel: actionLabel,
        onAction: onAction,
        duration: duration,
        bottomMargin: bottomMargin,
      ),
    );
  }

  /// 使用 context 显示带操作按钮的消息
  static void showActionContext(
    BuildContext context, {
    required String message,
    required String actionLabel,
    required VoidCallback onAction,
    Duration duration = defaultDuration,
    double bottomMargin = 12,
  }) {
    _showActionSnackBar(
      context,
      message: message,
      actionLabel: actionLabel,
      onAction: onAction,
      duration: duration,
      bottomMargin: bottomMargin,
    );
  }

  /// 统一的长消息内容约束（不超过屏幕 1/3，超出可滚动）
  ///
  /// 供直接构造 SnackBar 或 AlertDialog 文案的页面复用，避免长文本撑出超大弹窗。
  static Widget constrainedMessage(String message) {
    final ctx = appNavigatorKey.currentContext;
    final maxHeight = ctx == null
        ? 220.0
        : (MediaQuery.sizeOf(ctx).height / 3 - 48).clamp(60.0, 220.0);
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: SingleChildScrollView(child: Text(message)),
    );
  }

  /// 浮层提示（无 context 依赖，不受底栏/SafeArea 影响）
  static void _showFloating(String message, Duration duration) {
    final ctx = appNavigatorKey.currentContext;
    // 长消息（脚本报错等）不撑出超大弹窗：整体高度限制在屏幕 1/3 内，
    // 超出部分可滚动查看。
    // iOS 习惯：顶部深色半透明无图标 HUD（类似系统通知横幅），
    // 不占据底部栏与 Home Indicator；其余平台保持原底部填充提示。
    final isIOS = defaultTargetPlatform == TargetPlatform.iOS;
    toastification.show(
      // 必须传 App 内的 context：ToastificationWrapper 挂在 MaterialApp 外，
      // 不传时 toast 读到默认亮色 Theme，夜间模式下提示条仍是亮色。
      context: ctx,
      title: constrainedMessage(message),
      type: ToastificationType.info,
      style: isIOS
          ? ToastificationStyle.simple
          : ToastificationStyle.fillColored,
      alignment: isIOS ? Alignment.topCenter : Alignment.bottomCenter,
      backgroundColor: isIOS ? const Color(0xD9333333) : null,
      foregroundColor: isIOS ? Colors.white : null,
      showIcon: isIOS ? false : null,
      borderRadius: isIOS ? BorderRadius.circular(12) : null,
      margin: isIOS
          ? const EdgeInsets.only(top: 12, left: 24, right: 24)
          : null,
      autoCloseDuration: duration,
      showProgressBar: false,
      closeOnClick: true,
      pauseOnHover: false,
      dragToClose: true,
      applyBlurEffect: true,
    );
  }

  static SnackBar _buildActionSnackBar({
    required String message,
    required String actionLabel,
    required VoidCallback onAction,
    required Duration duration,
    required double bottomMargin,
  }) {
    return SnackBar(
      content: constrainedMessage(message),
      duration: duration,
      behavior: SnackBarBehavior.floating,
      margin: EdgeInsets.only(left: 12, right: 12, bottom: bottomMargin),
      action: SnackBarAction(label: actionLabel, onPressed: onAction),
    );
  }

  static void _showActionSnackBar(
    BuildContext context, {
    required String message,
    required String actionLabel,
    required VoidCallback onAction,
    required Duration duration,
    required double bottomMargin,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.showSnackBar(
      _buildActionSnackBar(
        message: message,
        actionLabel: actionLabel,
        onAction: onAction,
        duration: duration,
        bottomMargin: bottomMargin,
      ),
    );
  }
}
