/// 我的页面 - 对应原 Android 项目的 MyFragment.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 我的页面
class MyPage extends ConsumerWidget {
  const MyPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('我的')),
      body: ListView(
        children: [
          // TODO: 实现我的页面的完整功能
          // 对应原项目 MyFragment.kt 的所有功能
          const ListTile(
            leading: Icon(Icons.settings),
            title: Text('设置'),
            subtitle: Text('应用配置、阅读设置等'),
          ),
          const ListTile(
            leading: Icon(Icons.backup),
            title: Text('备份与恢复'),
            subtitle: Text('WebDav、本地备份'),
          ),
          const ListTile(
            leading: Icon(Icons.info),
            title: Text('关于'),
            subtitle: Text('版本信息、开源许可'),
          ),
        ],
      ),
    );
  }
}
