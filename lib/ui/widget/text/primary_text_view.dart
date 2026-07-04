/// 主要文本视图 - 对应原项目的 PrimaryTextView.kt (19行)
///
/// 功能：
/// - 使用主题主要文本颜色（ThemeStore.textColorPrimary(context)）
/// - 原项目 textColorPrimary 由 primaryColor 解析（android.R.attr.textColorPrimary），
///   但通常等价于 getPrimaryTextColor(isDarkTheme)，其中 isDarkTheme = isColorLight(primaryColor)
library;

import 'package:flutter/material.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/utils/color_utils.dart';

/// 主要文本视图（对齐原项目 Line 12-18）
class PrimaryTextView extends StatelessWidget {
  /// 文本内容
  final String text;

  /// 文本样式
  final TextStyle? style;

  const PrimaryTextView({super.key, required this.text, this.style});

  @override
  Widget build(BuildContext context) {
    // 对齐原项目: setTextColor(ThemeStore.textColorPrimary(context))
    // textColorPrimary 默认解析自 android.R.attr.textColorPrimary，等价于
    // getPrimaryTextColor(isDarkTheme) 其中 isDarkTheme = isColorLight(primaryColor)
    final primaryColor = Color(AppConfig.instance.isNightTheme
        ? AppConfig.instance.colorPrimaryNight
        : AppConfig.instance.colorPrimary);
    final isBackgroundLight = ColorUtils.isColorLight(primaryColor);
    final textColor = ColorUtils.getPrimaryTextColor(isBackgroundLight);

    return Text(
      text,
      style: style?.copyWith(color: textColor) ??
          TextStyle(color: textColor),
    );
  }
}
