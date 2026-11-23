/// 全局 Toast 浮层（对齐原项目 toastOnUi）
///
/// 上游用 Android Toast——真正的浮层，不参与布局、不依赖 Scaffold，
/// 因此不会因为底部栏/SafeArea 在页面底部留出空白。
///
/// 本端已有 toastification（ToastificationWrapper 挂在应用根部），
/// 这里统一封装：替代 SnackBar，避免 fixed SnackBar 被底栏顶起。
/// 调用处无需 BuildContext，脚本/异步回调里也能直接用。
library;

import 'package:material_ui/material_ui.dart';
import 'package:toastification/toastification.dart';

enum AppToastType { info, success, warning, error }

/// 显示浮层提示。默认底部居中、2 秒自动消失，与上游 Toast 一致。
void showAppToast(
  String message, {
  AppToastType type = AppToastType.info,
  Duration duration = const Duration(seconds: 2),
}) {
  if (message.isEmpty) return;
  toastification.show(
    title: Text(message),
    type: switch (type) {
      AppToastType.info => ToastificationType.info,
      AppToastType.success => ToastificationType.success,
      AppToastType.warning => ToastificationType.warning,
      AppToastType.error => ToastificationType.error,
    },
    style: ToastificationStyle.fillColored,
    autoCloseDuration: duration,
    // 上游 Toast 在底部；floating 不参与布局，不吃底栏高度
    alignment: Alignment.bottomCenter,
    showProgressBar: false,
    closeOnClick: true,
    pauseOnHover: false,
    dragToClose: true,
    applyBlurEffect: true,
  );
}
