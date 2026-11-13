/// 快速滚动状态变化监听器 - 对应原项目的 FastScrollStateChangeListener.kt (14行)
///
/// 功能：
/// - 监听快速滚动的开始和结束
library;

import 'package:material_ui/material_ui.dart';

/// 快速滚动状态变化监听器（对齐原项目 Line 3-14）
abstract class FastScrollStateChangeListener {
  /// 快速滚动开始（对齐原项目 Line 8）
  void onFastScrollStart(ScrollController controller);

  /// 快速滚动结束（对齐原项目 Line 13）
  void onFastScrollStop(ScrollController controller);
}
