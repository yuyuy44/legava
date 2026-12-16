/// 样式1列表书籍适配器 - 对应原 Android 项目的 style1/books/BooksAdapterList.kt
library;

import 'package:legava/generated/i18n_keys.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/ui/widget/image/cover_image_view.dart';
import 'package:legava/utils/time_utils.dart' as legado_time;

import '../../bookshelf_read_progress.dart';
import 'base_books_adapter.dart';

/// 样式1列表书籍适配器
class BooksAdapterList extends BaseBooksAdapter {
  final ScrollController? scrollController;

  /// 紧凑布局：封面更小，作者与阅读进度合并到同一行
  final bool compact;

  const BooksAdapterList({
    super.key,
    required super.books,
    required super.callback,
    this.scrollController,
    this.compact = false,
    super.updateTimeTick,
  });

  @override
  State<BooksAdapterList> createState() => _BooksAdapterListState();
}

class _BooksAdapterListState extends State<BooksAdapterList> {
  @override
  Widget build(BuildContext context) {
    // 对应上游 BooksFragment.kt 的 ItemDecoration：
    //   position 0        -> outRect.top    = bookshelfMargin + 24
    //   position last     -> outRect.bottom = bookshelfMargin + 24
    //   其余              -> 上下各 bookshelfMargin
    // item 自身已带 Padding(vertical: margin)，所以 ListView 只补额外的 24，
    // 不能再加一次 margin —— 之前 top = margin + 24 会让首项变成
    // 2*margin + 24（默认 margin=12 时凭空多出 12px 空白）。
    final margin = AppConfig.instance.bookshelfMargin.toDouble();
    return ListView.builder(
      controller: widget.scrollController,
      // 左右 8dp 对齐原项目 fragment_books.xml 的 RecyclerView padding。
      // 上下不额外留白：上游 ItemDecoration 给首/末项的 +24 在桌面端
      // 会形成一条明显的空白带（TabBar 与首项之间约 40px），观感突兀，
      // 这里主动偏离上游去掉它，仅保留 item 自身的 16dp 内边距。
      padding: const EdgeInsets.symmetric(horizontal: 8),
      itemCount: widget.books.length,
      itemBuilder: (context, index) {
        final book = widget.books[index];
        // RepaintBoundary 隔离 item 渲染，对齐原项目 RecyclerView ViewHolder
        return RepaintBoundary(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: margin),
            child: _buildBookListItem(book),
          ),
        );
      },
    );
  }

  /// 格式化时间戳为相对时间描述（对应原项目 DateUtils.getTimeString）
  String _formatTime(int timestamp) {
    if (timestamp <= 0) return '';
    return legado_time.TimeUtils.formatRelativeTime(timestamp);
  }

  /// 构建最后更新时间文本（对应原项目 tvLastUpdate）
  /// 若父级提供了 updateTimeTick，则用 ValueListenableBuilder 局部重建，
  /// 避免每 30 秒触发整页 setState；否则退化为静态 Text。
  Widget _buildLastUpdateTime(int timestamp) {
    // 使用主题次要文本色：固定的 Colors.grey 在深色模式下与背景对比度过低
    final style = TextStyle(
      fontSize: 13,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    final text = Text(_formatTime(timestamp), style: style);
    final tick = widget.updateTimeTick;
    if (tick == null) return text;
    return ValueListenableBuilder<int>(
      valueListenable: tick,
      builder: (context, _, _) => Text(_formatTime(timestamp), style: style),
    );
  }

  /// 构建列表书籍项（对齐原项目 item_bookshelf_list.xml）
  /// 原项目：ConstraintLayout + selectableItemBackground 涟漪效果，无卡片无阴影
  Widget _buildBookListItem(BookItem book) {
    final showUnread = AppConfig.instance.showUnread;
    final showLastUpdateTime = AppConfig.instance.showLastUpdateTime;
    final showWaitUpCount = AppConfig.instance.showWaitUpCount;

    // 阅读进度显示为章节标题（对应原项目 durChapterTitle）
    final readProgress = book.durChapterTitle ?? '';
    // 最新章节标题
    final latestChapter = book.latestChapterTitle;

    // 对应原项目：vw_foreground 使用 selectableItemBackground 提供涟漪效果
    return InkWell(
      onTap: () => widget.callback.clickBook(book),
      onLongPress: () => widget.callback.longClickBook(book),
      child: Container(
        // 对应原项目：封面 marginStart=16dp, marginTop=16dp, marginBottom=12dp
        padding: const EdgeInsets.only(left: 16, top: 16, right: 16, bottom: 8),
        // 底部分隔线（对应原项目列表项之间的视觉分隔）
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: Theme.of(context).dividerColor,
              width: 0.5,
            ),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 封面图片（对应原项目 iv_cover: 66dp x 92.4dp）
            // 原项目 XML 为 66dp x 90dp，但 CoverImageView.onMeasure 强制 height = width * 7/5 = 92.4dp
            SizedBox(
              width: widget.compact ? 48 : 66,
              height: (widget.compact ? 48 : 66) * 7 / 5,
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
                  // 更新高亮边框（对应原项目 lastCheckCount > 0 时高亮显示）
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
                  // 文件缺失标识（本地书籍文件被删除或移动时显示）
                  if (book.fileMissing)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 1),
                        color: Colors.red.withValues(alpha: 0.85),
                        child: Text(
                          'file_missing'.getString(context),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 8,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // 对应原项目：tv_name marginLeft=10dp
            const SizedBox(width: 10),

            // 书籍信息
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 书名 + BadgeView（对应原项目 tv_name + fl_has_new）
                  // 原项目 BadgeView 在书名右侧（fl_has_new），不在封面上
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          book.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            // 有更新时书名颜色高亮
                            color: book.hasUpdate
                                ? Color(ThemeConfig.getAccentColor())
                                : null,
                          ),
                        ),
                      ),
                      // BadgeView 未读章节数（对应原项目 fl_has_new 中的 BadgeView，在书名右侧）
                      if (showUnread && book.unreadChapterNum > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 3,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.error,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          constraints: const BoxConstraints(minWidth: 14),
                          child: Text(
                            '${book.unreadChapterNum}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                    ],
                  ),
                  // 作者 + 最后更新时间（对应原项目 tv_author + tv_last_update_time 同行）
                  // 原项目：作者在左侧，最后更新时间在右侧，同一行
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    // 紧凑模式一行放作者/进度/时间；窄屏按优先级放弃时间，
                    // 其余文本用 Flexible 收缩，避免长章节名顶爆 Row。
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final showTime =
                            showLastUpdateTime &&
                            book.latestChapterTime > 0 &&
                            constraints.maxWidth >= 220;
                        final secondaryColor = Theme.of(context)
                            .colorScheme
                            .onSurfaceVariant;
                        return Row(
                          children: [
                            Icon(
                              Icons.person_outline,
                              size: 14,
                              color: secondaryColor,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              flex: 2,
                              child: Text(
                                book.author,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: secondaryColor,
                                ),
                              ),
                            ),
                            if (widget.compact && readProgress.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              Flexible(
                                flex: 3,
                                fit: FlexFit.loose,
                                child: Text(
                                  '• $readProgress',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: secondaryColor,
                                  ),
                                ),
                              ),
                            ],
                            if (showTime) ...[
                              const SizedBox(width: 8),
                              _buildLastUpdateTime(book.latestChapterTime),
                            ],
                          ],
                        );
                      },
                    ),
                  ),
                  // 阅读进度（紧凑模式已并入作者行，不再单独占一行）
                  if (readProgress.isNotEmpty && !widget.compact)
                    _buildInfoRow(Icons.schedule, readProgress),
                  // 最新章节（对应原项目 tv_last: 13sp, tv_text_summary，图标 ic_book_last）
                  if (latestChapter != null && latestChapter.isNotEmpty)
                    _buildInfoRow(
                      Icons.explore,
                      latestChapter,
                      color: book.hasUpdate
                          ? Color(ThemeConfig.getAccentColor())
                          : null,
                    ),
                  // 等待更新数（对应原项目 showWaitUpCount）
                  if (showWaitUpCount && book.lastCheckCount > 0)
                    _buildInfoRow(
                      Icons.update_outlined,
                      I18nFmt.chaptersPendingUpdateArg(book.lastCheckCount),
                      color: Theme.of(context).colorScheme.error,
                    ),
                  // 阅读进度条（对应上游 BookshelfReadProgress：列表档位+百分比）
                  if (AppConfig.instance.bookshelfReadProgressMode != 0 &&
                      BookshelfReadProgress.progressFraction(book) != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: BookshelfReadProgress(
                        book: book,
                        showPercent:
                            AppConfig.instance.bookshelfReadProgressMode == 2,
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

  /// 构建带图标的文字行（对应原项目每行前的 iv_author/iv_read/iv_last 图标）
  Widget _buildInfoRow(IconData icon, String text, {Color? color}) {
    // 未指定颜色时用主题次要文本色，避免固定的 Colors.grey 在深色模式下
    // 与背景对比度不足
    final effectiveColor =
        color ?? Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      // 图标 + 间距是固定 18 宽，窗口极窄时文本列会被挤到 0 并溢出，
      // 这里按可用宽度决定要不要显示图标（桌面端窗口可拖到很窄）
      child: LayoutBuilder(
        builder: (context, constraints) {
          final showIcon = constraints.maxWidth >= 24;
          return Row(
            children: [
              if (showIcon) Icon(icon, size: 14, color: effectiveColor),
              if (showIcon) const SizedBox(width: 4),
              Expanded(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: effectiveColor),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
