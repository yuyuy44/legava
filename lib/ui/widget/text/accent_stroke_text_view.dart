/// 强调色描边文本视图 - 对应原项目的 AccentStrokeTextView.kt (60行)
///
/// 功能：
/// - 使用主题强调色作为描边和文本颜色
/// - 禁用状态使用 md_light_disabled/md_dark_disabled/disabled 颜色
/// - 按下时背景半透明（transparent30 = #30000000）
/// - 支持底部背景模式（根据 bottomBackground 亮度选择禁用色）
library;

import 'package:material_ui/material_ui.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/utils/color_utils.dart';

/// 强调色描边文本视图（对齐原项目 Line 14-58）
class AccentStrokeTextView extends StatefulWidget {
  /// 文本内容
  final String text;

  /// 圆角半径（对齐原项目 Line 17: 3.dpToPx()）
  final double radius;

  /// 是否处于底部背景模式（对齐原项目 Line 18: isBottomBackground）
  final bool isBottomBackground;

  /// 是否启用（对齐原项目 Selector 的 disabled 状态）
  final bool enabled;

  /// 文本样式
  final TextStyle? style;

  /// 内边距（原项目作为 TextView 不设置内边距，由外部 XML 控制；
  /// Flutter 中为方便使用默认给出 Material 推荐值，可传 EdgeInsets.zero 关闭）
  final EdgeInsetsGeometry padding;

  const AccentStrokeTextView({
    super.key,
    required this.text,
    this.radius = 3.0,
    this.isBottomBackground = false,
    this.enabled = true,
    this.style,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
  });

  @override
  State<AccentStrokeTextView> createState() => _AccentStrokeTextViewState();
}

class _AccentStrokeTextViewState extends State<AccentStrokeTextView> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    // 对齐原项目 Line 30: isLight = isColorLight(context.bottomBackground)
    final bottomBg = Color(
      AppConfig.instance.isNightTheme
          ? AppConfig.instance.colorBottomBackgroundNight
          : AppConfig.instance.colorBottomBackground,
    );
    final isLight = ColorUtils.isColorLight(bottomBg);

    // 对齐原项目 Line 31-39:
    //   isBottomBackground
    //     ? (isLight ? md_light_disabled(#61000000) : md_dark_disabled(#4DFFFFFF))
    //     : disabled(#61000000)
    final disableColor = widget.isBottomBackground
        ? (isLight
              ? const Color(0x61000000) // md_light_disabled
              : const Color(0x4DFFFFFF)) // md_dark_disabled
        : const Color(0x61000000); // disabled = md_light_disabled

    // 对齐原项目 Line 40-44: accentColor = ThemeStore.accentColor(context)
    final accentColor = Color(ThemeConfig.getAccentColor());

    // 对齐原项目 Line 45-51:
    //   默认描边=accentColor，禁用描边=disableColor，按下背景=transparent30
    final strokeColor = widget.enabled ? accentColor : disableColor;
    final bgColor = _isPressed
        ? const Color(0x30000000) // transparent30
        : Colors.transparent;

    // 对齐原项目 Line 52-57: 默认文本=accentColor，禁用文本=disableColor
    final textColor = widget.enabled ? accentColor : disableColor;

    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      child: Container(
        padding: widget.padding,
        decoration: BoxDecoration(
          border: Border.all(color: strokeColor),
          borderRadius: BorderRadius.circular(widget.radius),
          color: bgColor,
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
