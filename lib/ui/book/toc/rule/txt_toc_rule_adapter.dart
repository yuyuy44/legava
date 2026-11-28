import 'package:material_ui/material_ui.dart';
import 'package:legava/data/entities/txt_toc_rule.dart';
import 'package:legava/ui/widget/recycler/drag_select_touch_helper.dart';

/// TXT 目录规则列表项 - 对应原 Android 项目的 TxtTocRuleAdapter.kt
///
/// 拖拽与多选的区域分离设计（对齐 book_source_adapter.dart）：
///
/// 非多选模式：
/// - dragHandle 区域（文字前方矩形，56dp 宽，高度撑满 item）→ 长按触发拖拽排序
/// - 其余区域（规则名 + 右侧控件）→ 长按进入多选模式，点击编辑
///
/// 多选模式（长按进入后）：
/// - CheckBox 区域（替代 dragHandle 位置）→ 点击切换选中状态
/// - 其余区域 → 点击切换选中状态
///
/// 关键实现：
/// - IntrinsicHeight 包裹 Row，给 Sliver 中的 Row 提供明确高度约束，
///   使 CrossAxisAlignment.stretch 能正常工作（避免 unbounded 高度导致卡死）
/// - InkWell 只包裹"其余区域"，不覆盖 dragHandle/CheckBox 区域，避免手势冲突
class TxtTocRuleAdapter extends StatelessWidget {
  final TxtTocRule rule;
  final bool isSelected;
  final bool isDragEnabled;
  // 是否处于多选模式：true 时显示 CheckBox（替代 dragHandle），对齐原项目
  // "长按进入多选模式再显示多选框"的设计
  final bool isSelectionMode;
  // item 在 SliverReorderableList 中的索引，供 dragHandle 区域的
  // ReorderableDelayedDragStartListener 使用（仅 useExternalDragHandle=true 时使用）
  final int index;
  final ValueChanged<bool>? onEnabledChanged;
  final ValueChanged<bool>? onSelectionChanged; // CheckBox 选中变化回调
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onMoreActions;

  const TxtTocRuleAdapter({
    super.key,
    required this.rule,
    this.isSelected = false,
    this.isDragEnabled = true,
    this.isSelectionMode = false,
    this.index = -1,
    this.onEnabledChanged,
    this.onSelectionChanged,
    this.onTap,
    this.onLongPress,
    this.onMoreActions,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Material 提供整个 item 的背景色（含 dragHandle/CheckBox 区域）
    return Material(
      color: isSelected ? theme.colorScheme.primaryContainer : null,
      // IntrinsicHeight 给 Row 提供明确的高度约束，
      // 使 CrossAxisAlignment.stretch 能在 Sliver 中正常工作
      // （Sliver 的垂直约束是 unbounded 的，stretch 无 IntrinsicHeight 会卡死）
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 左侧区域（文字前方的矩形，高度撑满 item）：
            // - 多选模式：显示 CheckBox（点击切换选中）
            // - 非多选模式 + 可拖拽：显示 dragHandle（长按触发拖拽排序）
            if (isSelectionMode)
              Container(
                width: 56,
                alignment: Alignment.center,
                child: Checkbox(
                  value: isSelected,
                  onChanged: (value) =>
                      onSelectionChanged?.call(value ?? false),
                ),
              )
            else if (isDragEnabled)
              ReorderDragHandle(
                index: index,
                enabled: isDragEnabled,
                child: Container(
                  width: 56,
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.drag_handle,
                    size: 24,
                    color: theme.colorScheme.outline,
                  ),
                ),
              ),
            // 其余区域：InkWell 只包裹此部分，提供点击/长按水波纹
            Expanded(
              child: InkWell(
                onTap: onTap,
                onLongPress: onLongPress,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 8.0,
                  ),
                  child: Row(
                    children: [
                      // 规则名 + 示例（对应原项目 cb_source 的文字部分）
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              rule.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyLarge,
                            ),
                            if (rule.example?.isNotEmpty ?? false)
                              Text(
                                rule.example!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                      // 启用状态开关（对应原项目 swt_enabled）
                      Switch(value: rule.enable, onChanged: onEnabledChanged),
                      // 更多操作（对应原项目 iv_menu_more）
                      IconButton(
                        icon: const Icon(Icons.more_vert),
                        onPressed: onMoreActions,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
