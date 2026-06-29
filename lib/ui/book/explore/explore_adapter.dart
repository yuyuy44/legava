import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legado_flutter/data/entities/search_book.dart';

/// 发现页列表项 - 对应原 Android 项目的 item_search.xml
/// ExploreShowAdapter 使用 ItemSearchBinding（即 item_search.xml）
class ExploreAdapter extends StatelessWidget {
  final SearchBook searchBook;
  final bool isInBookshelf;
  final VoidCallback? onTap;

  const ExploreAdapter({
    super.key,
    required this.searchBook,
    required this.isInBookshelf,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final kindList = searchBook.getKindList();

    return InkWell(
      onTap: onTap,
      child: Padding(
        // 对应原项目 iv_cover 的 margin="8dp"
        padding: const EdgeInsets.all(8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 左侧：封面图片（对应原项目 CoverImageView iv_cover, 80x110dp, margin=8dp）
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                width: 80,
                height: 110,
                child: searchBook.coverUrl != null &&
                        searchBook.coverUrl!.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: searchBook.coverUrl!,
                        fit: BoxFit.cover,
                        placeholder: (context, url) => ColoredBox(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHighest,
                          child: Icon(
                            Icons.book,
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                        errorWidget: (context, url, error) => ColoredBox(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHighest,
                          child: Icon(
                            Icons.book,
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    : ColoredBox(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest,
                        child: Icon(
                          Icons.book,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
              ),
            ),

            // 对应原项目 iv_cover 右侧到信息区域的间距
            const SizedBox(width: 8),

            // 右侧：书籍信息（对应原项目 LinearLayout，constraintLeft_toRightOf=iv_cover）
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 书名行（对应原项目 tv_name + iv_in_bookshelf）
                  // 原项目: iv_in_bookshelf 在 tv_name 左侧，constraintLeft_toRightOf=iv_cover, constraintTop_toTopOf=tv_name
                  // 原项目: tv_name constraintStart_toEndOf=iv_in_bookshelf
                  Row(
                    children: [
                      // 书架标记（对应原项目 CircleImageView iv_in_bookshelf, 8x8dp, 绿色小圆点）
                      if (isInBookshelf) ...[
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: Colors.green.shade600,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(width: 4),
                      ],
                      // 书名（对应原项目 tv_name, 16sp, singleLine, textColor=primaryText）
                      Expanded(
                        child: Text(
                          searchBook.name,
                          style: const TextStyle(fontSize: 16),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 3),

                  // 下方信息区域（对应原项目 LinearLayout，marginTop=3dp，包含作者/分类/最新章节/简介）
                  // 原项目该 LinearLayout 使用 match_parent 高度填满到封面底部
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 作者（对应原项目 tv_author, 12sp, lines=1, textColor=primaryText）
                      // 原项目使用 R.string.author_show 格式: "作者：%s"
                      Text(
                        'author_show'
                            .getString(context)
                            .replaceAll('%s', searchBook.author),
                        style: const TextStyle(fontSize: 12),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),

                      // 分类标签（对应原项目 LabelsBar ll_kind，在 tv_author 下方）
                      if (kindList.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Wrap(
                          spacing: 4,
                          runSpacing: 2,
                          children: kindList.map((kind) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .secondaryContainer,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                kind,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSecondaryContainer,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],

                      // 最新章节（对应原项目 tv_lasted, 12sp, lines=1, textColor=primaryText）
                      // 原项目使用 R.string.lasted_show 格式: "最新：%s"
                      if (searchBook.latestChapterTitle != null &&
                          searchBook.latestChapterTitle!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          'lasted_show'
                              .getString(context)
                              .replaceAll(
                                  '%s', searchBook.latestChapterTitle!),
                          style: const TextStyle(fontSize: 12),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],

                      // 简介（对应原项目 MultilineTextView tv_introduce, 12sp, match_parent 高度填满剩余空间）
                      // 原项目使用 SearchBook.trimIntro(context) 处理，格式: "简介：%s" 或 "简介：暂无简介"
                      if (searchBook.intro != null &&
                          searchBook.intro!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          searchBook.trimIntro(
                            nullIntroText:
                                'intro_show_null'.getString(context),
                            introFormat:
                                'intro_show'.getString(context),
                          ),
                          style: const TextStyle(fontSize: 12),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
