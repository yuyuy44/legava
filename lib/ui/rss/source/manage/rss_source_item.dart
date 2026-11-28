/// 订阅源列表项 - 对齐书源管理页 BookSourceItem 的模板
///
/// 拖拽与多选的区域分离（与书源页完全一致）：
/// - 非多选：左侧 56dp dragHandle 长按触发拖拽排序；其余区域长按进入多选、
///   点击跳编辑；
/// - 多选：左侧换成 CheckBox；其余区域点击切换选中。
///
/// IntrinsicHeight + Row(crossAxisAlignment: stretch) 是关键：Sliver 的垂直
/// 约束是 unbounded，没有明确高度时 stretch 会让整个列表卡死。InkWell 只
/// 包裹「其余区域」，不与 dragHandle/CheckBox 争抢手势。
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/data/entities/rss_source.dart';
import 'package:legava/ui/widget/recycler/drag_select_touch_helper.dart';

class RssSourceItem extends StatelessWidget {
  const RssSourceItem({
    super.key,
    required this.source,
    required this.index,
    this.isSelected = false,
    this.isDragEnabled = false,
    this.isMultiSelectMode = false,
    this.onEnabledChanged,
    this.onSelectionChanged,
    this.onTap,
    this.onLongPress,
    this.onEdit,
    this.onMenuSelected,
  });

  final RssSource source;
  final int index;
  final bool isSelected;
  final bool isDragEnabled;
  final bool isMultiSelectMode;
  final ValueChanged<bool>? onEnabledChanged;
  final ValueChanged<bool>? onSelectionChanged;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onEdit;

  /// 更多菜单选中项：top / bottom / del
  final ValueChanged<String>? onMenuSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return RepaintBoundary(
      child: Material(
        color: isSelected
            ? theme.colorScheme.primaryContainer
            : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 左侧区域：多选时 CheckBox，否则可拖拽时 dragHandle
              if (isMultiSelectMode)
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
                // 与书源页一致：手柄按下即拖，加宽到 64dp / 图标 28px
                ReorderDragHandle(
                  index: index,
                  enabled: isDragEnabled,
                  child: Container(
                    width: 64,
                    alignment: Alignment.center,
                    color: theme.colorScheme.surfaceContainerHighest.withValues(
                      alpha: 0.6,
                    ),
                    child: Icon(
                      Icons.drag_handle,
                      size: 28,
                      color: theme.colorScheme.outline,
                    ),
                  ),
                ),
              // 其余区域：点击/长按水波纹，不与左侧手柄冲突
              Expanded(
                child: InkWell(
                  onTap: onTap,
                  onLongPress: onLongPress,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                source.getDisplayNameGroup(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyLarge,
                              ),
                              if (source.loginUrl != null &&
                                  source.loginUrl!.isNotEmpty)
                                Text(
                                  'login'.getString(context),
                                  maxLines: 1,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Transform.scale(
                          scale: 0.75,
                          child: Switch(
                            value: source.enabled,
                            onChanged: onEnabledChanged,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.edit, size: 20),
                          tooltip: 'edit'.getString(context),
                          onPressed: onEdit,
                        ),
                        PopupMenuButton<String>(
                          icon: const Icon(Icons.more_vert, size: 20),
                          tooltip: 'label_more'.getString(context),
                          padding: EdgeInsets.zero,
                          onSelected: (value) => onMenuSelected?.call(value),
                          itemBuilder: (context) => [
                            PopupMenuItem(
                              value: 'top',
                              child: Text('to_top'.getString(context)),
                            ),
                            PopupMenuItem(
                              value: 'bottom',
                              child: Text('to_bottom'.getString(context)),
                            ),
                            PopupMenuItem(
                              value: 'del',
                              child: Text('delete'.getString(context)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
