/// 描边文本视图 - 对应原项目的 StrokeTextView.kt (3.9KB)
///
/// 功能：
/// - 显示带边框的文本
/// - 支持自定义边框宽度、颜色和圆角
/// - 支持选中/禁用状态的颜色变化
library;

import 'package:material_ui/material_ui.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/utils/color_utils.dart';

/// 描边文本视图（对齐原项目 Line 14-120）
class StrokeTextView extends StatefulWidget {
  /// 文本内容
  final String text;

  /// 边框宽度
  final double strokeWidth;

  /// 边框颜色
  final Color? strokeColor;

  /// 文本颜色
  final Color? textColor;

  /// 圆角半径
  final double radius;

  /// 是否使用底部背景色
  final bool isBottomBackground;

  /// 文本样式
  final TextStyle? style;

  /// 是否选中
  final bool isSelected;

  /// 是否禁用
  final bool isDisabled;

  const StrokeTextView({
    super.key,
    required this.text,
    this.strokeWidth = 1.0,
    this.strokeColor,
    this.textColor,
    this.radius = 1.0,
    this.isBottomBackground = false,
    this.style,
    this.isSelected = false,
    this.isDisabled = false,
  });

  @override
  State<StrokeTextView> createState() => _StrokeTextViewState();
}

class _StrokeTextViewState extends State<StrokeTextView> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    // 计算边框颜色
    final borderColor = _getBorderColor(context);

    // 计算文本颜色
    final textColor = _getTextColor(context);

    return GestureDetector(
      onTapDown: (_) {
        setState(() {
          _isPressed = true;
        });
      },
      onTapUp: (_) {
        setState(() {
          _isPressed = false;
        });
      },
      onTapCancel: () {
        setState(() {
          _isPressed = false;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          border: Border.all(color: borderColor, width: widget.strokeWidth),
          borderRadius: BorderRadius.circular(widget.radius),
          // 按下时显示半透明背景（对齐原项目 Line 42, 60, 77）
          color: _isPressed
              ? Colors.black.withValues(alpha: 0x30 / 0xFF)
              : Colors.transparent,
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

  /// 获取边框颜色（对齐原项目 Line 34-87）
  ///
  /// 三种分支：
  /// - isBottomBackground: 使用 getPrimaryTextColor(isColorLight(bottomBackground))
  /// - 默认: 使用 textColorSecondary（对应 ThemeStore.textColorSecondary）
  /// - 禁用: md_grey_500
  /// - 选中: accentColor
  Color _getBorderColor(BuildContext context) {
    if (widget.isDisabled) {
      // 禁用状态：md_grey_500
      return widget.strokeColor ?? Colors.grey.shade500;
    }

    if (widget.isSelected) {
      // 选中状态：accentColor
      return widget.strokeColor ?? Color(ThemeConfig.getAccentColor());
    }

    // 默认状态
    if (widget.isBottomBackground) {
      // 对齐原项目 Line 52-61: getPrimaryTextColor(isColorLight(bottomBackground))
      final bottomBg = Color(
        AppConfig.instance.isNightTheme
            ? AppConfig.instance.colorBottomBackgroundNight
            : AppConfig.instance.colorBottomBackground,
      );
      return widget.strokeColor ??
          ColorUtils.getPrimaryTextColor(ColorUtils.isColorLight(bottomBg));
    }

    // 对齐原项目 Line 70-86: ThemeStore.textColorSecondary(context)
    // Flutter 中 hintColor 对应 android.R.attr.textColorSecondary
    return widget.strokeColor ?? Theme.of(context).hintColor;
  }

  /// 获取文本颜色（对齐原项目 Line 44-84）
  Color _getTextColor(BuildContext context) {
    if (widget.isDisabled) {
      // 禁用状态：md_grey_500
      return widget.textColor ?? Colors.grey.shade500;
    }

    if (widget.isSelected) {
      // 选中状态：accentColor
      return widget.textColor ?? Color(ThemeConfig.getAccentColor());
    }

    // 默认状态
    if (widget.isBottomBackground) {
      // 对齐原项目 Line 62-68: getPrimaryTextColor(isColorLight(bottomBackground))
      final bottomBg = Color(
        AppConfig.instance.isNightTheme
            ? AppConfig.instance.colorBottomBackgroundNight
            : AppConfig.instance.colorBottomBackground,
      );
      return widget.textColor ??
          ColorUtils.getPrimaryTextColor(ColorUtils.isColorLight(bottomBg));
    }

    // 对齐原项目 Line 79-85: ThemeStore.textColorSecondary(context)
    return widget.textColor ?? Theme.of(context).hintColor;
  }
}
