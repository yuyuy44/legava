import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../config/read_book_config.dart'; // ReadBookConfig（阅读页布局开关）

/// 异形屏安全区计算（刘海 / 挖孔 / 灵动岛 / 折叠屏铰链）
///
/// 为什么需要单独一层：
/// - `MediaQuery.padding` 是**被系统 UI 调整过**的安全区，隐藏状态栏后
///   部分机型会把它算成 0，正文就顶到刘海/灵动岛下面了；
/// - `MediaQuery.viewPadding` 是**原始**窗口内边距（键盘不会影响，状态栏隐藏
///   也不变），Android 的 displayCutout、iOS 的 safeAreaInsets 都在里面。
///
/// 所以取两者的较大值最稳：既覆盖「状态栏可见」时的高度，也覆盖
/// 「状态栏隐藏」时挖孔/灵动岛仍然占位的情况。
///
/// 不需要第三方库：引擎已经把两端异形屏信息汇总到 MediaQuery。
class DisplaySafety {
  const DisplaySafety._();

  /// 原始安全区（左/上/右/下）
  ///
  /// 取 `viewPadding` 与 `padding` 的逐边最大值：
  /// - 刘海 / 灵动岛：iOS `viewPadding.top`（隐藏状态栏仍为 44~59）
  /// - 挖孔：Android `WindowInsets.displayCutout`
  /// - 横屏侧边挖孔：`left/right`
  /// - 底部手势条 / home indicator：`bottom`
  static EdgeInsets insetsOf(BuildContext context) {
    final mq = MediaQuery.of(context);
    final view = mq.viewPadding;
    final padded = mq.padding;
    return EdgeInsets.fromLTRB(
      math.max(view.left, padded.left),
      math.max(view.top, padded.top),
      math.max(view.right, padded.right),
      math.max(view.bottom, padded.bottom),
    );
  }

  /// 是否存在异形屏（刘海/挖孔/灵动岛）
  ///
  /// 判断依据：顶部或左右安全区明显大于普通状态栏（>= 24）。
  /// 仅用于「需要按机型做特殊布局」的场景，普通避让直接用 [insetsOf]。
  static bool hasCutout(BuildContext context) {
    final insets = insetsOf(context);
    return insets.top >= 24 || insets.left > 0 || insets.right > 0;
  }

  /// 底部手势区原始高度（键盘不影响，异形屏稳健值）
  static double bottomInsetOf(BuildContext context) => insetsOf(context).bottom;

  /// 底部栏内容的完整安全区留白。
  ///
  /// 背景铺满到屏幕底，图标停在圆角起始线以上——与 iOS 原生 TabBar
  /// 一致。不能只留一部分：图标会压进 Home Indicator 手势区。
  static double bottomContentInsetOf(BuildContext context) =>
      bottomInsetOf(context);

  /// 阅读页顶部占位高度（状态栏 / 剪裁区）
  ///
  /// **排版与绘制必须共用这一个值**，否则会出现
  /// 「正文比实际可用区域高 → 文字画到底部信息栏下面」的问题：
  ///
  /// - 状态栏可见：等于状态栏高度（`MediaQuery.padding.top`）；
  /// - 状态栏隐藏且「扩展到刘海」关闭：仍让出剪裁区高度
  ///   （`viewPadding.top`，iOS 隐藏状态栏后仍是 44~59）；
  /// - 状态栏隐藏且「扩展到刘海」开启：0（正文真正延伸进剪裁区）。
  ///
  /// [showHeader] 为真且状态栏隐藏时返回 0：此时页眉自己占据顶部，
  /// 不应再在其上方留一条刘海高度的空白（与原生阅读器一致）。
  static double readerStatusBarHeight(
    BuildContext context, {
    bool showHeader = false,
  }) {
    final config = ReadBookConfig.instance;
    if (!config.hideStatusBar) {
      return MediaQuery.paddingOf(context).top;
    }
    if (config.readBodyToLh || showHeader) return 0;
    return insetsOf(context).top;
  }

  /// 正文区域需要避让的边距
  ///
  /// - [extendToCutout]（阅读设置的「扩展到刘海」）：为真时顶部不避让；
  /// - [paddingCutouts]（阅读设置的「刘海适配」）：为真时左右/底部也避让，
  ///   用于横屏挖孔在侧边、或隐藏导航栏后仍要避开手势条的情况；
  /// - [avoidBottom]：是否避让底部（状态栏/页脚自己已处理时传 false）。
  static EdgeInsets contentInsetsOf(
    BuildContext context, {
    required bool extendToCutout,
    required bool paddingCutouts,
    bool avoidBottom = true,
  }) {
    final insets = insetsOf(context);
    return EdgeInsets.only(
      left: paddingCutouts ? insets.left : 0,
      top: extendToCutout ? 0 : insets.top,
      right: paddingCutouts ? insets.right : 0,
      bottom: paddingCutouts && avoidBottom ? insets.bottom : 0,
    );
  }
}
