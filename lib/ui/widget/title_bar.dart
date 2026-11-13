/// 标题栏 - 对应原项目的 TitleBar.kt (274行)
///
/// 功能：
/// - 应用顶部标题栏（AppBarLayout + Toolbar）
/// - 支持导航返回按钮
/// - 支持标题、副标题
/// - 支持菜单操作
/// - 适配状态栏/导航栏
/// - 半透明背景时 elevation = 0.1（对齐原项目 Line 240-256）
///
/// 注意：原项目 ToolbarTitle style = 20sp；Flutter 默认 AppBar 标题为 20sp
/// （Material 3 中 titleTextStyle 默认是 onSurface 22sp，需显式覆盖为 20sp 对齐）
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// 标题栏（对齐原项目 Line 30-274）
class AppTitleBar extends StatelessWidget implements PreferredSizeWidget {
  /// 标题
  final String? title;

  /// 副标题
  final String? subtitle;

  /// 是否显示返回按钮（对齐原项目 displayHomeAsUp 默认 true）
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

  /// 背景颜色（对齐原项目 setBackgroundColor: alpha<255 时 elevation=0.1）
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
    final bg = backgroundColor ?? Theme.of(context).primaryColor;
    // 对齐原项目 Line 240-256: alpha < 255 时 elevation = 0.1f
    // 否则取主题的 AppBarTheme.elevation（由 AppConfig.elevation 驱动，
    // 默认 4dp / EInk 模式 0 / 跟界面设置联动）。走主题而不是直接读 AppConfig，
    // 这样单独渲染本组件的测试无需初始化配置，也不会和主题脱节。
    final elevation = bg.a < 1.0
        ? 0.1
        : (Theme.of(context).appBarTheme.elevation ?? 4.0);

    return AppBar(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null)
            // 对齐原项目 ToolbarTitle style: textSize=20sp
            Text(title!, style: TextStyle(color: textColor, fontSize: 20)),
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
      backgroundColor: bg,
      elevation: elevation,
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
