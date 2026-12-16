/// 跨平台系统栏样式工具。
///
/// Android 读 `statusBarIconBrightness`（图标本身亮度），iOS 读
/// `statusBarBrightness`（状态栏背景亮度，浅背景对应深色图标）。两者语义
/// 相反，业务代码只传 `darkIcons`，由这里统一转换，避免夜间模式在 iOS 失效。
library;

import 'package:flutter/services.dart';

SystemUiOverlayStyle systemUiStyle({
  required bool darkIcons,
  Color? statusBarColor,
  Color? systemNavigationBarColor,
  Brightness? systemNavigationBarIconBrightness,
}) {
  return SystemUiOverlayStyle(
    statusBarColor: statusBarColor,
    statusBarBrightness: darkIcons ? Brightness.light : Brightness.dark,
    statusBarIconBrightness: darkIcons ? Brightness.dark : Brightness.light,
    systemNavigationBarColor: systemNavigationBarColor,
    systemNavigationBarIconBrightness: systemNavigationBarIconBrightness,
  );
}
