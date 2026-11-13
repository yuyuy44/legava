/// RSS 收藏夹主页面 - 对应原项目的 RssFavoritesActivity.kt
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/ui/rss/favorites/rss_favorites_screen.dart';
import 'package:legava/ui/widget/mouse_drag_scroll.dart';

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
    unawaited(_groupsSubscription?.cancel());
    _tabController.dispose();
    super.dispose();
  }

  /// 监听分组数据变化，使用 Stream 替代 .first
  void _listenGroupsStream() {
    unawaited(_groupsSubscription?.cancel());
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

  /// 删除当前分组（对应原项目 RssFavoritesActivity.kt:137-147）
  /// alert(R.string.draw) { setMessage(R.string.sure_del + "\n<" + group + ">" + R.string.group)
  ///   noButton(); yesButton() }
  /// R.string.draw = "提醒", R.string.sure_del = "是否确认删除？", R.string.group = "分组"
  Future<void> _deleteGroup() async {
    if (_groups.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('draw'.getString(context)),
        content: Text(
          'confirm_delete_with_name'
              .getString(context)
              .replaceAll(
                '%s',
                '<${_groups[_tabController.index]}>${'group'.getString(context)}',
              ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('no'.getString(context)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('yes'.getString(context)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await appDb.rssStarDao.deleteByGroup(_groups[_tabController.index]);
      // Stream 监听会自动更新 UI
    }
  }

  /// 删除所有收藏（对应原项目 RssFavoritesActivity.kt:151-160）
  /// alert(R.string.draw) { setMessage(R.string.sure_del + "\n<全部>" + R.string.favorites)
  ///   noButton(); yesButton() }
  /// R.string.draw = "提醒", R.string.sure_del = "是否确认删除？", R.string.favorites = "收藏夹"
  /// 注意原项目 message 使用 "<全部>收藏" 而非 "<全部>收藏夹"
  Future<void> _deleteAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('draw'.getString(context)),
        content: Text(
          'confirm_delete_with_name'
              .getString(context)
              .replaceAll(
                '%s',
                '<${'all'.getString(context)}>${'favorites'.getString(context)}',
              ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('no'.getString(context)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('yes'.getString(context)),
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
        // 对齐原项目 app:title="@string/favorites" (values-zh: "收藏夹")
        title: Text('favorites'.getString(context)),
        actions: [
          // 分组图标按钮 - 对应原项目 menu_group (showAsAction="always")
          // 原项目 title="@string/group" = "分组"
          PopupMenuButton<String>(
            icon: const Icon(Icons.group),
            tooltip: 'group'.getString(context),
            itemBuilder: (context) {
              return _groups.map((group) {
                return PopupMenuItem<String>(value: group, child: Text(group));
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
                PopupMenuItem<String>(
                  value: 'delete_group',
                  // R.string.delete_select_group = "删除当前分组"
                  child: Text('delete_select_group'.getString(context)),
                ),
                PopupMenuItem<String>(
                  value: 'delete_all',
                  // R.string.delete_all = "删除所有"
                  child: Text('delete_all'.getString(context)),
                ),
              ];
            },
            onSelected: (value) {
              if (value == 'delete_group') {
                unawaited(_deleteGroup());
              } else if (value == 'delete_all') {
                unawaited(_deleteAll());
              }
            },
          ),
        ],
        bottom: _groups.length > 1
            ? MouseDragScrollTabBar(
                child: TabBar(
                  controller: _tabController,
                  tabs: _groups.map((group) => Tab(text: group)).toList(),
                  isScrollable: true,
                  // 对齐原项目 RssFavoritesActivity.kt:84:
                  //   binding.tabLayout.setSelectedTabIndicatorColor(accentColor)
                  indicatorColor: Color(ThemeConfig.getAccentColor()),
                ),
              )
            : null,
      ),
      // 空状态：没有任何收藏时给出提示，而非空白页
      body: _groups.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.star_border,
                      size: 64,
                      color: Theme.of(context).colorScheme.outline,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'no_favorites'.getString(context),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    ),
                  ],
                ),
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
