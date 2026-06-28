import 'package:flutter/material.dart';
import 'package:legado_flutter/constants/app_const.dart';
import 'package:legado_flutter/models/remote/remote_book.dart';

/// 远程书籍列表项 - 对应原 Android 项目的 RemoteBookAdapter
class RemoteBookAdapter extends StatelessWidget {
  final RemoteBook remoteBook;
  final bool isSelected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const RemoteBookAdapter({
    super.key,
    required this.remoteBook,
    required this.isSelected,
    this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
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
            // 左侧：图标或复选框
            _buildIcon(context),

            const SizedBox(width: 12),

            // 中间：文件信息
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 文件名
                  Text(
                    remoteBook.filename,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),

                  // 详细信息（仅非目录显示）
                  if (!remoteBook.isDir)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        children: [
                          // 内容类型标签
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .colorScheme
                                  .surfaceContainerHighest
                                  .withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              remoteBook.contentType,
                              style: Theme.of(
                                context,
                              ).textTheme.bodySmall?.copyWith(fontSize: 10),
                            ),
                          ),

                          const SizedBox(width: 8),

                          // 文件大小
                          Text(
                            _formatFileSize(remoteBook.size),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),

                          const SizedBox(width: 8),

                          // 修改日期
                          Text(
                            _formatDate(remoteBook.lastModify),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建图标或复选框
  Widget _buildIcon(BuildContext context) {
    if (remoteBook.isDir) {
      // 目录：显示文件夹图标
      return const Icon(Icons.folder, color: Colors.amber, size: 32);
    } else if (remoteBook.isOnBookShelf) {
      // 已在书架：显示已存在图标
      return Icon(
        Icons.check_circle,
        color: Theme.of(context).colorScheme.primary,
        size: 32,
      );
    } else {
      // 可选：显示复选框
      return Checkbox(
        value: isSelected,
        onChanged: null, // 由父组件处理点击事件
      );
    }
  }

  /// 格式化文件大小
  String _formatFileSize(int size) {
    if (size < 1024) {
      return '$size B';
    } else if (size < 1024 * 1024) {
      return '${(size / 1024).toStringAsFixed(1)} KB';
    } else if (size < 1024 * 1024 * 1024) {
      return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
    } else {
      return '${(size / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
    }
  }

  /// 格式化日期（复用 AppConst.dateFormatInstance，对齐原项目 AppConst.dateFormat 单例）
  String _formatDate(int timestamp) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    return AppConst.dateFormatInstance.format(date);
  }
}
