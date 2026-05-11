/// 选择操作栏 - 对应原项目的 SelectActionBar.kt (128行)
///
/// 功能：
/// - 批量选择操作栏
/// - 全选/反选按钮
/// - 主操作按钮
/// - 更多菜单
library;

import 'package:flutter/material.dart';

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

  /// 主操作文本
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
    final isClickable = selectCount > 0; // 对齐原项目 Line 103

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).bottomNavigationBarTheme.backgroundColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius:
                Theme.of(context).bottomNavigationBarTheme.elevation ?? 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          // 全选复选框（对齐原项目 Line 82-102）
          Expanded(
            child: CheckboxListTile(
              title: Text(
                selectCount == 0
                    ? '全选'
                    : (selectCount >= allCount
                          ? '取消全选 ($selectCount/$allCount)'
                          : '全选 ($selectCount/$allCount)'),
              ),
              value: selectCount >= allCount && selectCount > 0,
              onChanged: (value) {
                callback.onSelectAll(value ?? false);
              },
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
            ),
          ),

          // 反选按钮（对齐原项目 Line 50）
          IconButton(
            icon: Icon(
              Icons.swap_horiz,
              color: isClickable
                  ? Theme.of(context).textTheme.bodyLarge?.color
                  : Colors.grey,
            ),
            onPressed: isClickable ? callback.onRevertSelection : null,
          ),

          // 主操作按钮（对齐原项目 Line 51）
          ElevatedButton(
            onPressed: isClickable ? callback.onClickSelectBarMainAction : null,
            child: Text(mainActionText),
          ),

          // 更多菜单（对齐原项目 Line 52）
          if (actions != null)
            PopupMenuButton<String>(
              icon: Icon(
                Icons.more_vert,
                color: isClickable
                    ? Theme.of(context).textTheme.bodyLarge?.color
                    : Colors.grey,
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
