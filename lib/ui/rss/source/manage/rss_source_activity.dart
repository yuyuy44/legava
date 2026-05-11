/// RSS 源管理主页面 - 对应原项目的 RssSourceActivity.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// RSS 源管理主页面
class RssSourceActivity extends ConsumerStatefulWidget {
  const RssSourceActivity({super.key});

  @override
  ConsumerState<RssSourceActivity> createState() => _RssSourceActivityState();
}

class _RssSourceActivityState extends ConsumerState<RssSourceActivity> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('RSS 源管理'),
        actions: [
          // TODO: 实现菜单功能
          PopupMenuButton<String>(
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'import', child: Text('导入')),
              const PopupMenuItem(value: 'export', child: Text('导出')),
              const PopupMenuItem(value: 'group_manage', child: Text('分组管理')),
            ],
            onSelected: (value) {
              // TODO: 实现菜单项逻辑
            },
          ),
        ],
      ),
      body: const Center(child: Text('RSS 源管理功能待实现')),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          // TODO: 跳转到编辑页面添加新源
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}
