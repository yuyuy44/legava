/// 弹出动作菜单 - 对应原项目的 PopupAction.kt (69行)
///
/// 功能：
/// - 显示弹出式动作菜单
/// - 使用 RecyclerView 展示选项列表
/// - 支持点击回调
library;

import 'package:flutter/material.dart';

/// 选择项模型（对齐原项目 `SelectItem<String>`）
class SelectItem<T> {
  /// 标题
  final String title;

  /// 值
  final T value;

  const SelectItem({required this.title, required this.value});
}

/// 弹出动作菜单（对齐原项目 Line 13-69）
class PopupAction {
  /// 上下文
  final BuildContext context;

  /// 动作点击回调
  final ValueChanged<String>? onActionClick;

  /// 选项列表
  final List<SelectItem<String>> items;

  PopupAction({required this.context, this.onActionClick, required this.items});

  /// 显示弹出菜单（对齐原项目 show 逻辑）
  void show({required Offset position}) {
    showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        position.dx,
        position.dy,
        position.dx + 1,
        position.dy + 1,
      ),
      items: items
          .map(
            (item) => PopupMenuItem<String>(
              value: item.value,
              child: Text(item.title),
              onTap: () {
                onActionClick?.call(item.value);
              },
            ),
          )
          .toList(),
    );
  }
}
