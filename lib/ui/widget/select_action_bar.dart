/// 选择操作栏 - 的 SelectActionBar.kt (128行)
///
/// 功能：
/// - 批量选择操作栏（FrameLayout + bottomBackground + elevation）
/// - 全选/反选按钮
/// - 主操作按钮
/// - 更多菜单
/// - 颜色基于 bottomBackground 亮度（primaryTextColor / disabledColor / accentColor tint）
/// - 底部应用导航栏 padding（applyNavigationBarPadding）
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/color_utils.dart';

/// 选择操作栏回调（Line 120-127）
class SelectActionBarCallback {
  /// 全选/取消全选
  final ValueChanged<bool> onSelectAll;

  /// 反选
  final VoidCallback onRevertSelection;

  /// 主操作按钮点击
  final VoidCallback? onClickSelectBarMainAction;

  SelectActionBarCallback({
    required this.onSelectAll,
    required this.onRevertSelection,
    this.onClickSelectBarMainAction,
  });
}

/// 选择操作栏（Line 26-128）
class SelectActionBar extends StatelessWidget {
  /// 选中数量
  final int selectCount;

  /// 总数量
  final int allCount;

  /// 主操作文本（setMainActionText）
  final String mainActionText;

  /// 菜单项列表
  final List<PopupMenuEntry<String>>? actions;

  /// 菜单项点击回调
  final ValueChanged<String>? onActionSelected;

  /// 回调
  final SelectActionBarCallback callback;

  const SelectActionBar({
    super.key,
    required this.selectCount,
    required this.allCount,
    required this.mainActionText,
    this.actions,
    this.onActionSelected,
    required this.callback,
  });

  @override
  Widget build(BuildContext context) {
    // Line 31-33:
    //   bgIsLight = isColorLight(context.bottomBackground)
    //   primaryTextColor = getPrimaryTextColor(bgIsLight)
    //   disabledColor = getSecondaryDisabledTextColor(bgIsLight)
    final bottomBg = Color(AppConfig.instance.curBottomBackgroundColor);
    final bgIsLight = ColorUtils.isColorLight(bottomBg);
    final primaryTextColor = ColorUtils.getPrimaryTextColor(bgIsLight);
    final disabledColor = ColorUtils.getSecondaryDisabledTextColor(bgIsLight);
    final accentColor = Color(ThemeConfig.getAccentColor());

    // Line 82-104: upCountView
    //
    // 原先取 AppStrings 里硬编码的英文串再手工按 %1$d 替换，
    // 不走 i18n 所以永远显示英文。改为使用 i18n 资源并复用
    // AppI18n.format 做参数替换（支持 %1$s / %1$d 位置参数）。
    final isAllSelected = selectCount > 0 && selectCount >= allCount;
    final String selectAllText = AppI18n.format(
      AppI18n.t(isAllSelected ? 'select_cancel_count' : 'select_all_count'),
      [selectCount, allCount],
    );

    // Line 103: setMenuClickable(selectCount > 0)
    final isClickable = selectCount > 0;

    // 本栏位于 Scaffold.body 的 Column 末尾，Scaffold 不会为 body 内组件
    // 自动避让 iOS Home Indicator；这里把底部安全区并入 padding，
    // 背景随 Container 一起铺到屏幕底，按钮则停在手势区上方。
    final elevation = AppConfig.instance.elevation.toDouble();
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 8 + bottomInset),
      // Line 42: setBackgroundColor(context.bottomBackground)
      // Line 43: elevation = context.elevation (默认 4dp)
      decoration: BoxDecoration(
        color: bottomBg,
        boxShadow: elevation > 0
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.10),
                  blurRadius: elevation * 1.5,
                  offset: Offset(0, -elevation),
                ),
              ]
            : null,
      ),
      child: Row(
        children: [
          // 全选复选框（Line 44-49, 82-102）
          //   cbSelectedAll.setTextColor(primaryTextColor)
          //   TintHelper.setTint(cbSelectedAll, accentColor, !bgIsLight)
          // 使用 Row + Checkbox + Text 而非 CheckboxListTile
          // 避免 ListTile 被 DecoratedBox 背景色遮挡 ink splashes 的警告
          Checkbox(
            value: isAllSelected,
            onChanged: (value) {
              unawaited(HapticFeedback.selectionClick());
              callback.onSelectAll(value ?? false);
            },
            activeColor: accentColor,
            checkColor: bgIsLight ? Colors.black : Colors.white,
          ),
          Expanded(
            child: Text(
              selectAllText,
              style: TextStyle(color: primaryTextColor),
            ),
          ),

          // 反选按钮（Line 50, 106-110）
          //   btnRevertSelection.isEnabled = isClickable
          IconButton(
            icon: Icon(
              Icons.swap_horiz,
              color: isClickable ? primaryTextColor : disabledColor,
            ),
            onPressed: isClickable
                ? () {
                    unawaited(HapticFeedback.selectionClick());
                    callback.onRevertSelection();
                  }
                : null,
          ),

          // 主操作按钮（Line 51, 106-110）
          //   btnSelectActionMain.isEnabled = isClickable
          ElevatedButton(
            onPressed: isClickable ? callback.onClickSelectBarMainAction : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: accentColor,
              foregroundColor: ColorUtils.isColorLight(accentColor)
                  ? Colors.black
                  : Colors.white,
              disabledBackgroundColor: accentColor.withValues(alpha: 0.38),
              disabledForegroundColor:
                  (ColorUtils.isColorLight(accentColor)
                          ? Colors.black
                          : Colors.white)
                      .withValues(alpha: 0.38),
            ),
            child: Text(mainActionText),
          ),

          // 更多菜单（Line 46, 52, 112-117）
          //   ivMenuMore.setColorFilter(isClickable ? primaryTextColor : disabledColor)
          if (actions != null)
            PopupMenuButton<String>(
              icon: Icon(
                Icons.more_vert,
                color: isClickable ? primaryTextColor : disabledColor,
              ),
              enabled: isClickable,
              itemBuilder: (context) => actions!,
              onSelected: onActionSelected,
            ),
        ],
      ),
    );
  }
}
