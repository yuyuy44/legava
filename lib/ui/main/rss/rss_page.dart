/// RSS 订阅页面 - 对应原 Android 项目的 RssFragment
library;

import 'dart:async';
import 'dart:collection';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart'; // launchUrl
import 'rss_view_model.dart';
import 'package:legado_flutter/data/app_database.dart'; // appDb
import 'package:legado_flutter/data/entities/rss_source.dart'; // RssSource
import 'package:legado_flutter/ui/rss/source/manage/rss_source_activity.dart'; // RssSourceActivity
import 'package:legado_flutter/ui/rss/read/read_rss_activity.dart'; // ReadRssActivity
import 'package:legado_flutter/ui/rss/article/rss_sort_activity.dart'; // RssSortActivity
import 'package:legado_flutter/ui/rss/favorites/rss_favorites_activity.dart'; // RssFavoritesActivity
import 'package:legado_flutter/ui/rss/subscription/rule_sub_activity.dart'; // RuleSubActivity

/// RSS 订阅页面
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
      // 无搜索关键词：显示所有启用的源
      stream = appDb.rssSourceDao.flowEnabled();
    } else if (searchKey.startsWith('group:')) {
      // group: 前缀：按分组搜索（对应原项目 Line 162-164）
      final key = searchKey.substring('group:'.length);
      stream = appDb.rssSourceDao.flowEnabledByGroup(key);
    } else {
      // 普通搜索（对应原项目 Line 167）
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('订阅'),
        actions: [
          // 分组菜单（对应原项目 menu_group Line 81-84）
          PopupMenuButton<String>(
            icon: const Icon(Icons.group),
            itemBuilder: (context) {
              return [
                ..._groups.map((group) {
                  return PopupMenuItem<String>(
                    value: 'group:$group',
                    child: Text(group),
                  );
                }),
                if (_groups.isNotEmpty) const PopupMenuDivider(),
                const PopupMenuItem<String>(
                  value: 'group_enabled',
                  child: Text('已启用'),
                ),
                const PopupMenuItem<String>(
                  value: 'group_disabled',
                  child: Text('已禁用'),
                ),
                const PopupMenuItem<String>(
                  value: 'group_login',
                  child: Text('需要登录'),
                ),
                const PopupMenuItem<String>(
                  value: 'group_null',
                  child: Text('未分组'),
                ),
              ];
            },
            onSelected: (value) {
              // 选择分组后设置搜索框（对应原项目 Line 92-93: searchView.setQuery）
              _searchController.text = value;
              _searchKey = value;
              _upRssFlowJob(value);
            },
          ),
          // 收藏夹入口（对应原项目 menu_rss_star Line 91）
          IconButton(
            icon: const Icon(Icons.star),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const RssFavoritesActivity(),
                ),
              );
            },
          ),
          // RSS 源管理按钮（对应原项目 menu_rss_config Line 90）
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const RssSourceActivity()),
              );
            },
          ),
        ],
        // 搜索框（对应原项目 initSearchView Line 110-124）
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Padding(
            padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: '搜索订阅源，group:前缀按分组搜索',
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: _searchKey.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 20),
                        onPressed: () {
                          _searchController.clear();
                          _searchKey = '';
                          _upRssFlowJob();
                        },
                      )
                    : null,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              onChanged: (value) {
                _searchKey = value;
                _upRssFlowJob(value);
              },
            ),
          ),
        ),
      ),
      body: ListView.builder(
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
  Widget _buildRuleSubEntry() {
    return ListTile(
      leading: const Icon(Icons.subscriptions, color: Colors.blue),
      title: const Text('规则订阅'),
      subtitle: const Text('自动更新订阅规则'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const RuleSubActivity()),
        );
      },
    );
  }

  /// 构建 RSS 源列表项
  ///
  /// 对应原项目 RssAdapter
  Widget _buildRssSourceItem(RssSource source, RssViewModel notifier) {
    return ListTile(
      leading: Icon(
        Icons.rss_feed,
        color: source.enabled ? null : Colors.grey,
      ),
      title: Text(
        source.sourceName,
        style: TextStyle(color: source.enabled ? null : Colors.grey),
      ),
      subtitle: Text(
        source.sourceUrl,
        style: TextStyle(color: source.enabled ? null : Colors.grey),
      ),
      trailing: PopupMenuButton<String>(
        onSelected: (value) => _handleMenuSelect(value, source, notifier),
        itemBuilder: (context) => [
          const PopupMenuItem(value: 'top', child: Text('置顶')),
          const PopupMenuItem(value: 'bottom', child: Text('置底')),
          const PopupMenuItem(value: 'disable', child: Text('禁用')),
          const PopupMenuItem(value: 'delete', child: Text('删除')),
        ],
      ),
      onTap: () {
        // 打开 RSS 源文章列表（对应原项目 Line 180-197: openRss）
        _openRss(source, notifier);
      },
    );
  }

  /// 处理菜单选择
  ///
  /// 对应原项目 RssAdapter.showMenu
  void _handleMenuSelect(
    String value,
    RssSource source,
    RssViewModel notifier,
  ) {
    switch (value) {
      case 'top':
        // 置顶 RSS 源（对应原项目 Line 200: toTop）
        notifier.topSource([source]);
        break;
      case 'bottom':
        // 置底 RSS 源（对应原项目 bottomSource）
        notifier.bottomSource([source]);
        break;
      case 'disable':
        // 禁用 RSS 源（对应原项目 Line 220: disable）
        _showDisableConfirmDialog(source, notifier);
        break;
      case 'delete':
        // 删除 RSS 源（对应原项目 Line 209-216: del）
        _showDeleteConfirmDialog(source, notifier);
        break;
    }
  }

  /// 显示禁用确认对话框
  Future<void> _showDisableConfirmDialog(
    RssSource source,
    RssViewModel notifier,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('禁用 RSS 源'),
        content: Text('确定要禁用「${source.sourceName}」吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('禁用', style: TextStyle(color: Colors.orange)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await notifier.disable(source);
    }
  }

  /// 显示删除确认对话框
  Future<void> _showDeleteConfirmDialog(
    RssSource source,
    RssViewModel notifier,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('删除 RSS 源'),
        content: Text('确定要删除「${source.sourceName}」吗？'),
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
      // 单个 URL 模式：获取 URL 并打开（对应原项目 Line 182-191）
      final url = await notifier.getSingleUrl(source);

      if (!mounted) return;

      if (url != null && url.isNotEmpty) {
        if (url.startsWith('http')) {
          // HTTP URL：跳转到阅读页面（对应原项目 Line 184-187）
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  ReadRssActivity(title: source.sourceName, origin: url),
            ),
          );
        } else {
          // 非 HTTP URL：使用浏览器打开（对应原项目 Line 189）
          await _openExternalUrl(url);
        }
      }
    } else {
      // 多个 URL 模式：跳转到文章列表页面（对应原项目 Line 193-195）
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => RssSortActivity(url: source.sourceUrl),
        ),
      );
    }
  }

  /// 打开外部 URL
  ///
  /// 对应原项目: ContextExtensions.kt Line 350-356 (openUrl)
  Future<void> _openExternalUrl(String url) async {
    try {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(
          uri,
          mode: LaunchMode.externalApplication, // 在外部浏览器中打开
        );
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
