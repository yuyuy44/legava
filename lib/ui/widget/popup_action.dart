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

/// 带选择框的弹出菜单项（选择框在文本右侧，使用主题强调色）
///
/// 对应原项目 Menu item checkable="true" 的行为，
/// 原项目选择框颜色为 accentColor（默认 #AD1457）。
/// Flutter 中选择框放置在文本之后（右侧），并使用 colorScheme.primary 作为强调色。
class AccentCheckedPopupMenuItem<T> extends PopupMenuItem<T> {
  /// 是否选中
  final bool checked;

  /// 菜单文本
  final String label;

  AccentCheckedPopupMenuItem({
    super.key,
    required T super.value,
    required this.checked,
    required this.label,
    super.onTap,
  }) : super(
          child: Builder(
            builder: (context) {
              final accentColor = Theme.of(context).colorScheme.primary;
              return Row(
                children: [
                  Expanded(child: Text(label)),
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: Checkbox(
                      value: checked,
                      onChanged: null,
                      activeColor: accentColor,
                      checkColor: Colors.white,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              );
            },
          ),
        );
}
