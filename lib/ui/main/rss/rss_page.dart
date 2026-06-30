/// RSS 订阅页面 - 对应原 Android 项目的 RssFragment
library;

import 'dart:async';
import 'dart:collection';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'rss_view_model.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/rss_source.dart';
import 'package:legado_flutter/ui/rss/source/manage/rss_source_activity.dart';
import 'package:legado_flutter/ui/rss/source/edit/rss_source_edit_activity.dart';
import 'package:legado_flutter/ui/rss/read/read_rss_activity.dart';
import 'package:legado_flutter/ui/rss/article/rss_sort_activity.dart';
import 'package:legado_flutter/ui/rss/favorites/rss_favorites_activity.dart';
import 'package:legado_flutter/ui/rss/subscription/rule_sub_activity.dart';

/// RSS 订阅页面
///
/// 对应原项目 RssFragment
/// 布局：TitleBar（搜索栏 + 收藏/分组/设置按钮）+ 列表
class RssPage extends ConsumerStatefulWidget {
  const RssPage({super.key});

  @override
  ConsumerState<RssPage> createState() => _RssPageState();
}

class _RssPageState extends ConsumerState<RssPage> {
  /// 搜索关键词（对应原项目 searchView）
  String _searchKey = '';

  /// 分组列表（对应原项目 groups）
  final LinkedHashSet<String> _groups = LinkedHashSet<String>();

  /// 订阅源数据流订阅
  StreamSubscription<List<RssSource>>? _rssFlowJob;

  /// 分组数据流订阅
  StreamSubscription<List<String>>? _groupsFlowJob;

  /// 当前显示的订阅源列表
  List<RssSource> _sources = [];

  /// 搜索控制器
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  /// 布局模式（Flutter 优化：原项目仅列表布局）
  /// true - 网格视图（默认）；false - 列表视图
  bool _isGridView = true;

  @override
  void initState() {
    super.initState();
    _isGridView = AppConfig.instance.rssSourceLayout == 0;
    _initGroupData();
    _upRssFlowJob();
  }

