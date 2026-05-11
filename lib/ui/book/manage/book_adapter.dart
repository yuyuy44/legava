import 'package:flutter/material.dart';
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/data/entities/book_group.dart';

/// 书籍列表项 - 对应原 Android 项目的 BookAdapter
class BookAdapter extends StatelessWidget {
  final Book book;
  final bool isSelected;
  final List<BookGroup> groupList;
  final ValueChanged<bool>? onSelected;
  final VoidCallback? onDelete;
  final VoidCallback? onSelectGroup;
  final VoidCallback? onOpenBook;

  const BookAdapter({
    super.key,
    required this.book,
    required this.isSelected,
    required this.groupList,
    this.onSelected,
    this.onDelete,
    this.onSelectGroup,
    this.onOpenBook,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Theme.of(context).colorScheme.surface,
      child: InkWell(
        onTap: () => onSelected?.call(!isSelected),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              // 左侧：复选框
              Checkbox(
                value: isSelected,
                onChanged: (value) => onSelected?.call(value ?? false),
              ),

              const SizedBox(width: 12),

              // 中间：书籍信息
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 书名
                    GestureDetector(
                      onTap: onOpenBook,
                      child: Text(
                        book.name,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),

                    const SizedBox(height: 4),

                    // 作者和书源
                    Row(
                      children: [
                        if (book.author.isNotEmpty)
                          Expanded(
                            child: Text(
                              book.author,
                              style: Theme.of(context).textTheme.bodySmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        const SizedBox(width: 8),
                        Text(
                          _getOriginText(),
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(context).colorScheme.primary,
                              ),
                        ),
                      ],
                    ),

                    // 分组
                    if (_getGroupName().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: GestureDetector(
                          onTap: onSelectGroup,
                          child: Text(
                            _getGroupName(),
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.secondary,
                                ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // 右侧：删除按钮
              IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: onDelete,
                tooltip: '删除',
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 获取书源文本
  String _getOriginText() {
    if (book.isLocal) {
      return '本地书籍';
    }
    return book.originName;
  }

  /// 获取分组名称
  String _getGroupName() {
    final groupNames = <String>[];
    for (final group in groupList) {
      if (group.groupId > 0 && group.groupId & book.group > 0) {
        groupNames.add(group.groupName);
      }
    }
    return groupNames.join(',');
  }
}
