/// 段评详情弹窗 - 对应原项目 ui/book/read/ReviewDetailDialog.kt
///
/// 展示某一段落的段评列表（头像/昵称/徽章/内容/图片/时间/点赞/回复），
/// 支持下一页加载与按需加载回复。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）

import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/models/analyze_rule/review_rule_parser.dart';
import 'package:legava/services/review_service.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/view_models/read/page/provider/chapter_provider.dart';

class ReviewDetailDialog extends StatefulWidget {
  final Book book;
  final BookSource source;
  final BookChapter chapter;

  /// 段落序号（标题段为 -1）
  final int paragraphNum;

  /// 该段评论总数（来自统计）
  final int totalCount;

  const ReviewDetailDialog({
    super.key,
    required this.book,
    required this.source,
    required this.chapter,
    required this.paragraphNum,
    required this.totalCount,
  });

  @override
  State<ReviewDetailDialog> createState() => _ReviewDetailDialogState();
}

class _ReviewDetailDialogState extends State<ReviewDetailDialog> {
  final ReviewService _service = ReviewService();
  final List<ReviewDetailItem> _items = [];
  final ScrollController _scrollController = ScrollController();

  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  String? _nextPageUrl;
  int _page = 1;

  /// 每个条目已加载的回复（item 序号 -> 回复列表）
  final Map<int, List<ReviewDetailItem>> _replies = {};
  final Set<int> _loadingReplies = {};

  String get _paragraphData =>
      ChapterProvider.getReviewKeyById(widget.paragraphNum) ??
      widget.paragraphNum.toString();

  @override
  void initState() {
    super.initState();
    unawaited(_loadFirstPage());
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadFirstPage() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await _service.getDetail(
        book: widget.book,
        source: widget.source,
        chapter: widget.chapter,
        paragraphIndex: widget.paragraphNum,
        paragraphData: _paragraphData,
        page: 1,
      );
      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(page.items);
        _nextPageUrl = page.items.isNotEmpty ? page.nextPageUrl : null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = AppI18n.tFormat('review_load_failed_arg', ['$e']);
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _nextPageUrl == null) return;
    setState(() => _loadingMore = true);
    try {
      final nextPage = _page + 1;
      final page = await _service.getDetail(
        book: widget.book,
        source: widget.source,
        chapter: widget.chapter,
        paragraphIndex: widget.paragraphNum,
        paragraphData: _paragraphData,
        page: nextPage,
        nextUrl: _nextPageUrl,
      );
      if (!mounted) return;
      setState(() {
        _page = nextPage;
        _items.addAll(page.items);
        _nextPageUrl = page.items.isNotEmpty ? page.nextPageUrl : null;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppI18n.tFormat('review_load_failed_arg', ['$e'])),
        ),
      );
    }
  }

  Future<void> _loadReplies(int itemIndex, ReviewDetailItem item) async {
    final id = item.id;
    if (id == null || id.isEmpty) return;
    setState(() => _loadingReplies.add(itemIndex));
    try {
      final replies = await _service.getReplies(
        book: widget.book,
        source: widget.source,
        chapter: widget.chapter,
        paragraphIndex: widget.paragraphNum,
        paragraphData: _paragraphData,
        reviewId: id,
        page: 1,
      );
      if (!mounted) return;
      setState(() {
        _replies[itemIndex] = replies;
        _loadingReplies.remove(itemIndex);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingReplies.remove(itemIndex));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppI18n.tFormat('review_load_failed_arg', ['$e'])),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480, maxHeight: 640),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppBar(
              title: Text(AppI18n.t('review_detail_title')),
              automaticallyImplyLeading: false,
              actions: [
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            Flexible(child: _buildBody(theme)),
            if (_nextPageUrl != null && !_loading)
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: TextButton(
                  onPressed: _loadingMore ? null : _loadMore,
                  child: Text(
                    _loadingMore
                        ? AppI18n.t('review_loading_more')
                        : AppI18n.t('review_load_more'),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(ThemeData theme) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _loadFirstPage,
              child: Text(AppI18n.t('retry')),
            ),
          ],
        ),
      );
    }
    if (_items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: EmptyView(text: AppI18n.t('review_empty')),
      );
    }
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      itemCount: _items.length,
      itemBuilder: (context, index) => _buildItem(theme, index, _items[index]),
    );
  }

  Widget _buildItem(ThemeData theme, int index, ReviewDetailItem item) {
    final replies = _replies[index];
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (item.avatar != null && item.avatar!.isNotEmpty)
                  ClipOval(
                    child: Image.network(
                      item.avatar!,
                      width: 32,
                      height: 32,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const CircleAvatar(
                        radius: 16,
                        child: Icon(Icons.person, size: 18),
                      ),
                    ),
                  )
                else
                  const CircleAvatar(
                    radius: 16,
                    child: Icon(Icons.person, size: 18),
                  ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name ?? '',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (item.time != null && item.time!.isNotEmpty)
                        Text(item.time!, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                if (item.badges.isNotEmpty) ...[
                  for (final badge in item.badges.take(3))
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: _buildBadge(theme, badge),
                    ),
                ],
              ],
            ),
            if (item.replyToName != null && item.replyToName!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '@${item.replyToName}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            if (item.content != null && item.content!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: SelectableText(
                  item.content!,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            if (item.imageUrl != null && item.imageUrl!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 220),
                  child: Image.network(
                    item.imageUrl!,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  if (item.likeCount != null && item.likeCount! > 0)
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Row(
                        children: [
                          const Icon(Icons.thumb_up_alt_outlined, size: 14),
                          const SizedBox(width: 4),
                          Text(
                            '${item.likeCount}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  if (item.replyCount != null && item.replyCount! > 0)
                    TextButton.icon(
                      onPressed: _loadingReplies.contains(index)
                          ? null
                          : () => _loadReplies(index, item),
                      icon: const Icon(Icons.reply, size: 14),
                      label: Text(
                        _loadingReplies.contains(index)
                            ? AppI18n.t('loading')
                            : AppI18n.tFormat('review_reply_count_arg', [
                                '${item.replyCount}',
                              ]),
                      ),
                    ),
                ],
              ),
            ),
            if (replies != null && replies.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 16, top: 4),
                child: Column(
                  children: [
                    for (final reply in replies)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${reply.name ?? ''}: ',
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                reply.content ?? '',
                                style: theme.textTheme.bodySmall,
                              ),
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

  Widget _buildBadge(ThemeData theme, String badge) {
    // data URI 徽章按图片渲染（对应原项目 splitBadgeValue 的 isDataUrl 分支）
    if (badge.startsWith('data:')) {
      return Image.memory(
        _decodeDataUrl(badge),
        height: 16,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(badge, style: theme.textTheme.bodySmall),
    );
  }

  static Uint8List _decodeDataUrl(String dataUrl) {
    final commaIndex = dataUrl.indexOf(',');
    final base64Part = dataUrl.substring(commaIndex + 1);
    return base64Decode(base64Part);
  }
}
