/// 书架阅读进度条 - 对应原项目 BookshelfReadProgress.kt
///
/// 三档显示（对应上游 BookshelfReadProgressMode）：
/// 0=隐藏 1=标准(2dp) 2=增强(4dp，列表布局附加百分比文本）
library;

import 'package:material_ui/material_ui.dart';

import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/ui/main/bookshelf/style1/books/base_books_adapter.dart';

/// 书架阅读进度条
class BookshelfReadProgress extends StatelessWidget {
  /// 书籍项（进度与总章数都从它取，与上游 book.readProgress() 同源）
  final BookItem book;

  /// 是否显示百分比文本（增强档列表布局）
  final bool showPercent;

  const BookshelfReadProgress({
    super.key,
    required this.book,
    this.showPercent = false,
  });

  /// 阅读进度分数（对应原项目 Book.readProgress）
  ///
  /// 未开始阅读返回 null（不显示进度条）；启用阅读模拟时，
  /// 分母用模拟出的已解锁章节数，与上游 simulatedTotalChapterNum 一致。
  static double? progressFraction(BookItem book) {
    if (book.durChapterIndex == 0 && book.durChapterPos == 0) return null;
    // BookItem 未填模拟章数时退回真实章数（兼容旧构造点）
    final chapterCount = book.simulatedTotalChapterNum > 0
        ? book.simulatedTotalChapterNum
        : book.totalChapterNum;
    if (chapterCount <= 1) return 1.0;
    final lastChapterIndex = chapterCount - 1;
    return (book.durChapterIndex / lastChapterIndex).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final mode = AppConfig.instance.bookshelfReadProgressMode;
    if (mode == 0) return const SizedBox.shrink();
    final fraction = progressFraction(book);
    if (fraction == null) return const SizedBox.shrink();
    final percent = (fraction * 100).round();
    final accent = Color(ThemeConfig.getAccentColor());
    final bar = LinearProgressIndicator(
      value: fraction,
      minHeight: mode == 2 ? 4.0 : 2.0,
      backgroundColor: accent.withValues(alpha: 0.2),
      valueColor: AlwaysStoppedAnimation<Color>(accent),
    );
    if (!showPercent) return bar;
    return Row(
      children: [
        Expanded(child: bar),
        const SizedBox(width: 6),
        Text('$percent%', style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
