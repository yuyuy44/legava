/// 样式1网格书籍适配器 - 对应原 Android 项目的 style1/books/BooksAdapterGrid.kt
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/ui/widget/image/cover_image_view.dart';

import '../../bookshelf_read_progress.dart';
import 'base_books_adapter.dart';

/// 样式1网格书籍适配器
class BooksAdapterGrid extends BaseBooksAdapter {
  final ScrollController? scrollController;

  const BooksAdapterGrid({
    super.key,
    required super.books,
    required super.callback,
    this.scrollController,
  });

  @override
  State<BooksAdapterGrid> createState() => _BooksAdapterGridState();
}

class _BooksAdapterGridState extends State<BooksAdapterGrid> {
  @override
  Widget build(BuildContext context) {
    // 根据 bookshelfLayout 动态调整列数（对应原项目 bookshelfLayout + 2）
    // 原项目: GridLayoutManager(context, bookshelfLayout + 2)
    // bookshelfLayout: 0=列表, 1=网格3列, 2=网格4列, 3=网格5列, 4=网格6列
    final layout = AppConfig.instance.bookshelfLayout;
    final crossAxisCount = layout + 2;
    // 条目边距（对应上游 bookshelfMargin + ItemDecoration.getItemOffsets）
    final margin = AppConfig.instance.bookshelfMargin.toDouble();
    // 书名显示方式（对应上游 showBooknameLayout：0 封面下方 / 1 不显示 / 2 叠加封面底部）
    final showBookname = AppConfig.instance.showBooknameLayout;
    final spacing = margin * 2; // 相邻两项各留 margin
    // RecyclerView 的 paddingLeft/Right = 8dp，ItemDecoration 每项左右再各
    // 留 margin。换算到 GridView 就是左右 padding = margin + 8。
    // 验算：本端 cellWidth = (W - 2(margin+8) - (n-1)*2margin) / n
    //     原生 itemWidth = (W - 16) / n - 2margin  -> 两者恒等
    final horizontalPadding = margin + 8;

    // 使用 LayoutBuilder 获取 GridView 实际可用宽度（对齐原项目 RecyclerView 宽度）
    // 避免 MediaQuery.sizeOf(context).width 与实际可用宽度不一致
    // （如存在 SafeArea、父级 padding 或分屏等场景）
    return LayoutBuilder(
      builder: (context, constraints) {
        // 对应原项目 item_bookshelf_grid.xml:
        // - CoverImageView: layout_width=match_parent, height 由 onMeasure 强制为 width * 7/5
        // - TextView: 2行 12sp, marginTop=6dp
        // - LinearLayout: height=wrap_content（cell 高度 = cover + text）
        // Flutter 适配：动态计算 childAspectRatio 使 cell 高度 = cover(5:7) + text
        final gridWidth = constraints.maxWidth;
        // 左右各留 margin + 8，项间留 2*margin，剩下的才是 cell 宽度
        final cellWidth =
            (gridWidth -
                horizontalPadding * 2 -
                spacing * (crossAxisCount - 1)) /
            crossAxisCount;
        final coverHeight = cellWidth * 7 / 5; // 5:7 比例
        // 文本高度：2行 * 12sp * 1.2 行高 + 8 (vertical padding) = 36.8
        // 增加 buffer 至 42.0 以容纳 Flutter 文字渲染的 ascent/descent 度量差异
        // （Flutter Text 实际高度通常略大于 fontSize * height * lines）
        // 模式 1 / 2 封面下方没有文字，cell 高度只需封面本身
        final textHeight = showBookname == 0 ? 42.0 : 0.0;
        final cellHeight = coverHeight + textHeight;
        final childAspectRatio = cellWidth / cellHeight;

        return GridView.builder(
          controller: widget.scrollController,
          // 同列表布局：去掉上游首/末行额外的 +24，避免 TabBar 下方
          // 出现明显空白带；只保留 bookshelfMargin 作为上下边距。
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            margin,
            horizontalPadding,
            margin,
          ),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            childAspectRatio: childAspectRatio,
            crossAxisSpacing: spacing,
            mainAxisSpacing: spacing,
          ),
          itemCount: widget.books.length,
          itemBuilder: (context, index) {
            final book = widget.books[index];
            // RepaintBoundary 隔离 item 渲染，对齐原项目 RecyclerView ViewHolder
            return RepaintBoundary(child: _buildBookGridItem(book));
          },
        );
      },
    );
  }

  /// 构建网格书籍项（对齐原项目：书名2行居中，不显示作者，Badge显示未读数）
  Widget _buildBookGridItem(BookItem book) {
    final showUnread = AppConfig.instance.showUnread;
    // 书名显示方式（对应上游 showBooknameLayout：0 封面下方 / 1 不显示 / 2 叠加封面底部）
    final showBookname = AppConfig.instance.showBooknameLayout;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => widget.callback.clickBook(book),
      onLongPress: () => widget.callback.longClickBook(book),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 封面图片 + Badge
          // 对应原项目 CoverImageView.onMeasure: 强制 height = width * 7/5 (EXACTLY)
          // 使用 AspectRatio 强制 5:7 比例，而非 Expanded 填充剩余空间
          AspectRatio(
            aspectRatio: 5 / 7,
            child: Stack(
              children: [
                // 封面（对应原项目 ivCover.load(item.getDisplayCover(), item.name, item.author, false, item.origin)）
                Positioned.fill(
                  child: CoverImageView(
                    imageUrl: book.coverUrl,
                    name: book.name,
                    author: book.author,
                  ),
                ),
                // 更新高亮（对应原项目 lastCheckCount > 0 时高亮显示）
                if (book.hasUpdate)
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Color(ThemeConfig.getAccentColor()),
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                // Badge 显示未读章节数（对应原项目 BadgeView）
                if (showUnread && book.unreadChapterNum > 0)
                  Positioned(
                    top: 4,
                    right: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.error,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      constraints: const BoxConstraints(minWidth: 16),
                      child: Text(
                        '${book.unreadChapterNum}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                // 阅读进度条（对应上游 BookshelfReadProgress：封面底部）
                if (AppConfig.instance.bookshelfReadProgressMode != 0 &&
                    BookshelfReadProgress.progressFraction(
                          book.durChapterIndex,
                          book.totalChapterNum,
                        ) !=
                        null)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: BookshelfReadProgress(
                      durChapterIndex: book.durChapterIndex,
                      totalChapterNum: book.totalChapterNum,
                    ),
                  ),
                // 文件缺失标识（本地书籍文件被删除或移动时显示）
                if (book.fileMissing)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.85),
                        borderRadius: const BorderRadius.only(
                          bottomLeft: Radius.circular(4),
                          bottomRight: Radius.circular(4),
                        ),
                      ),
                      child: Text(
                        'file_missing'.getString(context),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                // 模式 2：书名叠加在封面底部（对应 item_bookshelf_grid2 的
                // bg_gradient_cover + tv_name：底部渐变、左对齐、最多 2 行）
                if (showBookname == 2)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            Color(0xA0000000),
                            Color(0x60000000),
                            Color(0x00000000),
                          ],
                          stops: [0.0, 0.7, 1.0],
                        ),
                        borderRadius: BorderRadius.all(Radius.circular(4)),
                      ),
                      child: Text(
                        book.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.left,
                        style: const TextStyle(
                          fontSize: 11,
                          height: 1.2,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // 书名（2行居中，不显示作者，对齐原项目）
          // 可关闭（对应上游 showBooknameLayout，仅网格布局生效）
          if (AppConfig.instance.showBooknameLayout == 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Text(
                book.name,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.2,
                  // 有更新时书名加粗高亮（对应原项目更新状态显示）
                  fontWeight: book.hasUpdate
                      ? FontWeight.bold
                      : FontWeight.normal,
                  color: book.hasUpdate
                      ? Color(ThemeConfig.getAccentColor())
                      : null,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
