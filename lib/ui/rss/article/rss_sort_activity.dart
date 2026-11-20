/// RSS 排序页面 - 对应原项目的 RssSortActivity.kt
library;

import 'package:legava/helpers/source/source_login_visibility.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/data/entities/rss_source.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/helpers/source/rss_source_extensions.dart';
import 'package:legava/ui/login/source_login_activity.dart';
import 'package:legava/ui/rss/article/rss_articles_screen.dart';
import 'package:legava/ui/rss/article/rss_sort_view_model.dart';
import 'package:legava/ui/rss/article/read_record_dialog.dart';
import 'package:legava/ui/rss/read/read_rss_activity.dart';
import 'package:legava/ui/rss/source/edit/rss_source_edit_activity.dart';
import 'package:legava/ui/widget/dialog/variable_dialog.dart';
import 'package:legava/ui/widget/mouse_drag_scroll.dart';
import 'package:legava/data/entities/rss_article.dart';
import 'package:legava/helpers/rss/rss_video_url_resolver.dart';
import 'package:legava/ui/video/video_player_activity.dart';

/// RSS 排序页面
class RssSortActivity extends ConsumerStatefulWidget {
  final String url;

  const RssSortActivity({super.key, required this.url});

  @override
  ConsumerState<RssSortActivity> createState() => _RssSortActivityState();
}

