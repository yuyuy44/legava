/// 选择操作栏 - 对应原项目的 SelectActionBar.kt (128行)
///
/// 功能：
/// - 批量选择操作栏（FrameLayout + bottomBackground + elevation）
/// - 全选/反选按钮
/// - 主操作按钮
/// - 更多菜单
/// - 颜色基于 bottomBackground 亮度（primaryTextColor / disabledColor / accentColor tint）
/// - 底部应用导航栏 padding（applyNavigationBarPadding）
library;

import 'package:flutter/material.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/helpers/config/theme_config.dart';
import 'package:legado_flutter/res/values/app_strings.dart';
import 'package:legado_flutter/utils/color_utils.dart';

/// 选择操作栏回调（对齐原项目 Line 120-127）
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

/// 选择操作栏（对齐原项目 Line 26-128）
class SelectActionBar extends StatelessWidget {
  /// 选中数量
  final int selectCount;

  /// 总数量
  final int allCount;

  /// 主操作文本（对齐原项目 setMainActionText）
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
    // 对齐原项目 Line 31-33:
    //   bgIsLight = isColorLight(context.bottomBackground)
    //   primaryTextColor = getPrimaryTextColor(bgIsLight)
    //   disabledColor = getSecondaryDisabledTextColor(bgIsLight)
    final bottomBg = Color(AppConfig.instance.isNightTheme
        ? AppConfig.instance.colorBottomBackgroundNight
        : AppConfig.instance.colorBottomBackground);
    final bgIsLight = ColorUtils.isColorLight(bottomBg);
    final primaryTextColor = ColorUtils.getPrimaryTextColor(bgIsLight);
    final disabledColor = ColorUtils.getSecondaryDisabledTextColor(bgIsLight);
    final accentColor = Color(ThemeConfig.getAccentColor());

    // 对齐原项目 Line 82-104: upCountView
    final isAllSelected = selectCount > 0 && selectCount >= allCount;
    final String selectAllText = isAllSelected
        ? AppStrings.selectCancelCount
            .replaceAll('%1\$d', '$selectCount')
            .replaceAll('%2\$d', '$allCount')
        : AppStrings.selectAllCount
            .replaceAll('%1\$d', '$selectCount')
            .replaceAll('%2\$d', '$allCount');

    // 对齐原项目 Line 103: setMenuClickable(selectCount > 0)
    final isClickable = selectCount > 0;

    // 对齐原项目 Line 53: applyNavigationBarPadding
    final mediaQuery = MediaQuery.of(context);

    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        8 + mediaQuery.padding.bottom,
      ),
      // 对齐原项目 Line 42: setBackgroundColor(context.bottomBackground)
      // 对齐原项目 Line 43: elevation = context.elevation (默认 4dp)
      decoration: BoxDecoration(
        color: bottomBg,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 4,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          // 全选复选框（对齐原项目 Line 44-49, 82-102）
          //   cbSelectedAll.setTextColor(primaryTextColor)
          //   TintHelper.setTint(cbSelectedAll, accentColor, !bgIsLight)
          Expanded(
            child: CheckboxListTile(
              title: Text(
                selectAllText,
                style: TextStyle(color: primaryTextColor),
              ),
              value: isAllSelected,
              onChanged: (value) {
                callback.onSelectAll(value ?? false);
              },
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              activeColor: accentColor,
              checkColor: bgIsLight ? Colors.black : Colors.white,
            ),
          ),

          // 反选按钮（对齐原项目 Line 50, 106-110）
          //   btnRevertSelection.isEnabled = isClickable
          IconButton(
            icon: Icon(
              Icons.swap_horiz,
              color: isClickable ? primaryTextColor : disabledColor,
            ),
            onPressed: isClickable ? callback.onRevertSelection : null,
          ),

          // 主操作按钮（对齐原项目 Line 51, 106-110）
          //   btnSelectActionMain.isEnabled = isClickable
          ElevatedButton(
            onPressed: isClickable ? callback.onClickSelectBarMainAction : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: accentColor,
              foregroundColor: ColorUtils.isColorLight(accentColor)
                  ? Colors.black
                  : Colors.white,
              disabledBackgroundColor: accentColor.withValues(alpha: 0.38),
              disabledForegroundColor: (ColorUtils.isColorLight(accentColor)
                      ? Colors.black
                      : Colors.white)
                  .withValues(alpha: 0.38),
            ),
            child: Text(mainActionText),
          ),

          // 更多菜单（对齐原项目 Line 46, 52, 112-117）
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
