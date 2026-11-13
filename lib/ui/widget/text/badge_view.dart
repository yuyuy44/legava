/// 徽章视图 - 对应原项目的 BadgeView.kt (237行)
///
/// 功能：
/// - 显示数字徽章
/// - 支持附加到目标视图
/// - 支持自定义颜色和样式
/// - 支持高亮显示
library;

import 'package:material_ui/material_ui.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/utils/color_utils.dart';

/// 徽章视图（对齐原项目 Line 28-236）
class BadgeView extends StatefulWidget {
  /// 徽章计数
  final int count;

  /// 是否隐藏当计数为0时
  final bool hideOnZero;

  /// 背景颜色
  final Color? backgroundColor;

  /// 文本颜色
  final Color? textColor;

  /// 圆角半径
  final double radius;

  /// 内边距
  final EdgeInsets padding;

  /// 最小宽度
  final double minWidth;

  /// 最小高度
  final double minHeight;

  const BadgeView({
    super.key,
    required this.count,
    this.hideOnZero = true,
    this.backgroundColor,
    this.textColor,
    this.radius = 8.0,
    this.padding = const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
    this.minWidth = 16,
    this.minHeight = 16,
  });

  @override
  State<BadgeView> createState() => _BadgeViewState();
}

class _BadgeViewState extends State<BadgeView> {
  @override
  Widget build(BuildContext context) {
    // 如果计数为0且设置了隐藏，则不显示
    if (widget.count == 0 && widget.hideOnZero) {
      return const SizedBox.shrink();
    }

    // 对齐原项目 Line 97: setBackground(radius, context.accentColor)
    final bgColor =
        widget.backgroundColor ?? Color(ThemeConfig.getAccentColor());
    // 对齐原项目 Line 128-134: isColorLight(badgeColor) ? BLACK : WHITE
    final txtColor =
        widget.textColor ??
        (ColorUtils.isColorLight(bgColor) ? Colors.black : Colors.white);

    return Container(
      constraints: BoxConstraints(
        minWidth: widget.minWidth,
        minHeight: widget.minHeight,
      ),
      padding: widget.padding,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(widget.radius),
      ),
      child: Center(
        child: Text(
          widget.count.toString(),
          style: TextStyle(
            color: txtColor,
            fontSize: 11,
            // 对齐原项目 Line 91: //setTypeface(Typeface.DEFAULT_BOLD) 注释掉了
            // 即默认非粗体
          ),
        ),
      ),
    );
  }
}