class _RssSortActivityState extends ConsumerState<RssSortActivity>
        // 用 TickerProviderStateMixin 而非 SingleTickerProviderStateMixin：
        // 本页的 TabController 会随排序列表变化而重建，每次重建都会创建新的
        // Ticker，Single 版本不允许多个 Ticker，会抛
        // "multiple tickers were created"。
        with
        TickerProviderStateMixin {
  // 改为 nullable 避免 LateInitializationError（dispose 时可能未初始化）
  TabController? _tabController;
  List<Pair<String, String>> _sortList = [];

  /// 待释放的旧 TabController
  ///
  /// 源切换的那一帧不能直接 dispose —— 旧 controller 此刻仍被 TabBar 持有，
  /// 立即释放会触发 "A TabController was used after being disposed"。
  /// 故先暂存，等 _upFragments 建好新 controller、旧的不在控件树中后再释放。
  TabController? _staleController;

  /// _sortList 是为哪个源加载的
  ///
  /// 仅用 `_sortList.isEmpty` 判断「是否需要加载分类」是不够的：
  /// rssSortViewModelProvider(widget.url) 是 keepAlive，而 initData 查库是异步的，
  /// 进入**新源**页面时 state.rssSource 仍是上一个源。build 会据此先把旧源的
  /// 分类载入 _sortList 并建好 TabController；等 initData 完成后判空已不成立，
  /// 分类不再重载 —— 于是分类条与各分类的文章页都残留上一个源，
  /// 而文章按新源 origin 查询为空，表现为「整个页面是旧的、取不到数据」。
  String? _sortListSourceUrl;

  @override
  void initState() {
    super.initState();
    // 初始化 ViewModel
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(
        ref.read(rssSortViewModelProvider(widget.url).notifier).initData(),
      );
    });
  }

  @override
  void dispose() {
    _tabController?.dispose();
    _staleController?.dispose();
    super.dispose();
  }

  /// 更新 Fragment（标签页）（对应原项目 Line 101-114）
  Future<void> _upFragments() async {
    final state = ref.read(rssSortViewModelProvider(widget.url));
    final rssSource = state.rssSource;

    if (rssSource == null) return;

    // 解析分类列表（对应原项目 Line 103-106）
    final sortUrls = await RssSourceExtensions.sortUrls(
      rssSource,
      jsExecutor: (js) async => (await rssSource.evalJSAsync(js))?.toString(),
    );

    if (!mounted) return;

    // 释放旧的 TabController 避免泄漏（对应原项目重新创建 adapter）
    final oldController = _tabController;
    setState(() {
      _sortList = sortUrls
          .map((entry) => Pair(entry.key, entry.value))
          .toList();
      // 记录这批分类属于哪个源，供 build 判断是否需要重载
      _sortListSourceUrl = rssSource.sourceUrl;
      if (_sortList.isNotEmpty) {
        // 注意：此处**不能**先 dispose 旧 controller。
        // 列表刷新发生在 build 期间，旧的 controller 此刻仍被 TabBar 持有，
        // 提前 dispose 会触发 "A TabController was used after being disposed"。
        // 旧 controller 交由下一次 dispose() 前的替换统一处理，
        // 配合 TickerProviderStateMixin 已可避免 multiple tickers 报错。
        _tabController = TabController(length: _sortList.length, vsync: this);
      } else {
        _tabController = null;
      }
    });
    oldController?.dispose();
    // 源切换时暂存的旧 controller：此时已不在控件树中，可安全释放
    _staleController?.dispose();
    _staleController = null;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(rssSortViewModelProvider(widget.url));

    // 源切换（含首次进入）后加载分类列表。
    //
    // 判据是「_sortList 是否为当前源加载的」而非「_sortList 是否为空」，
    // 原因见 _sortListSourceUrl 的注释：判空会在源切换时漏判，
    // 导致整个页面残留上一个源。
    final sourceUrl = state.rssSource?.sourceUrl;
    if (sourceUrl != null && sourceUrl != _sortListSourceUrl) {
      // 立即置位，避免每帧重复触发加载
      _sortListSourceUrl = sourceUrl;
      if (_sortList.isNotEmpty || _tabController != null) {
        // 先清空再重载，防止本帧及后续帧继续渲染上一个源的分类与文章页
        _staleController = _tabController;
        _sortList = [];
        _tabController = null;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_upFragments());
      });
    }

    final tabController = _tabController;
    return Scaffold(
      appBar: AppBar(
        title: Text(state.title),
        bottom: _sortList.length > 1 && tabController != null
            ? MouseDragScrollTabBar(
                child: TabBar(
                  controller: tabController,
                  isScrollable: true,
                  // 对齐原项目 RssSortActivity.kt:48:
                  //   binding.tabLayout.setSelectedTabIndicatorColor(accentColor)
                  indicatorColor: Color(ThemeConfig.getAccentColor()),
                  // 原先未指定 labelColor，文字色取主题默认值，在部分主题下
                  // 与 AppBar 背景接近、几乎融为一体。这里显式使用 AppBar 的
                  // 前景色（与标题一致、必定可读），未选中项用透明度区分。
                  labelColor:
                      Theme.of(context).appBarTheme.foregroundColor ??
                      Colors.white,
                  unselectedLabelColor:
                      (Theme.of(context).appBarTheme.foregroundColor ??
                              Colors.white)
                          .withValues(alpha: 0.7),
                  tabs: _sortList.map((pair) => Tab(text: pair.first)).toList(),
                ),
              )
            : null,
        actions: [
          // 更多菜单（对应原项目 rss_articles.xml，所有菜单项 showAsAction="never"）
          PopupMenuButton<String>(
            // 必须显式指定：PopupMenuButton 不会继承 AppBar 的 iconTheme，
            // 未设置时图标取默认色（黑），与同排其它按钮（白）不一致。
            iconColor: Theme.of(context).appBarTheme.foregroundColor,
            onSelected: _onMenuSelected,
            itemBuilder: (context) => [
              if (hasLoginConfig(state.rssSource?.loginUrl))
                PopupMenuItem(
                  value: 'login',
                  child: Text('login'.getString(context)),
                ),
              // 订阅源搜索（仅配置了 searchUrl 的源显示）
              if (state.rssSource?.searchUrl != null &&
                  state.rssSource!.searchUrl!.trim().isNotEmpty)
                PopupMenuItem(
                  value: 'search',
                  child: Text('search'.getString(context)),
                ),
              PopupMenuItem(
                value: 'refresh_sort',
                child: Text('refresh_sort'.getString(context)),
              ),
              PopupMenuItem(
                value: 'set_variable',
                child: Text('set_source_variable'.getString(context)),
              ),
              PopupMenuItem(
                value: 'edit_source',
                child: Text('edit_source'.getString(context)),
              ),
              PopupMenuItem(
                value: 'switch_layout',
                child: Text('switchLayout'.getString(context)),
              ),
              PopupMenuItem(
                value: 'read_record',
                child: Text('read_record'.getString(context)),
              ),
              // R.string.clear = "清除"
              PopupMenuItem(
                value: 'clear_articles',
                child: Text('clear'.getString(context)),
              ),
            ],
          ),
        ],
      ),
      body: _sortList.isNotEmpty && tabController != null
          ? TabBarView(
              controller: tabController,
              children: _sortList.map((pair) {
                return RssArticlesScreen(
                  sortName: pair.first,
                  sortUrl: pair.second,
                  isGridLayout: state.isGridLayout,
                  rssSource: state.rssSource,
                );
              }).toList(),
            )
          : const Center(child: CircularProgressIndicator()),
    );
  }

  /// 菜单选择（对应原项目 Line 68-98）
  /// 弹出输入框收集搜索关键词（对应上游 RSS 搜索入口）
  Future<String?> _askKeyword() async {
    final controller = TextEditingController();
    try {
      return await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('search'.getString(dialogContext)),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: InputDecoration(
              hintText: 'search'.getString(dialogContext),
            ),
            onSubmitted: (v) => Navigator.of(dialogContext).pop(v),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text('cancel'.getString(dialogContext)),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(controller.text),
              child: Text('ok'.getString(dialogContext)),
            ),
          ],
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  Future<void> _onMenuSelected(String value) async {
    final notifier = ref.read(rssSortViewModelProvider(widget.url).notifier);
    final state = ref.read(rssSortViewModelProvider(widget.url));

    switch (value) {
      case 'search':
        // 订阅源搜索（对应上游 Rss 的 searchUrl + key）
        final rssSource = state.rssSource;
        final searchUrl = rssSource?.searchUrl;
        if (rssSource == null ||
            searchUrl == null ||
            searchUrl.trim().isEmpty) {
          return;
        }
        final keyword = await _askKeyword();
        if (keyword == null || keyword.trim().isEmpty) return;
        if (!mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => Scaffold(
              appBar: AppBar(
                title: Text('${'search'.getString(context)}: $keyword'),
              ),
              body: RssArticlesScreen(
                sortName: 'search'.getString(context),
                sortUrl: searchUrl,
                rssSource: rssSource,
                keyword: keyword.trim(),
                isGridLayout: rssSource.articleStyle == 2,
              ),
            ),
          ),
        );
        break;

      case 'login':
        // 登录（对应原项目 Line 70-73）
        if (!mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => SourceLoginActivity(
              sourceType: 'rssSource',
              sourceKey: state.rssSource?.sourceUrl ?? '',
            ),
          ),
        );
        break;

      case 'refresh_sort':
        // 刷新分类（对应原项目 Line 75）
        await notifier.clearSortCache();
        await _upFragments();
        break;

      case 'set_variable':
        // 设置源变量（对应原项目 Line 76, 116-135）
        final rssSource = state.rssSource;
        if (rssSource == null) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('source_not_exist'.getString(context))),
          );
          return;
        }

        if (!mounted) return;

        // 获取变量值
        final variableValue = rssSource.getVariable();

        unawaited(
          showDialog(
            context: context,
            builder: (context) => VariableDialog(
              title: 'set_source_variable'.getString(context),
              variableKey: rssSource.getKey(),
              variable: variableValue,
              comment: 'source_variable_js_hint'.getString(context),
              callback: _VariableDialogCallbackImpl(rssSource),
            ),
          ),
        );
        break;

      case 'edit_source':
        // 跳转到编辑页面（对应原项目 Line 77-81）
        final sourceUrl = state.rssSource?.sourceUrl;
        if (sourceUrl == null || sourceUrl.isEmpty) return;

        if (!mounted) return;
        final navigator = Navigator.of(context);
        final messenger = ScaffoldMessenger.of(context);
        // 提前捕获本地化字符串，避免 async 后使用 BuildContext
        final sourceUpdatedMsg = 'source_updated'.getString(context);

        final result = await navigator.push(
          MaterialPageRoute(
            builder: (context) => RssSourceEditActivity(sourceUrl: sourceUrl),
          ),
        );

        if (result == true && mounted) {
          // 重新初始化数据并更新分类列表
          await notifier.initData();
          await _upFragments();
          messenger.showSnackBar(SnackBar(content: Text(sourceUpdatedMsg)));
        }
        break;

      case 'read_record':
        // 阅读记录（对应上游 showDialogFragment(ReadRecordDialog(sourceUrl))）
        // 传 origin 后只显示/清空本源记录，避免误删其它源。
        if (!mounted) return;
        unawaited(
          showDialog(
            context: context,
            builder: (_) => ReadRecordDialog(
              origin: state.rssSource?.sourceUrl ?? '',
              onRecordTap: (record) {
                final article = record.toRssArticle();
                // 上游 ReadRss.kt：视频历史项(type==2)直接跳播放器
                if (article.type == 2) {
                  unawaited(_openVideoRecord(article));
                  return;
                }
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ReadRssActivity(
                      origin: article.origin,
                      link: article.link,
                      title: article.title,
                    ),
                  ),
                );
              },
            ),
          ),
        );
        break;

      case 'switch_layout':
        // 切换布局（对应原项目 Line 89-92）
        unawaited(notifier.switchLayout());
        await _upFragments();
        break;

      case 'clear_articles':
        // 清除文章（对应原项目 Line 83-87）
        await notifier.clearArticles();
        break;
    }
  }

  /// 视频历史项：按 ruleContent 联网解析直链后打开播放器
  Future<void> _openVideoRecord(RssArticle article) async {
    final source = ref.read(rssSortViewModelProvider(widget.url)).rssSource;
    final directUrl = await RssVideoUrlResolver.resolveWithContent(
      article,
      source,
    );
    if (!mounted) return;
    if (directUrl == null) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ReadRssActivity(
            origin: article.origin,
            link: article.link,
            title: article.title,
          ),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VideoPlayerActivity(
          bookUrl: article.link,
          origin: article.origin,
          record: article.link,
          directUrl: directUrl,
          videoTitle: article.title,
        ),
      ),
    );
  }
}

/// 简单的 Pair 类
class Pair<A, B> {
  final A first;
  final B second;

  const Pair(this.first, this.second);
}

/// VariableDialog 回调实现
class _VariableDialogCallbackImpl implements VariableDialogCallback {
  final RssSource rssSource;

  _VariableDialogCallbackImpl(this.rssSource);

  @override
  void setVariable(String key, String? variable) {
    rssSource.setVariable(variable);
  }
}
