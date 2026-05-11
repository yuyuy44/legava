/// 标题栏 - 对应原项目的 TitleBar.kt (274行)
///
/// 功能：
/// - 应用顶部标题栏
/// - 支持导航返回按钮
/// - 支持标题、副标题
/// - 支持菜单操作
/// - 适配状态栏/导航栏
///
/// Flutter 中使用 AppBar 实现
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 标题栏（对齐原项目 Line 30-274）
class AppTitleBar extends StatelessWidget implements PreferredSizeWidget {
  /// 标题
  final String? title;

  /// 副标题
  final String? subtitle;

  /// 是否显示返回按钮
  final bool displayHomeAsUp;

  /// 返回按钮点击回调
  final VoidCallback? onBackPressed;

  /// 菜单项列表
  final List<PopupMenuEntry<String>>? actions;

  /// 菜单项点击回调
  final ValueChanged<String>? onActionSelected;

  /// 是否适配状态栏
  final bool fitStatusBar;

  /// 是否适配导航栏
  final bool fitNavigationBar;

  /// 背景颜色
  final Color? backgroundColor;

  /// 文字颜色
  final Color? textColor;

  const AppTitleBar({
    super.key,
    this.title,
    this.subtitle,
    this.displayHomeAsUp = true,
    this.onBackPressed,
    this.actions,
    this.onActionSelected,
    this.fitStatusBar = true,
    this.fitNavigationBar = false,
    this.backgroundColor,
    this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null)
            Text(title!, style: TextStyle(color: textColor, fontSize: 18)),
          if (subtitle != null)
            Text(
              subtitle!,
              style: TextStyle(
                color: textColor?.withValues(alpha: 0.7),
                fontSize: 14,
              ),
            ),
        ],
      ),
      automaticallyImplyLeading: displayHomeAsUp,
      leading: displayHomeAsUp
          ? IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: onBackPressed ?? () => Navigator.of(context).pop(),
            )
          : null,
      actions: actions != null
          ? [
              PopupMenuButton<String>(
                itemBuilder: (context) => actions!,
                onSelected: onActionSelected,
              ),
            ]
          : null,
      backgroundColor: backgroundColor ?? Theme.of(context).primaryColor,
      elevation: 0.1, // 对齐原项目 Line 243, 252
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: fitStatusBar ? Colors.transparent : null,
        statusBarBrightness: Brightness.light,
        statusBarIconBrightness: Brightness.dark,
      ),
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  /// 设置标题（对齐原项目 Line 201-203）
  AppTitleBar copyWith({
    String? title,
    String? subtitle,
    Color? backgroundColor,
    Color? textColor,
  }) {
    return AppTitleBar(
      key: key,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      displayHomeAsUp: displayHomeAsUp,
      onBackPressed: onBackPressed,
      actions: actions,
      onActionSelected: onActionSelected,
      fitStatusBar: fitStatusBar,
      fitNavigationBar: fitNavigationBar,
      backgroundColor: backgroundColor ?? this.backgroundColor,
      textColor: textColor ?? this.textColor,
    );
  }
}
