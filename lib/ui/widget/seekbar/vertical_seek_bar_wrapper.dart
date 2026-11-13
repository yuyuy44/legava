/// 垂直 SeekBar 包装器 - 对应原项目的 VerticalSeekBarWrapper.kt (185行)
///
/// 功能：
/// - 包装 VerticalSeekBar
/// - 处理尺寸测量和布局
/// - 应用旋转动画
///
/// Flutter 中直接使用 VerticalSeekBar，无需额外包装器
library;

import 'package:material_ui/material_ui.dart';

import 'vertical_seek_bar.dart';

/// 垂直 SeekBar 包装器（对齐原项目 Line 14-184）
///
/// 注意：Flutter 中 RotatedBox 已处理旋转逻辑，无需额外包装器
/// 此类仅作为兼容层提供，实际使用时可直接使用 VerticalSeekBar
class VerticalSeekBarWrapper extends StatelessWidget {
  /// 子组件（必须是 VerticalSeekBar）
  final VerticalSeekBar child;

  const VerticalSeekBarWrapper({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    // Flutter 中直接返回子组件，RotatedBox 已在 VerticalSeekBar 中处理
    return child;
  }
}
