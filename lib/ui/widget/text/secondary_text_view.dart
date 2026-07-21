/// 次要文本视图 - 对应原项目的 SecondaryTextView.kt (19行)
///
/// 功能：
/// - 使用主题次要文本颜色（context.secondaryTextColor）
/// - 原项目 secondaryTextColor = getSecondaryTextColor(isDarkTheme)
///   其中 isDarkTheme = isColorLight(primaryColor)
library;

import 'package:flutter/material.dart';
import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/utils/color_utils.dart';

/// 次要文本视图（对齐原项目 Line 12-18）
class SecondaryTextView extends StatelessWidget {
  /// 文本内容
  final String text;

  /// 文本样式
  final TextStyle? style;

  const SecondaryTextView({super.key, required this.text, this.style});

  @override
  Widget build(BuildContext context) {
    // 对齐原项目: setTextColor(context.secondaryTextColor)
    // secondaryTextColor = getSecondaryTextColor(isDarkTheme)
    // isDarkTheme = isColorLight(primaryColor)
    final primaryColor = Color(AppConfig.instance.isNightTheme
        ? AppConfig.instance.colorPrimaryNight
        : AppConfig.instance.colorPrimary);
    final isBackgroundLight = ColorUtils.isColorLight(primaryColor);
    final textColor = ColorUtils.getSecondaryTextColor(isBackgroundLight);

    return Text(
      text,
      style: style?.copyWith(color: textColor) ??
          TextStyle(color: textColor),
    );
  }
}
