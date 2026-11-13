import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/data/app_database.dart'; // appDb
import 'package:legava/data/entities/rule/explore_kind.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/image_loader.dart';
import 'package:legava/helpers/source/book_source_extensions.dart';
import 'package:legava/ui/widget/mouse_drag_scroll.dart';
import 'package:legava/data/entities/search_book.dart';

import 'explore_view_model.dart';
import '../info/book_info_activity.dart';

/// 发现页界面 - 对应原 Android 项目的 ExploreShowActivity
class ExploreActivity extends ConsumerStatefulWidget {
  final String sourceUrl;
  final String exploreUrl;
  final String exploreName;

  /// 是否从发现 Tab 进入（对应上游 `showExploreCategories` extra）
  ///
  /// 只有从发现 Tab 进来时才提供「显示全部分类」菜单项与分类栏；
  /// 从书源菜单、RSS 脚本等其它入口进来时不显示（与上游 isDiscoveryEntry 一致）。
  final bool fromDiscovery;

  const ExploreActivity({
    super.key,
    required this.sourceUrl,
    required this.exploreUrl,
    required this.exploreName,
    this.fromDiscovery = false,
  });

  @override
  ConsumerState<ExploreActivity> createState() => _ExploreActivityState();
}

class _ExploreActivityState extends ConsumerState<ExploreActivity>
    with WidgetsBindingObserver {
  final ScrollController _scrollController = ScrollController();

  /// 当前分类的 URL / 名称
  ///
  /// 初始值来自构造参数；点分类栏切换后就地替换，列表按新 URL 重新加载
  /// （对应上游 switchCategory → skipPage(1) + explore()）。
  late String _exploreUrl = widget.exploreUrl;
  late String _exploreName = widget.exploreName;

  /// 是否显示全部分类（对应上游 AppConfig.showExploreCategories）
  late bool _showCategories = AppConfig.instance.showExploreCategories;

  /// 分类列表（对应上游 categoriesData）
  List<ExploreKind> _categories = const [];

  /// 分类加载中，避免重复请求
  bool _loadingCategories = false;

  @override
  void initState() {
    super.initState();
    // 监听前后台切换：从设置页返回时同步「显示全部分类」
    //（对应上游 ExploreShowActivity.onResume → updateCategories）
    WidgetsBinding.instance.addObserver(this);

    // 从发现 Tab 进入且开启了「显示全部分类」时预取分类
    // （对应上游 updateCategories → loadCategories）
    if (widget.fromDiscovery && _showCategories) {
      unawaited(_loadCategories());
    }

    // 初始化
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // 首帧回调可能晚于页面退出（快速返回 / 被上层 pop）：
      // 此时 ref 已失效，继续 read 会抛 UnmountedRefException。
      if (!mounted) return;
      unawaited(
        ref
            .read(
              exploreViewModelProvider(widget.sourceUrl, _exploreUrl).notifier,
            )
            .init(_exploreName),
      );
    });

    // 监听滚动到底部
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >=
          _scrollController.position.maxScrollExtent - 200) {
        _loadMore();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state != AppLifecycleState.resumed) return;
    // 对应上游 ExploreShowActivity.onResume → updateCategories：
    // 用户在设置页改了「显示全部分类」再返回时，分类栏要跟着变。
    // （上游同时重设「标识读过的书籍」菜单勾选，该开关在 legava 由搜索页处理）
    final show =
        widget.fromDiscovery && AppConfig.instance.showExploreCategories;
    if (show == _showCategories) return;
    setState(() => _showCategories = show);
    if (show) unawaited(_loadCategories());
  }

  void _loadMore() {
    final state = ref.read(
      exploreViewModelProvider(widget.sourceUrl, _exploreUrl),
    );
    // 对齐上游 LoadMoreView.hasMore 的判定：请求失败（error）与没有更多
    //（noMore）时都不再自动加载，失败只能点页脚弹窗里的「重试」。
    if (!state.isLoading && state.loadMoreStatus == LoadMoreStatus.hasMore) {
      unawaited(
        ref
            .read(
              exploreViewModelProvider(widget.sourceUrl, _exploreUrl).notifier,
            )
            .loadMore(),
      );
    }
  }

  /// 把已加载的发现结果批量加入书架（对应原项目 alertAddLoadedBooksToShelf）
  ///
  /// 空列表时 toast 提示；否则先弹确认框（带上数量），确认后执行批量入库。
  Future<void> _addLoadedBooksToShelf() async {
    final notifier = ref.read(
      exploreViewModelProvider(widget.sourceUrl, _exploreUrl).notifier,
    );
    final loaded = notifier.getLoadedBooks();
    if (loaded.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('no_loaded_books_to_add'.getString(context))),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('add_loaded_books_to_bookshelf'.getString(ctx)),
        content: Text(
          'add_loaded_books_to_bookshelf_message'
              .getString(ctx)
              .replaceAll('%d', loaded.length.toString()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('cancel'.getString(ctx)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('confirm'.getString(ctx)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final result = await notifier.addLoadedBooksToShelf(loaded);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'add_loaded_books_result'
              .getString(context)
              .replaceAll('%1\$d', result.added.toString())
              .replaceAll('%2\$d', result.skipped.toString()),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(
      exploreViewModelProvider(widget.sourceUrl, _exploreUrl),
    );
    final notifier = ref.read(
      exploreViewModelProvider(widget.sourceUrl, _exploreUrl).notifier,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(_exploreName),
        actions: [
          // 已加载结果批量加入书架（对应上游 menu_add_loaded_books）
          IconButton(
            icon: const Icon(Icons.playlist_add),
            tooltip: 'add_loaded_books_to_bookshelf'.getString(context),
            onPressed: _addLoadedBooksToShelf,
          ),
          // 显示全部分类（对应上游 menu_show_explore_categories，
          // 仅从发现 Tab 进入时提供，与上游 isDiscoveryEntry 一致）
          if (widget.fromDiscovery)
            PopupMenuButton<String>(
              onSelected: (_) => _toggleShowCategories(),
              itemBuilder: (context) => [
                CheckedPopupMenuItem<String>(
                  value: 'show_explore_categories',
                  checked: _showCategories,
                  child: Text('show_explore_categories'.getString(context)),
                ),
              ],
            ),
        ],
      ),
      body: Column(
        children: [
          // 分类栏（对应上游 categoriesContainer，仅在发现入口且开关打开时显示）
          _buildCategoryBar(context),
          Expanded(child: _buildBody(state, notifier)),
        ],
      ),
    );
  }

  /// 列表主体：加载中 / 列表（对应上游 recyclerView + 各状态视图）
  ///
  /// 失败不单独占整页：原项目把错误交给 LoadMoreView，首屏失败时列表为空，
  /// 页脚成为列表里唯一一项，显示的仍是同一行「加载失败 点击查看详情」。
  Widget _buildBody(ExploreState state, ExploreViewModel notifier) {
    if (state.books.isEmpty && state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    // 原项目不支持下拉刷新，无 refreshLayout
    return ListView.builder(
      controller: _scrollController,
      itemCount: state.books.length + 1,
      itemBuilder: (context, index) {
        if (index == state.books.length) {
          // 加载更多状态指示器（对应原项目 LoadMoreView）
          return _buildLoadMoreIndicator(state);
        }

        final book = state.books[index];
        final isInShelf = notifier.isInBookshelf(book);

        // RepaintBoundary 隔离 item 渲染，对齐原项目 RecyclerView ViewHolder
        return RepaintBoundary(child: _buildBookCard(book, isInShelf));
      },
    );
  }

  /// 加载全部分类（对应上游 ExploreShowViewModel.loadCategories）
  ///
  /// 分类来自书源发现规则（`exploreUrl` 的 JS / JSON / 文本），与发现 Tab
  /// 用的是同一份缓存，不会重复请求。
  Future<void> _loadCategories() async {
    if (_loadingCategories || _categories.isNotEmpty) return;
    _loadingCategories = true;
    try {
      final source = await appDb.bookSourceDao.getBookSource(widget.sourceUrl);
      final kinds = await source?.exploreKinds() ?? const <ExploreKind>[];
      if (!mounted) return;
      setState(() {
        // 上游只保留 url 类型且地址非空的项，并过滤脚本报错项
        _categories = kinds
            .where(
              (kind) =>
                  !kind.isButton &&
                  (kind.url ?? '').isNotEmpty &&
                  !kind.title.startsWith('ERROR:'),
            )
            .toList();
      });
    } catch (e) {
      AppLog().put('加载发现分类失败\n$e', error: e);
    } finally {
      _loadingCategories = false;
    }
  }

  /// 切换分类（对应上游 switchCategory：回到第 1 页并重新请求）
  void _switchCategory(ExploreKind kind) {
    final url = kind.url;
    if (url == null || url.isEmpty || url == _exploreUrl) return;
    setState(() {
      _exploreUrl = url;
      _exploreName = kind.title;
    });
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    // 分类换了 provider 也换了实例，需要单独初始化
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref
            .read(
              exploreViewModelProvider(widget.sourceUrl, _exploreUrl).notifier,
            )
            .init(_exploreName),
      );
    });
  }

  /// 切换「显示全部分类」（对应上游 menu_show_explore_categories）
  void _toggleShowCategories() {
    setState(() {
      _showCategories = !_showCategories;
      AppConfig.instance.showExploreCategories = _showCategories;
    });
    if (_showCategories) {
      unawaited(_loadCategories());
    }
  }

  /// 分类栏（对应上游 categoriesContainer）
  ///
  /// 上游用 TabLayout：把分类固定切成最多 3 行、每行横向滚动（splitExploreCategoryRows）。
  /// 桌面端窗口宽度可任意拉伸，且鼠标拖动不支持横向滚动，照搬会出现「行尾留白」
  /// 和「窗口变窄后标签被裁掉」。这里改成流式换行：按可用宽度自动排布，
  /// 窗口变窄就多占几行，标签始终可见。
  Widget _buildCategoryBar(BuildContext context) {
    if (!widget.fromDiscovery || !_showCategories || _categories.isEmpty) {
      return const SizedBox.shrink();
    }
    final accent = Theme.of(context).colorScheme.primary;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: _categoryBarMaxHeight),
      // 分类多到超过 3 行时这里要竖向滚动，桌面端同样需要放开鼠标拖动
      child: MouseDragScroll(
        child: SingleChildScrollView(
          child: Wrap(
            children: [
              for (final kind in _categories) _buildCategoryTab(kind, accent),
            ],
          ),
        ),
      ),
    );
  }

  /// 分类栏最高 3 行（每行 40），超出后竖向滚动，避免把书籍列表挤没
  static const double _categoryBarMaxHeight = 120;

  /// 单个分类标签（对应上游 TabLayout 的 tab + 选中下划线）
  Widget _buildCategoryTab(ExploreKind kind, Color accent) {
    final selected = kind.url == _exploreUrl;
    return InkWell(
      onTap: () => _switchCategory(kind),
      child: Container(
        height: 40,
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? accent : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        // 宽度必须收缩到文字宽度：Container 的 alignment 在有界约束下会
        // 撑满整行，Wrap 就变成「每行一个标签」。widthFactor: 1 收缩到子级宽度。
        child: Center(
          widthFactor: 1,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              kind.title,
              // 极窄窗口下单个标签也不许撑破一行
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                color: selected
                    ? accent
                    : Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 构建加载更多状态指示器（对应原项目 LoadMoreView）
  Widget _buildLoadMoreIndicator(ExploreState state) {
    switch (state.loadMoreStatus) {
      case LoadMoreStatus.loading:
        return const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        );
      case LoadMoreStatus.noMore:
        // 对齐上游 upData：列表为空显示「空」，否则显示「我是有底线的」
        return _buildFooterText(
          state.books.isEmpty
              ? 'empty'.getString(context)
              : 'bottom_line'.getString(context),
        );
      case LoadMoreStatus.error:
        return _buildErrorFooter();
      case LoadMoreStatus.hasMore:
        // 对齐上游 LoadMoreView：页脚可点击强制加载（桌面端滚轮到底
        // 不一定触发滚动监听，点击是更明确的入口）。
        return _buildFooterText(
          'pull_up_load_more'.getString(context),
          onTap: _loadMore,
        );
    }
  }

  /// 页脚文本（对应原项目 view_load_more.xml 的 tv_text）
  ///
  /// 原文案：14sp、次要色、水平居中、singleLine、带点击涟漪。
  Widget _buildFooterText(String text, {VoidCallback? onTap}) {
    final color =
        Theme.of(context).textTheme.bodyMedium?.color?.withValues(alpha: 0.6) ??
        Theme.of(context).hintColor;
    final content = Padding(
      // 对应原项目 tv_text 的 padding=10dp
      padding: const EdgeInsets.all(10),
      child: Text(
        text,
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 14, color: color),
      ),
    );
    if (onTap == null) return content;
    return InkWell(onTap: onTap, child: content);
  }

  /// 加载失败的页脚（对应原项目 LoadMoreView.error）
  ///
  /// 原文案是 `error_load_msg`（`加载失败\n%s`）传入「点击查看详情」；
  /// tv_text 设了 singleLine，换行显示为空格，故这里也压成一行。
  Widget _buildErrorFooter() {
    return _buildFooterText(_loadErrorText(), onTap: _showLoadErrorDialog);
  }

  /// 页脚错误文案
  String _loadErrorText() => 'error_load_msg'
      .getString(context)
      .replaceAll('%s', 'click_to_view_details'.getString(context))
      .replaceAll('\n', ' ');

  /// 错误详情弹窗（对应原项目 LoadMoreView.showErrorDialog）
  ///
  /// 标题「错误」、正文为完整错误，按钮「重试」重新请求当前页；
  /// 弹窗可点外部关闭（与原项目 alert 默认行为一致）。
  Future<void> _showLoadErrorDialog() async {
    final notifier = ref.read(
      exploreViewModelProvider(widget.sourceUrl, _exploreUrl).notifier,
    );
    final error = ref
        .read(exploreViewModelProvider(widget.sourceUrl, _exploreUrl))
        .error;
    final retry = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('error'.getString(ctx)),
        content: SingleChildScrollView(child: SelectableText(error ?? '')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('retry'.getString(ctx)),
          ),
        ],
      ),
    );
    if (retry == true && mounted) {
      unawaited(notifier.explore());
    }
  }

  /// 构建书籍列表项（对应原项目 item_search.xml + ExploreShowAdapter.bind）
  Widget _buildBookCard(SearchBook book, bool isInShelf) {
    final kindList = book.getKindList();

    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => BookInfoActivity(
              name: book.name,
              author: book.author,
              bookUrl: book.bookUrl,
            ),
          ),
        );
      },
      child: Padding(
        // 对应原项目 iv_cover 的 margin="8dp"
        padding: const EdgeInsets.all(8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 封面（对应原项目 CoverImageView iv_cover, 80x110dp, margin=8dp）
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                width: 80,
                height: 110,
                child: book.coverUrl != null && book.coverUrl!.isNotEmpty
                    ? RustNetworkImage(
                        imageUrl: book.coverUrl!,
                        fit: BoxFit.cover,
                        // 书源地址生成 Referer；图床/CDN 常校验它和 UA。
                        sourceOrigin: book.origin,
                        // 显示尺寸 80×110：按设备像素比限解码尺寸，
                        // 避免 1200×1800 原图（≈8MB/张）把 ImageCache 挤爆。
                        cacheWidth:
                            (80 * MediaQuery.devicePixelRatioOf(context))
                                .round(),
                        placeholder: (context, url) => ColoredBox(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHighest,
                          child: Icon(
                            Icons.book,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                        ),
                        errorWidget: (context, url, error) => ColoredBox(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHighest,
                          child: Icon(
                            Icons.book,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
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

            // 信息区域（对应原项目 LinearLayout，constraintLeft_toRightOf=iv_cover）
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 书名行（对应原项目 tv_name + iv_in_bookshelf）
                  // 原项目: iv_in_bookshelf 在 tv_name 左侧，8x8dp 绿色小圆点
                  // 原项目: tv_name constraintStart_toEndOf=iv_in_bookshelf
                  Row(
                    children: [
                      // 书架标记（对应原项目 CircleImageView iv_in_bookshelf, 8x8dp, 绿色小圆点）
                      if (isInShelf) ...[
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
                          book.name,
                          style: const TextStyle(fontSize: 16),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 3),

                  // 下方信息区域（对应原项目 LinearLayout，marginTop=3dp，包含作者/分类/最新章节/简介）
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 作者（对应原项目 tv_author, 12sp, lines=1, textColor=primaryText）
                      // 原项目使用 R.string.author_show 格式: "作者：%s"
                      Text(
                        'author_show'
                            .getString(context)
                            .replaceAll('%s', book.author),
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
                      if (book.latestChapterTitle != null &&
                          book.latestChapterTitle!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          'lasted_show'
                              .getString(context)
                              .replaceAll('%s', book.latestChapterTitle!),
                          style: const TextStyle(fontSize: 12),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],

                      // 简介（对应原项目 MultilineTextView tv_introduce, 12sp, match_parent 高度填满剩余空间）
                      // 原项目使用 SearchBook.trimIntro(context) 处理，格式: "简介：%s" 或 "简介：暂无简介"
                      if (book.intro != null && book.intro!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          book.trimIntro(
                            nullIntroText: 'intro_show_null'.getString(context),
                            introFormat: 'intro_show'.getString(context),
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
