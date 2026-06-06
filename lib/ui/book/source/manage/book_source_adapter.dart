import 'package:flutter/material.dart';
import 'package:legado_flutter/data/entities/book_source_part.dart';
import 'package:legado_flutter/models/debug.dart';

/// 书源列表项 - 对应原 Android 项目的 BookSourceAdapter.kt
class BookSourceItem extends StatelessWidget {
  final BookSourcePart source;
  final bool isSelected;
  final bool showSourceHost;
  final bool isHeader; // 是否为分组头部项（对应原项目 Line 300-305）
  final bool isDragEnabled; // 是否可拖拽（仅在手动排序模式下）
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

    return Container(
      color: isSelected
          ? Theme.of(context).colorScheme.primaryContainer
          : Theme.of(
              context,
            ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 主机名显示（作为独立行，对应原项目 Line 247-254）
          if (showSourceHost && isHeader)
            Padding(
              padding: const EdgeInsets.only(top: 8.0, bottom: 8.0, left: 16.0),
              child: Text(
                _getSourceHost(source.bookSourceUrl),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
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
                // 拖拽手柄（对应原项目 ItemTouchHelper 拖拽，仅在手动排序模式下显示）
                if (isDragEnabled)
                  ReorderableDragStartListener(
                    index: 0, // index 由 ReorderableListView 管理
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: Icon(
                        Icons.drag_handle,
                        size: 20,
                        color: Theme.of(context).colorScheme.outline,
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
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                      // 调试消息显示（对应原项目 iv_debug_text）
                      if (showDebugMessage)
                        Text(
                          debugMessage,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(context).colorScheme.error,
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
    return message.contains('成功') || message.contains('失败');
  }
}
