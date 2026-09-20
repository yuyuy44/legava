import 'package:flutter/material.dart';

/// 统一的轻量消息提示入口
///
/// 项目内提示原先到处直接调用 `ScaffoldMessenger.showSnackBar`，
/// 共 482 处、散布 103 个文件，导致：
/// - 无法统一调整样式、时长与位置；
/// - 无法按平台差异化（桌面端不适合贴底提示）；
/// - 底部有工具栏的页面会被提示遮挡，却只能逐处修。
///
/// 封装后这些行为只需在此处修改一次即可全局生效。
///
/// 用法：
/// ```dart
/// AppToast.show(context, '保存成功');
/// // 底部有工具栏的页面（如 webview）抬高避让
/// AppToast.show(context, '保存成功', bottomMargin: 56);
/// ```
class AppToast {
  AppToast._();

  /// 默认显示时长
  static const Duration defaultDuration = Duration(seconds: 4);

  /// 显示一条消息
  ///
  /// [bottomMargin] 距底部的间距。默认 12；若当前页面底部有工具栏
  /// （如 webview 页面的导航工具栏，高 48），传 56 以避免遮挡。
  static void show(
    BuildContext context,
    String message, {
    Duration duration = defaultDuration,
    double bottomMargin = 12,
  }) {
    _showSnackBar(context, _buildSnackBar(message, duration, bottomMargin));
  }

  /// 构造统一的 SnackBar（floating 样式，避免贴底遮挡工具栏）
  static SnackBar _buildSnackBar(
    String message,
    Duration duration,
    double bottomMargin,
  ) {
    return SnackBar(
      content: Text(message),
      duration: duration,
      behavior: SnackBarBehavior.floating,
      margin: EdgeInsets.only(left: 12, right: 12, bottom: bottomMargin),
    );
  }

  /// 使用已捕获的 ScaffoldMessengerState 显示消息
  ///
  /// 许多调用点在 await 之前先捕获 `final messenger = ScaffoldMessenger.of(context)`，
  /// 以避免异步完成后 context 失效。这类调用改用本方法，可保留原有的
  /// 异步安全写法，同时享受统一的位置与样式。
  static void showMessenger(
    ScaffoldMessengerState messenger,
    String message, {
    Duration duration = defaultDuration,
    double bottomMargin = 12,
  }) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(_buildSnackBar(message, duration, bottomMargin));
  }

  /// 显示带操作按钮的消息（如「确认」「撤销」）
  static void showAction(
    BuildContext context, {
    required String message,
    required String actionLabel,
    required VoidCallback onAction,
    Duration duration = defaultDuration,
    double bottomMargin = 12,
  }) {
    _showSnackBar(
      context,
      SnackBar(
        content: Text(message),
        duration: duration,
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.only(
          left: 12,
          right: 12,
          bottom: bottomMargin,
        ),
        action: SnackBarAction(
          label: actionLabel,
          onPressed: onAction,
        ),
      ),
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
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: duration,
          behavior: SnackBarBehavior.floating,
          margin: EdgeInsets.only(left: 12, right: 12, bottom: bottomMargin),
          action: SnackBarAction(label: actionLabel, onPressed: onAction),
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
    _showSnackBar(
      context,
      SnackBar(
        content: Text(message),
        duration: duration,
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.only(left: 12, right: 12, bottom: bottomMargin),
        action: SnackBarAction(label: actionLabel, onPressed: onAction),
      ),
    );
  }

  /// 统一走 ScaffoldMessenger，并吞掉「页面已销毁」场景下的异常
  ///
  /// 异步回调里常出现当前页面已被关闭的情况，此时直接调用会抛错。
  static void _showSnackBar(BuildContext context, SnackBar snackBar) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(snackBar);
  }
}
