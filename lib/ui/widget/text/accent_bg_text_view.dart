/// 强调色背景文本视图 - 对应原项目的 AccentBgTextView.kt (53行)
///
/// 功能：
/// - 使用主题强调色作为背景
/// - 自动调整文本颜色（黑/白）以确保可读性
/// - 按下时背景变暗（对齐原项目 Selector.setPressedBgColor(darkenColor)）
/// - 支持自定义圆角
library;

import 'package:material_ui/material_ui.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/utils/color_utils.dart';

/// 强调色背景文本视图（对齐原项目 Line 14-52）
class AccentBgTextView extends StatefulWidget {
  /// 文本内容
  final String text;

  /// 圆角半径（对齐原项目 radius，默认 0）
  final double radius;

  /// 文本样式（原项目作为 TextView，可由外部 XML 设置 textSize/textColor 等）
  final TextStyle? style;

  /// 内边距（原项目作为 TextView 不设置内边距，由外部 XML 控制；
  /// Flutter 中为方便使用默认给出 Material 推荐值，可传 EdgeInsets.zero 关闭）
  final EdgeInsetsGeometry padding;

  /// 点击回调（对应原项目 setOnClickListener）
  final VoidCallback? onTap;

  const AccentBgTextView({
    super.key,
    required this.text,
    this.radius = 0.0,
    this.style,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    this.onTap,
  });

  @override
  State<AccentBgTextView> createState() => _AccentBgTextViewState();
}

class _AccentBgTextViewState extends State<AccentBgTextView> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    // 对齐原项目 Line 36-38: ThemeStore.accentColor(context)
    final accentColor = Color(ThemeConfig.getAccentColor());

    // 对齐原项目 Line 39-43: Selector 默认=accentColor，按下=darkenColor(accentColor)
    final bgColor = _isPressed
        ? ColorUtils.darkenColor(accentColor)
        : accentColor;

    // 对齐原项目 Line 44-50: isColorLight(accentColor) ? BLACK : WHITE
    final textColor = ColorUtils.isColorLight(accentColor)
        ? Colors.black
        : Colors.white;

    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) {
        setState(() => _isPressed = false);
        widget.onTap?.call();
      },
      onTapCancel: () => setState(() => _isPressed = false),
      child: Container(
        padding: widget.padding,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(widget.radius),
        ),
        child: Text(
          widget.text,
          style:
              widget.style?.copyWith(color: textColor) ??
              TextStyle(color: textColor),
        ),
      ),
    );
  }
}
