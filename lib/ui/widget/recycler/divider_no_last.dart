/// 无最后分割线装饰器 - 对应原项目的 DividerNoLast.kt (170行)
///
/// 功能：
/// - ListView/GridView 的分割线装饰
/// - 不绘制最后一条分割线
/// - 支持水平和垂直方向
///
/// 使用方式：
/// ```dart
/// ListView.separated(
///   itemCount: items.length,
///   separatorBuilder: (context, index) {
///     // 不是最后一项才显示分割线
///     return index < items.length - 1
///         ? const Divider(height: 1, thickness: 1)
///         : const SizedBox.shrink();
///   },
///   itemBuilder: (context, index) => ListTile(title: Text(items[index])),
/// )
/// ```
library;

import 'package:material_ui/material_ui.dart';

/// 分割线方向枚举（对齐原项目 Line 22-25）
enum DividerOrientation {
  /// 水平方向
  horizontal,

  /// 垂直方向
  vertical,
}

/// 无最后分割线辅助函数
///
/// 在 ListView.separated 或 GridView.count 中使用
///
/// [index] 当前索引
/// [itemCount] 总项数
/// [divider] 分割线 Widget
///
/// 返回：如果不是最后一项则返回 divider，否则返回 SizedBox.shrink()
Widget noLastDivider({
  required int index,
  required int itemCount,
  Widget divider = const Divider(height: 1, thickness: 1),
}) {
  return index < itemCount - 1 ? divider : const SizedBox.shrink();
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
    // 对齐原项目 ic_divider.xml: color=bg_divider_line(#8fe0e0e0)
    this.color = const Color(0x8FE0E0E0),
    this.thickness = 1.0,
    this.orientation = DividerOrientation.vertical,
    // 对齐原项目: drawable 全宽绘制，无额外 insets
    this.insets = EdgeInsets.zero,
  });

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) {
    return _DividerNoLastPainter(this);
  }
}

class _DividerNoLastPainter extends BoxPainter {
  final DividerNoLast decoration;

  /// 缓存 Paint 避免每条目分配（对应原项目 Drawable 复用）
  final Paint _paint;

  _DividerNoLastPainter(this.decoration)
    : _paint = Paint()
        ..color = decoration.color
        ..strokeWidth = decoration.thickness;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size;
    if (size == null) return;

    // 注意：Flutter 的 Decoration API 无法判断是否为最后一项
    // 建议使用 noLastDivider() 辅助函数在 Widget 层面控制
    // 或使用 ListView.separated 的 separatorBuilder

    if (decoration.orientation == DividerOrientation.vertical) {
      // 垂直分割线（对齐原项目 Line 90-118）
      final left = decoration.insets.left;
      final right = size.width - decoration.insets.right;
      final y = offset.dy + size.height;

      canvas.drawLine(Offset(left, y), Offset(right, y), _paint);
    } else {
      // 水平分割线（对齐原项目 Line 120-145）
      final top = decoration.insets.top;
      final bottom = size.height - decoration.insets.bottom;
      final x = offset.dx + size.width;

      canvas.drawLine(Offset(x, top), Offset(x, bottom), _paint);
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
