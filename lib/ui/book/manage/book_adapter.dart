import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava_flutter/data/entities/book.dart';
import 'package:legava_flutter/data/entities/book_group.dart';
import 'package:legava_flutter/utils/app_i18n.dart';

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
    return ColoredBox(
      color: Theme.of(context).colorScheme.surface,
      child: InkWell(
        onTap: () => onSelected?.call(!isSelected),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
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
                    // 书名和作者同一行（对应原项目 tv_name 左侧 + tv_author 右侧）
                    Row(
                      children: [
                        Flexible(
                          child: GestureDetector(
                            onTap: onOpenBook,
                            child: Text(
                              book.name,
                              style: Theme.of(context).textTheme.bodyLarge
                                  ?.copyWith(fontWeight: FontWeight.bold),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        if (book.author.isNotEmpty) ...[
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              book.author,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: Theme.of(context).hintColor,
                                  ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ],
                    ),

                    const SizedBox(height: 4),

                    // 书源和分组
                    //
                    // 两者都是长度不可控的动态文本，原先直接放在 Row 里且无约束，
                    // 书源名/分组名较长时会超出可用宽度触发 RenderFlex overflow。
                    // 用 Flexible 分配剩余空间并截断，短文本仍按内容宽度排布。
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            _getOriginText(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: Theme.of(context).hintColor),
                          ),
                        ),
                        if (_getGroupName().isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Flexible(
                            child: GestureDetector(
                              onTap: onSelectGroup,
                              child: Text(
                                _getGroupName(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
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
                      ],
                    ),
                  ],
                ),
              ),

              // 右侧：删除按钮
              IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: onDelete,
                tooltip: 'delete'.getString(context),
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
      return AppI18n.t('local_book');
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
