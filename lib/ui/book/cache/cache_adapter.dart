import 'package:flutter/material.dart';
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/utils/color_utils.dart';

/// 缓存列表项 - 对应原 Android 项目的 item_download.xml
class CacheAdapter extends StatelessWidget {
  final Book book;
  final int cachedChapters;
  final int totalChapters;
  final bool isLocal;
  final VoidCallback? onToggleCache;
  final VoidCallback? onDeleteCache;
  final VoidCallback? onExport;

  const CacheAdapter({
    super.key,
    required this.book,
    required this.cachedChapters,
    required this.totalChapters,
    required this.isLocal,
    this.onToggleCache,
    this.onDeleteCache,
    this.onExport,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.3),
            width: 0.5,
          ),
        ),
      ),
      child: Row(
        children: [
          // 左侧：书籍信息
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 书籍名称
                Text(
                  book.name,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                // 作者
                Text(
                  '作者: ${book.getRealAuthor()}',
                  style: Theme.of(context).textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                // 缓存进度
                Text(
                  isLocal ? '本地书籍' : '已缓存: $cachedChapters/$totalChapters',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: isLocal ? Colors.grey : null,
                  ),
                ),
              ],
            ),
          ),

          // 右侧：操作按钮
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 缓存/取消缓存按钮
              if (!isLocal)
                IconButton(
                  icon: Icon(
                    cachedChapters > 0
                        ? Icons.pause_circle_outline
                        : Icons.download,
                    color: cachedChapters > 0
                        ? Colors.orange
                        : ColorUtils.getPrimaryTextColor(
                            Theme.of(context).brightness == Brightness.light,
                          ),
                  ),
                  tooltip: cachedChapters > 0 ? '暂停缓存' : '开始缓存',
                  onPressed: onToggleCache,
                ),

              // 删除缓存按钮
              if (cachedChapters > 0)
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  tooltip: '删除缓存',
                  onPressed: onDeleteCache,
                ),

              // 导出按钮
              IconButton(
                icon: const Icon(Icons.share),
                tooltip: '导出',
                onPressed: onExport,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