  @override
  void dispose() {
    _rssFlowJob?.cancel();
    _groupsFlowJob?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  /// 初始化分组数据（对应原项目 initGroupData Line 140-155）
  void _initGroupData() {
    _groupsFlowJob?.cancel();
    _groupsFlowJob = appDb.rssSourceDao.flowEnabledGroups().listen((groups) {
      if (mounted) {
        setState(() {
          _groups.clear();
          _groups.addAll(groups);
        });
      }
    });
  }

  /// 更新 RSS 数据流（对应原项目 upRssFlowJob Line 157-178）
  void _upRssFlowJob([String? searchKey]) {
    _rssFlowJob?.cancel();

    Stream<List<RssSource>> stream;
    if (searchKey == null || searchKey.isEmpty) {
      stream = appDb.rssSourceDao.flowEnabled();
    } else if (searchKey.startsWith('group:')) {
      final key = searchKey.substring('group:'.length);
      stream = appDb.rssSourceDao.flowEnabledByGroup(key);
    } else {
      stream = appDb.rssSourceDao.flowEnabledSearch(searchKey);
    }

    _rssFlowJob = stream.listen((sources) {
      if (mounted) {
        setState(() {
          _sources = sources;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final notifier = ref.read(rssViewModelProvider.notifier);
    final theme = Theme.of(context);

    // 对应原项目 view_search.xml: 圆角半透明背景搜索栏
    final searchBgColor = theme.brightness == Brightness.dark
        ? Colors.white.withValues(alpha: 0.1)
        : Colors.black.withValues(alpha: 0.05);

    return Scaffold(
      appBar: AppBar(
        // 对应原项目 TitleBar: 标题 + 搜索栏嵌入
        title: SizedBox(
          height: 30,
          // 对应原项目 bg_searchview: 圆角35dp半透明背景
          child: TextField(
            controller: _searchController,
            focusNode: _searchFocusNode,
            decoration: InputDecoration(
              // 对应原项目 queryHint = "订阅"
              hintText: '订阅',
              // 原项目 SearchView 通过 android:theme="?attr/actionBarStyle" 继承 ActionBar 主题色
              // Flutter AppBarTheme.foregroundColor 不会被嵌套 TextField 继承,显式设置白色保证对比度
              hintStyle: TextStyle(
                fontSize: 14,
                color: Colors.white.withValues(alpha: 0.6),
              ),
              // 对应原项目 searchHintIcon = ic_search_hint
              prefixIcon: Icon(Icons.search, size: 16, color: Colors.white.withValues(alpha: 0.7)),
              prefixIconConstraints: const BoxConstraints(
                minWidth: 28,
                minHeight: 0,
              ),
              suffixIcon: _searchKey.isNotEmpty
                  ? GestureDetector(
                      onTap: () {
                        _searchController.clear();
                        _searchKey = '';
                        _upRssFlowJob();
                      },
                      child: Icon(Icons.clear, size: 16, color: Colors.white.withValues(alpha: 0.7)),
                    )
                  : null,
              suffixIconConstraints: const BoxConstraints(
                minWidth: 28,
                minHeight: 0,
              ),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 0),
              filled: true,
              fillColor: searchBgColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(35),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(35),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(35),
                borderSide: BorderSide.none,
              ),
            ),
            style: TextStyle(fontSize: 14, color: Colors.white),
            onChanged: (value) {
              _searchKey = value;
              _upRssFlowJob(value);
            },
          ),
        ),
        actions: [
          // 布局切换按钮（Flutter 优化：原项目无此功能）
          IconButton(
            icon: Icon(_isGridView ? Icons.view_list : Icons.grid_view),
            tooltip: _isGridView ? '切换为列表' : '切换为网格',
            onPressed: () {
              setState(() {
                _isGridView = !_isGridView;
                AppConfig.instance.rssSourceLayout = _isGridView ? 0 : 1;
              });
            },
          ),
          // 收藏按钮（对应原项目 menu_rss_star: ic_star, showAsAction=always）
          IconButton(
            icon: const Icon(Icons.star),
            tooltip: '收藏',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const RssFavoritesActivity()),
              );
            },
          ),
          // 分组按钮（对应原项目 menu_group: ic_groups, 带子菜单）
          PopupMenuButton<String>(
            icon: const Icon(Icons.group),
            tooltip: '分组',
            onSelected: (value) {
              _searchController.text = value;
              _searchKey = value;
              _upRssFlowJob(value);
            },
            itemBuilder: (context) {
              return _groups.map((group) {
                return PopupMenuItem<String>(
                  value: 'group:$group',
                  child: Text(group),
                );
              }).toList();
            },
          ),
          // 设置按钮（对应原项目 menu_rss_config: ic_settings, 打开 RssSourceActivity）
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: '设置',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const RssSourceActivity()),
              );
            },
          ),
        ],
      ),
      // 对应原项目 RecyclerView + LinearLayoutManager（列表布局）
      // Flutter 优化：支持网格/列表切换（原项目仅列表布局）
      body: _isGridView
          ? _buildGridView(notifier)
          : _buildListView(notifier),
    );
  }

  /// 构建列表视图（对应原项目 RecyclerView + LinearLayoutManager）
  Widget _buildListView(RssViewModel notifier) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _sources.length + 1, // +1 为规则订阅入口
      itemBuilder: (context, index) {
        // 规则订阅入口（对应原项目 initRecyclerView 中的 addHeaderView Line 129-137）
        if (index == 0) {
          return _buildRuleSubEntry();
        }

        final source = _sources[index - 1];
        return RepaintBoundary(
          child: _buildRssSourceItem(source, notifier),
        );
      },
    );
  }

  /// 构建网格视图（Flutter 优化：原项目无此功能）
  Widget _buildGridView(RssViewModel notifier) {
    return CustomScrollView(
      slivers: [
        // 规则订阅入口（对应原项目 addHeaderView）
        SliverToBoxAdapter(child: _buildRuleSubEntry()),
        const SliverPadding(padding: EdgeInsets.only(top: 4)),
        // 订阅源网格
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 120,
              childAspectRatio: 0.85,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final source = _sources[index];
                return RepaintBoundary(
                  child: _buildRssSourceGridItem(source, notifier),
                );
              },
              childCount: _sources.length,
            ),
          ),
        ),
      ],
    );
  }

  /// 构建订阅源网格项（Flutter 优化：原项目无此功能）
  Widget _buildRssSourceGridItem(RssSource source, RssViewModel notifier) {
    return GestureDetector(
      onLongPressStart: (details) =>
          _showItemMenu(source, notifier, details.globalPosition),
      behavior: HitTestBehavior.translucent,
      child: InkWell(
        onTap: () => _openRss(source, notifier),
        child: Card(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // 图标（对应原项目 ivIcon: 加载 sourceIcon，默认 image_rss）
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: source.sourceIcon.isNotEmpty
                      ? Image.network(
                          source.sourceIcon,
                          cacheWidth: 80,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.rss_feed,
                            size: 24,
                            color: Colors.grey,
                          ),
                        )
                      : const Icon(Icons.rss_feed, size: 24, color: Colors.grey),
                ),
              ),
              const SizedBox(height: 8),
              // 名称（对应原项目 tvName，网格模式最多2行）
              Text(
                source.sourceName,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  color: source.enabled ? null : Colors.grey,
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  /// 构建规则订阅入口（对应原项目 addHeaderView Line 129-137）
  /// 原项目使用 ItemRssBinding 布局：图标(image_legado) + 名称(规则订阅)
  /// 列表项横向布局：图标在左，名称在右
  Widget _buildRuleSubEntry() {
    return InkWell(
      onTap: () {
        Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const RuleSubActivity()));
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            // 图标（对应原项目 ivIcon: image_legado）
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
              ),
              child: const Icon(Icons.subscriptions, size: 24),
            ),
            const SizedBox(width: 16),
            // 名称（对应原项目 tvName: 规则订阅）
            const Expanded(
              child: Text(
                '规则订阅',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 15),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建订阅源列表项
  ///
  /// 对应原项目 RssAdapter + ItemRssBinding
  /// 列表项横向布局：图标在左（40x40，圆角8dp），名称在右（最多1行，15sp）
  /// 长按弹出菜单（对应原项目 rss_main_item.xml: 置顶/编辑/禁用/删除）
  Widget _buildRssSourceItem(RssSource source, RssViewModel notifier) {
    return GestureDetector(
      onLongPressStart: (details) =>
          _showItemMenu(source, notifier, details.globalPosition),
      behavior: HitTestBehavior.translucent,
      child: InkWell(
        onTap: () => _openRss(source, notifier),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              // 图标（对应原项目 ivIcon: 加载 sourceIcon，默认 image_rss）
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: source.sourceIcon.isNotEmpty
                      ? Image.network(
                          source.sourceIcon,
                          cacheWidth: 80,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.rss_feed,
                            size: 24,
                            color: Colors.grey,
                          ),
                        )
                      : const Icon(Icons.rss_feed, size: 24, color: Colors.grey),
                ),
              ),
              const SizedBox(width: 16),
              // 名称（对应原项目 tvName: 最多1行，15sp）
              Expanded(
                child: Text(
                  source.sourceName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    color: source.enabled ? null : Colors.grey,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 显示长按菜单（对应原项目 RssAdapter.showMenu + rss_main_item.xml）
  /// 使用长按位置定位菜单，使菜单显示在项目附近
  void _showItemMenu(
      RssSource source, RssViewModel notifier, Offset position) {
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox;
    final RelativeRect relativeRect = RelativeRect.fromRect(
      Rect.fromPoints(position, position),
      Offset.zero & overlay.size,
    );
    showMenu<String>(
      context: context,
      position: relativeRect,
      items: [
        // 置顶（对应原项目 menu_top）
        const PopupMenuItem(value: 'top', child: Text('置顶')),
        // 编辑（对应原项目 menu_edit）
        const PopupMenuItem(value: 'edit', child: Text('编辑')),
        // 禁用（对应原项目 menu_disable）
        const PopupMenuItem(value: 'disable', child: Text('禁用')),
        // 删除（对应原项目 menu_del）
        const PopupMenuItem(value: 'delete', child: Text('删除')),
      ],
    ).then((value) {
      if (value == null || !mounted) return;
      switch (value) {
        case 'top':
          notifier.topSource([source]);
          break;
        case 'edit':
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  RssSourceEditActivity(sourceUrl: source.sourceUrl),
            ),
          );
          break;
        case 'disable':
          notifier.disable(source);
          break;
        case 'delete':
          _showDeleteConfirmDialog(source, notifier);
          break;
      }
    });
  }

  /// 显示删除确认对话框
  Future<void> _showDeleteConfirmDialog(
    RssSource source,
    RssViewModel notifier,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('删除'),
        content: Text('确定要删除\n${source.sourceName}吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await notifier.del([source]);
      // 删除后手动从列表移除，避免 Drift 嵌套事务导致流不自动触发 UI 更新
      if (mounted) {
        setState(() {
          _sources.removeWhere((s) => s.sourceUrl == source.sourceUrl);
        });
      }
    }
  }

  /// 打开订阅源
  ///
  /// 对应原项目: RssFragment.openRss(rssSource: RssSource)
  Future<void> _openRss(RssSource source, RssViewModel notifier) async {
    if (source.singleUrl) {
      final url = await notifier.getSingleUrl(source);

      if (!mounted) return;

      if (url != null && url.isNotEmpty) {
        if (url.startsWith('http')) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  ReadRssActivity(title: source.sourceName, origin: url),
            ),
          );
        } else {
          await _openExternalUrl(url);
        }
      }
    } else {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => RssSortActivity(url: source.sourceUrl),
        ),
      );
    }
  }

  /// 打开外部 URL
  Future<void> _openExternalUrl(String url) async {
    try {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('无法打开 URL: $url')));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('打开 URL 失败: $e')));
    }
  }
}
