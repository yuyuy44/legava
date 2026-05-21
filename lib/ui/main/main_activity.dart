/// 主界面 - 对应原 Android 项目的 MainActivity.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'main_view_model.dart';
import 'bookshelf/base_bookshelf_fragment.dart';
import 'explore/explore_page.dart';
import 'rss/rss_page.dart';
import 'my/my_page.dart';

/// 主界面标签页枚举
enum MainTab {
  bookshelf(0, '书架'),
  explore(1, '发现'),
  rss(2, '订阅'),
  my(3, '我的');

  final int tabIndex;
  final String label;

  const MainTab(this.tabIndex, this.label);
}

/// 主界面
class MainActivity extends ConsumerStatefulWidget {
  const MainActivity({super.key});

  @override
  ConsumerState<MainActivity> createState() => _MainActivityState();
}

class _MainActivityState extends ConsumerState<MainActivity> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();

    // 初始化加载
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(mainViewModelProvider.notifier);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(mainViewModelProvider);

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: const [
          // 书架页面
          BookshelfPageWidget(),
          // 发现页面
          ExplorePage(),
          // RSS 订阅页面
          RssPage(),
          // 我的页面
          MyPage(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        destinations: MainTab.values.map((tab) {
          return NavigationDestination(
            icon: Icon(_getTabIcon(tab)),
            label: tab.label,
          );
        }).toList(),
      ),

      // 显示待更新书籍数量
      floatingActionButton: state.upBooksCount > 0
          ? FloatingActionButton(
              onPressed: () {
                // 触发批量更新（对应原项目 Line 133: viewModel.upAllBookToc()）
                ref.read(mainViewModelProvider.notifier).upAllBookToc();

                // 显示提示（Flutter 优化：提供用户反馈）
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('开始更新 ${state.upBooksCount} 本书籍'),
                      duration: const Duration(seconds: 2),
                    ),
                  );
                }
              },
              child: Text('${state.upBooksCount}'),
            )
          : null,
    );
  }

  /// 获取标签页图标
  IconData _getTabIcon(MainTab tab) {
    switch (tab) {
      case MainTab.bookshelf:
        return Icons.book;
      case MainTab.explore:
        return Icons.explore;
      case MainTab.rss:
        return Icons.rss_feed;
      case MainTab.my:
        return Icons.person;
    }
  }
}
