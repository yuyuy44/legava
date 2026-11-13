/// 书架头部（统计信息 + 继续阅读入口）
///
/// 对应上游 2026/07/25「书架新增统计信息和继续阅读入口，随书籍数据变化自动刷新」。
/// 两个开关默认关闭（AppConfig.showBookshelfStats / showBookshelfRecentReading）。
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/ui/app_router.dart'; // context.goToReader
import 'package:legava/ui/widget/image/cover_image_view.dart';
import 'package:legava/utils/app_i18n.dart';

/// 书架头部：统计信息 + 继续阅读
class BookshelfHeader extends ConsumerStatefulWidget {
  const BookshelfHeader({super.key});

  @override
  ConsumerState<BookshelfHeader> createState() => _BookshelfHeaderState();
}

class _BookshelfHeaderState extends ConsumerState<BookshelfHeader> {
  int _bookCount = 0;
  int _readingCount = 0;
  Book? _lastReadBook;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final showStats = AppConfig.instance.showBookshelfStats;
    final showRecent = AppConfig.instance.showBookshelfRecentReading;
    if (!showStats && !showRecent) return;
    final db = ref.read(appDatabaseProvider);
    final bookCount = showStats ? await db.bookDao.getShelfBookCount() : 0;
    final readingCount = showStats ? await db.bookDao.getReadingCount() : 0;
    final lastReadBook = showRecent
        ? await db.bookDao.getLastReadBookOnShelf()
        : null;
    if (!mounted) return;
    setState(() {
      _bookCount = bookCount;
      _readingCount = readingCount;
      _lastReadBook = lastReadBook;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final showStats = AppConfig.instance.showBookshelfStats;
    final showRecent = AppConfig.instance.showBookshelfRecentReading;
    if (!showStats && !showRecent) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (showStats) ...[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$_bookCount',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    AppI18n.t('bookshelf_book_count'),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$_readingCount',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    AppI18n.t('bookshelf_reading_count'),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
          if (showRecent && _lastReadBook != null)
            Expanded(
              flex: 2,
              child: _buildContinueReading(context, _lastReadBook!),
            ),
        ],
      ),
    );
  }

  /// 继续阅读入口
  Widget _buildContinueReading(BuildContext context, Book book) {
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => context.goToReader(book.bookUrl),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              width: 36,
              height: 51,
              child: CoverImageView(
                imageUrl: book.getDisplayCover(),
                name: book.name,
                author: book.author,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppI18n.t('continue_reading'),
                  style: theme.textTheme.bodySmall,
                ),
                Text(
                  book.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (book.durChapterTitle?.isNotEmpty ?? false)
                  Text(
                    book.durChapterTitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}
