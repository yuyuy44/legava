/// RSS 收藏夹主页面 - 对应原项目的 RssFavoritesActivity.kt
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/ui/rss/favorites/rss_favorites_screen.dart';

/// RSS 收藏夹主页面
class RssFavoritesActivity extends ConsumerStatefulWidget {
  const RssFavoritesActivity({super.key});

  @override
  ConsumerState<RssFavoritesActivity> createState() =>
      _RssFavoritesActivityState();
}

class _RssFavoritesActivityState extends ConsumerState<RssFavoritesActivity>
    with SingleTickerProviderStateMixin {
  List<String> _groups = [];
  late TabController _tabController;
  StreamSubscription<List<String>>? _groupsSubscription;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 0, vsync: this);
    _listenGroupsStream();
  }

  @override
  void dispose() {
    _groupsSubscription?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  /// 监听分组数据变化，使用 Stream 替代 .first
  void _listenGroupsStream() {
    _groupsSubscription?.cancel();
    _groupsSubscription = appDb.rssStarDao.flowGroups().listen((groups) {
      if (mounted) {
        // 先移除旧监听器再销毁旧 TabController，避免在 setState 内操作
        _tabController.removeListener(_onTabChanged);
        _tabController.dispose();
        _tabController = TabController(length: groups.length, vsync: this);
        _tabController.addListener(_onTabChanged);
        setState(() {
          _groups = groups;
        });
      }
    });
  }

  /// 标签页切换监听
  void _onTabChanged() {
    if (_tabController.indexIsChanging) return;
    // 当前分组已通过 _tabController.index 获取，无需额外存储
  }

  /// 删除当前分组
  Future<void> _deleteGroup() async {
    if (_groups.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认'),
        content: Text('确定要删除\n<${_groups[_tabController.index]}>分组'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('确定'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await appDb.rssStarDao.deleteByGroup(_groups[_tabController.index]);
      // Stream 监听会自动更新 UI
    }
  }

  /// 删除所有收藏
  Future<void> _deleteAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认'),
        content: const Text('确定要删除\n<全部>收藏'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('确定'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await appDb.rssStarDao.deleteAll();
      // Stream 监听会自动更新 UI
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('RSS 收藏'),
        actions: [
          // 分组图标按钮 - 对应原项目 menu_group (showAsAction="always")
          PopupMenuButton<String>(
            icon: const Icon(Icons.group),
            itemBuilder: (context) {
              return _groups.map((group) {
                return PopupMenuItem<String>(
                  value: group,
                  child: Text(group),
                );
              }).toList();
            },
            onSelected: (value) {
              final index = _groups.indexOf(value);
              if (index != -1) {
                _tabController.animateTo(index);
              }
            },
          ),
          // 溢出菜单 - 对应原项目 showAsAction="never" 的项
          PopupMenuButton<String>(
            itemBuilder: (context) {
              return [
                const PopupMenuItem<String>(
                  value: 'delete_group',
                  child: Text('删除分组'),
                ),
                const PopupMenuItem<String>(
                  value: 'delete_all',
                  child: Text('删除全部'),
                ),
              ];
            },
            onSelected: (value) {
              if (value == 'delete_group') {
                _deleteGroup();
              } else if (value == 'delete_all') {
                _deleteAll();
              }
            },
          ),
        ],
        bottom: _groups.length > 1
            ? TabBar(
                controller: _tabController,
                tabs: _groups.map((group) => Tab(text: group)).toList(),
                isScrollable: true,
              )
            : null,
      ),
      body: _groups.isEmpty
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.star_border, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text(
                    '暂无收藏',
                    style: TextStyle(fontSize: 18, color: Colors.grey),
                  ),
                ],
              ),
            )
          : TabBarView(
              controller: _tabController,
              children: _groups.map((group) {
                return RssFavoritesScreen(group: group);
              }).toList(),
            ),
    );
  }
}
