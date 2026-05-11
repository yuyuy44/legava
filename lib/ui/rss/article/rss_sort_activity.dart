/// RSS 排序页面 - 对应原项目的 RssSortActivity.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/entities/rss_source.dart';
import 'package:legado_flutter/ui/rss/article/rss_articles_screen.dart';
import 'package:legado_flutter/ui/rss/article/rss_sort_view_model.dart';
// TODO: 实现 RssSourceEditActivity
// import 'package:legado_flutter/ui/rss/source/edit/rss_source_edit_activity.dart';

/// RSS 排序页面
class RssSortActivity extends ConsumerStatefulWidget {
  final String url;

  const RssSortActivity({super.key, required this.url});

  @override
  ConsumerState<RssSortActivity> createState() => _RssSortActivityState();
}

class _RssSortActivityState extends ConsumerState<RssSortActivity>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<Pair<String, String>> _sortList = [];

  @override
  void initState() {
    super.initState();
    // 初始化 ViewModel
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(rssSortViewModelProvider.notifier).initData(widget.url);
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  /// 更新 Fragment（标签页）
  void _upFragments() {
    final state = ref.read(rssSortViewModelProvider);
    final rssSource = state.rssSource;

    if (rssSource == null) return;

    // 解析分类列表
    _sortList = _parseSortUrls(rssSource);

    if (_sortList.isEmpty) {
      // 如果没有分类，使用默认分类
      _sortList = [Pair('全部', rssSource.sourceUrl)];
    }

    _tabController = TabController(length: _sortList.length, vsync: this);

    setState(() {});
  }

  /// 解析分类 URL
  List<Pair<String, String>> _parseSortUrls(RssSource rssSource) {
    final sortUrls = <Pair<String, String>>[];

    // TODO: 实现完整的 sortUrls 解析逻辑
    // 简化实现：如果有 sortUrl，按逗号分割
    if (rssSource.sortUrl != null && rssSource.sortUrl!.isNotEmpty) {
      final parts = rssSource.sortUrl!.split(',');
      for (var i = 0; i < parts.length; i += 2) {
        if (i + 1 < parts.length) {
          sortUrls.add(Pair(parts[i].trim(), parts[i + 1].trim()));
        }
      }
    }

    return sortUrls;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(rssSortViewModelProvider);

    if (_sortList.isEmpty && state.rssSource != null) {
      _upFragments();
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(state.title),
        bottom: _sortList.isNotEmpty
            ? TabBar(
                controller: _tabController,
                isScrollable: true,
                tabs: _sortList.map((pair) => Tab(text: pair.first)).toList(),
              )
            : null,
        actions: [
          // 切换布局
          IconButton(
            icon: Icon(state.isGridLayout ? Icons.view_list : Icons.grid_view),
            onPressed: () {
              ref.read(rssSortViewModelProvider.notifier).switchLayout();
            },
          ),
          // 刷新分类
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              ref.read(rssSortViewModelProvider.notifier).clearSortCache();
              _upFragments();
            },
          ),
          // 更多菜单
          PopupMenuButton<String>(
            onSelected: _onMenuSelected,
            itemBuilder: (context) => [
              if (state.rssSource?.loginUrl != null &&
                  state.rssSource!.loginUrl!.isNotEmpty)
                const PopupMenuItem(value: 'login', child: Text('登录')),
              const PopupMenuItem(value: 'set_variable', child: Text('设置源变量')),
              const PopupMenuItem(value: 'edit_source', child: Text('编辑源')),
              const PopupMenuItem(value: 'clear_articles', child: Text('清除文章')),
            ],
          ),
        ],
      ),
      body: _sortList.isNotEmpty
          ? TabBarView(
              controller: _tabController,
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

  /// 菜单选择
  Future<void> _onMenuSelected(String value) async {
    final notifier = ref.read(rssSortViewModelProvider.notifier);

    switch (value) {
      case 'login':
        // TODO: 实现登录功能
        break;
      case 'set_variable':
        // TODO: 设置源变量
        break;
      case 'edit_source':
        // TODO: 跳转到编辑页面
        // final result = await Navigator.of(context).push(
        //   MaterialPageRoute(
        //     builder: (context) => RssSourceEditActivity(
        //       sourceUrl: state.rssSource?.sourceUrl ?? '',
        //     ),
        //   ),
        // );
        //
        // if (result == true && mounted) {
        //   notifier.initData(widget.url);
        //   _upFragments();
        // }

        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('编辑源功能待实现')));
        break;
      case 'clear_articles':
        await notifier.clearArticles();
        break;
    }
  }
}

/// 简单的 Pair 类
class Pair<A, B> {
  final A first;
  final B second;

  const Pair(this.first, this.second);
}
