import 'package:flutter/material.dart';
import 'package:legava_flutter/data/entities/book_source_part.dart';
import 'package:legava_flutter/models/debug.dart';
import 'package:legava_flutter/utils/app_i18n.dart';

/// 书源列表项 - 对应原 Android 项目的 BookSourceAdapter.kt
class BookSourceItem extends StatelessWidget {
  final BookSourcePart source;
  final bool isSelected;
  final bool showSourceHost;
  final bool isHeader; // 是否为分组头部项（对应原项目 Line 300-305）
  final bool isDragEnabled; // 是否可拖拽（仅在手动排序模式下）
  // item 在 SliverReorderableList 中的索引，用于在 dragHandle 区域嵌入
  // ReorderableDelayedDragStartListener（仅 useExternalDragHandle=true 时使用）
  final int index;
  final ValueChanged<bool>? onEnabledChanged;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onEdit;
  final VoidCallback? onMoreActions;

  const BookSourceItem({
    super.key,
    required this.source,
    this.isSelected = false,
    this.showSourceHost = false,
    this.isHeader = false,
    this.isDragEnabled = false,
    this.index = -1,
    this.onEnabledChanged,
    this.onTap,
    this.onLongPress,
    this.onEdit,
    this.onMoreActions,
  });

  @override
  Widget build(BuildContext context) {
    // 获取校验状态消息（对应原项目 Line 228-245）
    final debugMessage = Debug.debugMessageMap[source.bookSourceUrl] ?? '';
    final isChecking = Debug.isChecking;
    final hasFinalMessage = _containsFinalMessage(debugMessage);
    final showDebugMessage = debugMessage.isNotEmpty;
    final showProgressBar =
        !hasFinalMessage && debugMessage.isEmpty && isChecking;
    final theme = Theme.of(context);

    // 使用 Material + InkWell 替代 ColoredBox（对应原项目 MaterialCardView 背景 + 点击/长按事件）
    // 修复：
    // 1. ColoredBox 背景会隐藏 Switch/IconButton 的 ink splashes（同 P2 ListTile 警告）
    // 2. onTap/onLongPress 之前为死代码，未连接到任何手势识别器
    // 3. 拖拽时 Switch 的 HorizontalDragGestureRecognizer 可能与
    //    ReorderableDelayedDragStartListener 竞争手势竞技场导致卡死
    //    使用 InkWell 统一手势入口，避免 Switch 拦截拖拽事件
    //
    // **useExternalDragHandle 模式（区域分离设计）**：
    // 当 isDragEnabled=true 时，dragHandle 图标区域嵌入 ReorderableDelayedDragStartListener，
    // 长按 dragHandle 触发排序。长按 item 主体（非 dragHandle 区域）触发 onLongPress
    // 进入多选模式。两者区域分离，避免手势竞技场冲突。
    // 当 isDragEnabled=false 时，无 dragHandle 图标，长按 item 主体触发 onLongPress 进入多选模式。
    // 对齐原项目 ItemTouchHelper + DragSelectTouchHelper 协作：
    //   - 原项目 ItemTouchHelper.isLongPressDragEnabled() 控制是否启用长按拖拽
    //   - 选择通过 checkbox（Flutter 改用长按 item 主体替代，因无 checkbox UI）
    //   - 排序通过长按 dragHandle（Flutter 改用 listener 局部包裹）
    return Material(
      color: isSelected
          ? theme.colorScheme.primaryContainer
          : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 主机名显示（作为独立行，对应原项目 Line 247-254）
            if (showSourceHost && isHeader)
              Padding(
                padding: const EdgeInsets.only(top: 8.0, bottom: 8.0, left: 16.0),
                child: Text(
                  _getSourceHost(source.bookSourceUrl),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            // 主要内容行
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 8.0,
              ),
              child: Row(
                children: [
                  // 拖拽手柄图标（对应原项目 ItemTouchHelper 长按拖拽）
                  // 仅在手动排序模式下显示。
                  // 嵌入 ReorderableDelayedDragStartListener 实现"长按 dragHandle 触发排序"，
                  // 与"长按 item 主体触发 onLongPress 进入多选模式"区域分离。
                  // 对齐原项目 ItemTouchHelper + DragSelectTouchHelper 协作设计：
                  //   - 原项目 ItemTouchHelper 通过 isLongPressDragEnabled() 控制是否启用长按拖拽
                  //   - 选择通过 checkbox（Flutter 改用长按 item 主体替代）
                  //   - 排序通过长按 dragHandle（Flutter 改用 listener 局部包裹）
                  if (isDragEnabled)
                    ReorderableDelayedDragStartListener(
                      index: index,
                      enabled: isDragEnabled,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: Icon(
                          Icons.drag_handle,
                          size: 20,
                          color: theme.colorScheme.outline,
                        ),
                      ),
                    ),
                  // 书源名称和分组（对应原项目 cb_book_source）
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          source.getDisPlayNameGroup(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyLarge,
                        ),
                        // 调试消息显示（对应原项目 iv_debug_text）
                        if (showDebugMessage)
                          Text(
                            debugMessage,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall
                                ?.copyWith(
                                  color: theme.colorScheme.error,
                                ),
                          ),
                      ],
                    ),
                  ),
                  // 探索功能标识（对应原项目 iv_explore，Line 208-226）
                  if (source.hasExploreUrl)
                    Padding(
                      padding: const EdgeInsets.only(right: 4.0),
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: source.enabledExplore
                              ? Colors.green
                              : Colors.red,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  // 启用状态开关（对应原项目 swt_enabled）
                  Switch(value: source.enabled, onChanged: onEnabledChanged),
                  // 编辑按钮（对应原项目 iv_edit）
                  IconButton(
                    icon: const Icon(Icons.edit, size: 20),
                    onPressed: onEdit,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                  const SizedBox(width: 8),
                  // 更多操作按钮（对应原项目 iv_menu_more）
                  IconButton(
                    icon: const Icon(Icons.more_vert, size: 20),
                    onPressed: onMoreActions,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                  // 进度条（对应原项目 iv_progressBar）
                  if (showProgressBar)
                    const SizedBox(
                      width: 25,
                      height: 25,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 获取书源主机名
  String _getSourceHost(String url) {
    try {
      final uri = Uri.parse(url);
      return uri.host;
    } catch (e) {
      return url;
    }
  }

  /// 检查是否包含最终消息（对应原项目 Line 41）
  bool _containsFinalMessage(String message) {
    return message.contains(AppI18n.t('success')) || message.contains(AppI18n.t('failed_label'));
  }
}
