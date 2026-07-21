/// 文本输入布局 - 对应原项目的 TextInputLayout.kt (19行)
///
/// 功能：
/// - 包装 TextField，提供浮动标签
/// - 使用主题强调色作为提示文本颜色
library;

import 'package:flutter/material.dart';
import 'package:legava_flutter/helpers/config/theme_config.dart';

/// 文本输入布局（对齐原项目 Line 9-18）
class AppTextInputLayout extends StatelessWidget {
  /// 控制器
  final TextEditingController? controller;

  /// 提示文本
  final String? hintText;

  /// 标签文本
  final String? labelText;

  /// 是否显示密码
  final bool obscureText;

  const AppTextInputLayout({
    super.key,
    this.controller,
    this.hintText,
    this.labelText,
    this.obscureText = false,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: obscureText,
      decoration: InputDecoration(
        hintText: hintText,
        labelText: labelText,
        hintStyle: TextStyle(color: Color(ThemeConfig.getAccentColor())),
        labelStyle: TextStyle(color: Color(ThemeConfig.getAccentColor())),
        border: const OutlineInputBorder(),
      ),
    );
  }
}
