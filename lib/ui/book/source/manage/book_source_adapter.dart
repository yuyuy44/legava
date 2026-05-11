import 'package:flutter/material.dart';
import 'package:legado_flutter/data/entities/book_source_part.dart';

/// 书源列表项 - 对应原 Android 项目的 BookSourceAdapter.kt
///
/// TODO: 需要实现书源列表项的完整功能（拖拽、多选、状态显示等）
class BookSourceItem extends StatelessWidget {
  final BookSourcePart source;
  final bool isSelected;
  final bool showSourceHost;
  final ValueChanged<bool>? onEnabledChanged;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onMoreActions;

  const BookSourceItem({
    super.key,
    required this.source,
    this.isSelected = false,
    this.showSourceHost = false,
    this.onEnabledChanged,
    this.onTap,
    this.onLongPress,
    this.onMoreActions,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: isSelected ? Theme.of(context).colorScheme.primaryContainer : null,
      child: ListTile(
        leading: _buildLeading(context),
        title: Text(
          source.bookSourceName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showSourceHost)
              Text(
                _getSourceHost(source.bookSourceUrl),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (source.bookSourceGroup?.isNotEmpty ?? false)
              Text(
                source.bookSourceGroup!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.secondary,
                ),
              ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 探索功能标识
            if (source.enabledExplore && source.hasExploreUrl)
              const Icon(Icons.explore, size: 16),
            const SizedBox(width: 4),
            // 启用状态开关
            Switch(value: source.enabled, onChanged: onEnabledChanged),
            // 更多操作
            IconButton(
              icon: const Icon(Icons.more_vert),
              onPressed: onMoreActions,
            ),
          ],
        ),
        onTap: onTap,
        onLongPress: onLongPress,
      ),
    );
  }

  /// 构建前导图标
  Widget _buildLeading(BuildContext context) {
    return CircleAvatar(
      backgroundColor: Theme.of(context).colorScheme.primary,
      foregroundColor: Theme.of(context).colorScheme.onPrimary,
      child: Text(
        source.bookSourceName.isNotEmpty ? source.bookSourceName[0] : '?',
        style: const TextStyle(fontWeight: FontWeight.bold),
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
}
