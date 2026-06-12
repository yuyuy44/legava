/// RSS 订阅页面 - 对应原 Android 项目的 RssFragment
library;

import 'dart:async';
import 'dart:collection';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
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

  /// RSS 源数据流订阅
  StreamSubscription<List<RssSource>>? _rssFlowJob;

  /// 分组数据流订阅
  StreamSubscription<List<String>>? _groupsFlowJob;

  /// 当前显示的 RSS 源列表
  List<RssSource> _sources = [];

  /// 搜索控制器
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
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
              hintStyle: const TextStyle(fontSize: 14),
              // 对应原项目 searchHintIcon = ic_search_hint
              prefixIcon: const Icon(Icons.search, size: 16),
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
                      child: const Icon(Icons.clear, size: 16),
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
            style: const TextStyle(fontSize: 14),
            onChanged: (value) {
              _searchKey = value;
              _upRssFlowJob(value);
            },
          ),
        ),
        actions: [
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
      body: GridView.builder(
        padding: const EdgeInsets.all(8),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 4, // 对应原项目 spanCount=4
          mainAxisExtent: 120, // 固定条目高度
        ),
        itemCount: _sources.length + 1, // +1 为规则订阅入口
        itemBuilder: (context, index) {
          // 规则订阅入口（对应原项目 initRecyclerView 中的 addHeaderView Line 129-137）
          if (index == 0) {
            return _buildRuleSubEntry();
          }

          final source = _sources[index - 1];
          return _buildRssSourceItem(source, notifier);
        },
      ),
    );
  }

  /// 构建规则订阅入口（对应原项目 addHeaderView Line 129-137）
  /// 原项目使用 ItemRssBinding 布局：图标(image_legado) + 名称(规则订阅)
  /// 纵向布局：图标居中在上，名称居中在下
  Widget _buildRuleSubEntry() {
    return InkWell(
      onTap: () {
        Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const RuleSubActivity()));
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // 图标（对应原项目 ivIcon: image_legado）
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
              ),
              child: const Icon(Icons.subscriptions, size: 28),
            ),
            const SizedBox(height: 8),
            // 名称（对应原项目 tvName: 规则订阅）
            const Flexible(
              child: Text(
                '规则订阅',
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建 RSS 源列表项
  ///
  /// 对应原项目 RssAdapter + ItemRssBinding
  /// 纵向布局：图标居中在上（50x50，圆角12dp），名称居中在下（最多2行，13sp）
  /// 长按弹出菜单（对应原项目 rss_main_item.xml: 置顶/编辑/禁用/删除）
  Widget _buildRssSourceItem(RssSource source, RssViewModel notifier) {
    return InkWell(
      onTap: () => _openRss(source, notifier),
      onLongPress: () => _showItemMenu(source, notifier),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // 图标（对应原项目 ivIcon: 50x50dp，圆角12dp，加载 sourceIcon，默认 image_rss）
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 50,
                height: 50,
                child: source.sourceIcon.isNotEmpty
                    ? Image.network(
                        source.sourceIcon,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.rss_feed,
                          size: 28,
                          color: Colors.grey,
                        ),
                      )
                    : const Icon(Icons.rss_feed, size: 28, color: Colors.grey),
              ),
            ),
            const SizedBox(height: 8),
            // 名称（对应原项目 tvName: 居中，最多2行，13sp）
            Flexible(
              child: Text(
                source.sourceName,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  color: source.enabled ? null : Colors.grey,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 显示长按菜单（对应原项目 RssAdapter.showMenu + rss_main_item.xml）
  void _showItemMenu(RssSource source, RssViewModel notifier) {
    showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        MediaQuery.of(context).size.width,
        0,
        0,
        0,
      ),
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
    }
  }

  /// 打开 RSS 源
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
