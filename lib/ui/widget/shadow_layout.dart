/// 阴影布局 - 对应原项目的 ShadowLayout.kt (185行)
///
/// 功能：
/// - 为子组件添加阴影效果
/// - 支持自定义阴影颜色、半径、偏移
/// - 支持矩形/圆形阴影
///
/// Flutter 中使用 Container + BoxDecoration 实现更简洁
library;

import 'package:material_ui/material_ui.dart';

/// 阴影边界常量（对齐原项目 Line 176-182）
class ShadowSide {
  static const int all = 0x1111;
  static const int left = 0x0001;
  static const int top = 0x0010;
  static const int right = 0x0100;
  static const int bottom = 0x1000;
}

/// 阴影形状常量
class ShadowShape {
  static const int rectangle = 0x0001;
  static const int oval = 0x0010;
}

/// 阴影布局（对齐原项目 Line 20-185）
class ShadowLayout extends StatelessWidget {
  /// 子组件
  final Widget child;

  /// 阴影颜色
  final Color shadowColor;

  /// 阴影半径
  final double shadowRadius;

  /// 阴影 X 轴偏移
  final double shadowDx;

  /// 阴影 Y 轴偏移
  final double shadowDy;

  /// 阴影显示的边界
  final int shadowSide;

  /// 阴影形状
  final int shadowShape;

  const ShadowLayout({
    super.key,
    required this.child,
    this.shadowColor = Colors.black,
    this.shadowRadius = 0.0,
    this.shadowDx = 0.0,
    this.shadowDy = 0.0,
    this.shadowSide = ShadowSide.all,
    this.shadowShape = ShadowShape.rectangle,
  });

  @override
  Widget build(BuildContext context) {
    // Flutter 中使用 Container + BoxDecoration 实现阴影
    // 比 Android 的 Canvas.drawShadow 更简洁

    // 根据 shadowSide 计算内边距（对齐原项目 Line 83-124）
    final effect = shadowRadius + 5.0;
    double paddingLeft = 0, paddingTop = 0, paddingRight = 0, paddingBottom = 0;

    if (shadowSide & ShadowSide.left == ShadowSide.left) {
      paddingLeft = effect;
    }
    if (shadowSide & ShadowSide.top == ShadowSide.top) {
      paddingTop = effect;
    }
    if (shadowSide & ShadowSide.right == ShadowSide.right) {
      paddingRight = effect;
    }
    if (shadowSide & ShadowSide.bottom == ShadowSide.bottom) {
      paddingBottom = effect;
    }

    // 应用偏移量（对齐原项目 Line 111-118）
    if (shadowDy != 0.0) {
      paddingBottom += shadowDy;
    }
    if (shadowDx != 0.0) {
      paddingRight += shadowDx;
    }

    return Padding(
      padding: EdgeInsets.only(
        left: paddingLeft,
        top: paddingTop,
        right: paddingRight,
        bottom: paddingBottom,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: shadowColor,
              blurRadius: shadowRadius,
              offset: Offset(shadowDx, shadowDy),
            ),
          ],
          shape: shadowShape == ShadowShape.oval
              ? BoxShape.circle
              : BoxShape.rectangle,
        ),
        child: child,
      ),
    );
  }

  /// 设置阴影颜色（对齐原项目 Line 144-148）
  ShadowLayout copyWith({
    Color? shadowColor,
    double? shadowRadius,
    double? shadowDx,
    double? shadowDy,
    int? shadowSide,
    int? shadowShape,
  }) {
    return ShadowLayout(
      key: key,
      shadowColor: shadowColor ?? this.shadowColor,
      shadowRadius: shadowRadius ?? this.shadowRadius,
      shadowDx: shadowDx ?? this.shadowDx,
      shadowDy: shadowDy ?? this.shadowDy,
      shadowSide: shadowSide ?? this.shadowSide,
      shadowShape: shadowShape ?? this.shadowShape,
      child: child,
    );
  }
}
