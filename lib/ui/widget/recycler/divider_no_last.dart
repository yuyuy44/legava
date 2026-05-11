/// 无最后分割线装饰器 - 对应原项目的 DividerNoLast.kt (170行)
///
/// 功能：
/// - RecyclerView 的分割线装饰
/// - 不绘制最后一条分割线
/// - 支持水平和垂直方向
library;

import 'package:flutter/material.dart';

/// 分割线方向枚举（对齐原项目 Line 22-25）
enum DividerOrientation {
  /// 水平方向
  horizontal,

  /// 垂直方向
  vertical,
}

/// 无最后分割线装饰器（对齐原项目 Line 19-170）
class DividerNoLast extends Decoration {
  /// 分割线颜色
  final Color color;

  /// 分割线厚度
  final double thickness;

  /// 分割线方向
  final DividerOrientation orientation;

  /// 左右/上下边距
  final EdgeInsets insets;

  const DividerNoLast({
    this.color = const Color(0xFFE0E0E0),
    this.thickness = 1.0,
    this.orientation = DividerOrientation.vertical,
    this.insets = const EdgeInsets.symmetric(horizontal: 16.0),
  });

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) {
    return _DividerNoLastPainter(this);
  }
}

class _DividerNoLastPainter extends BoxPainter {
  final DividerNoLast decoration;

  _DividerNoLastPainter(this.decoration);

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final paint = Paint()
      ..color = decoration.color
      ..strokeWidth = decoration.thickness;

    final size = configuration.size;
    if (size == null) return;

    // TODO: 需要在 ListView.builder 中判断是否为最后一项
    // Flutter 中通过 itemBuilder 的 index 参数判断
    // 这里提供基础绘制逻辑，实际使用时需要在 Widget 层面控制

    if (decoration.orientation == DividerOrientation.vertical) {
      // 垂直分割线（对齐原项目 Line 90-118）
      final left = decoration.insets.left;
      final right = size.width - decoration.insets.right;
      final y = offset.dy + size.height;

      canvas.drawLine(Offset(left, y), Offset(right, y), paint);
    } else {
      // 水平分割线（对齐原项目 Line 120-145）
      final top = decoration.insets.top;
      final bottom = size.height - decoration.insets.bottom;
      final x = offset.dx + size.width;

      canvas.drawLine(Offset(x, top), Offset(x, bottom), paint);
    }
  }
}

/// 使用示例：在 ListView.builder 中控制不绘制最后一条分割线
///
/// ```dart
/// ListView.builder(
///   itemCount: items.length,
///   itemBuilder: (context, index) {
///     return Column(
///       children: [
///         ListTile(title: Text(items[index])),
///         if (index < items.length - 1) // 不是最后一项才显示分割线
///           Divider(height: 1, thickness: 1),
///       ],
///     );
///   },
/// )
/// ```
