import 'package:flutter/material.dart';
import 'package:legava/constants/app_const.dart';
import 'package:legava/utils/convert_extensions.dart'; // ConvertUtils.formatFileSize
import 'import_book.dart';

/// 导入书籍列表项 - 对应原 Android 项目的 item_import_book.xml
class ImportBookAdapter extends StatelessWidget {
  final ImportBook importBook;
  final bool isSelected;
  final VoidCallback? onTap;

  const ImportBookAdapter({
    super.key,
    required this.importBook,
    required this.isSelected,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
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
                    importBook.name,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),

                  // 详细信息（仅非目录显示）
                  if (!importBook.isDir)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        children: [
                          // 文件扩展名标签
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
                              _getFileExtension(importBook.name),
                              style: Theme.of(
                                context,
                              ).textTheme.bodySmall?.copyWith(fontSize: 10),
                            ),
                          ),

                          const SizedBox(width: 8),

                          // 文件大小
                          Text(
                            _formatFileSize(importBook.size),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),

                          const SizedBox(width: 8),

                          // 修改日期
                          Text(
                            _formatDate(importBook.lastModified),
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
    if (importBook.isDir) {
      // 目录：显示文件夹图标
      return const Icon(Icons.folder, color: Colors.amber, size: 32);
    } else if (importBook.isOnBookShelf) {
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

  /// 获取文件扩展名
  String _getFileExtension(String fileName) {
    final parts = fileName.split('.');
    return parts.length > 1 ? parts.last.toUpperCase() : '';
  }

  /// 格式化文件大小
  ///
  /// 对应原项目 `ImportBookAdapter.kt:56` 的
  /// `tvSize.text = ConvertUtils.formatFileSize(item.size)`：
  /// 单位是 `b / kb / M / G / T`、小数位走 `DecimalFormat("#,##0.##")`。
  /// 改前这里自己写了一份 `B/KB/MB/GB` + `toStringAsFixed(1)`，输出不同。
  String _formatFileSize(int bytes) {
    return ConvertUtils.formatFileSize(bytes);
  }

  /// 格式化日期（复用 AppConst.dateFormatInstance，对齐原项目 AppConst.dateFormat 单例）
  String _formatDate(DateTime date) {
    return AppConst.dateFormatInstance.format(date);
  }
}
