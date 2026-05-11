/// RSS 源编辑主页面 - 对应原项目的 RssSourceEditActivity.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// RSS 源编辑主页面
class RssSourceEditActivity extends ConsumerStatefulWidget {
  final String? sourceUrl; // null 表示新建

  const RssSourceEditActivity({super.key, this.sourceUrl});

  @override
  ConsumerState<RssSourceEditActivity> createState() =>
      _RssSourceEditActivityState();
}

class _RssSourceEditActivityState extends ConsumerState<RssSourceEditActivity> {
  @override
  void initState() {
    super.initState();
    if (widget.sourceUrl != null) {
      // TODO: 加载现有源
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.sourceUrl == null ? '新建RSS源' : '编辑RSS源'),
        actions: [
          IconButton(
            icon: const Icon(Icons.check),
            onPressed: () {
              // TODO: 保存源
            },
          ),
          IconButton(
            icon: const Icon(Icons.play_arrow),
            onPressed: () {
              // TODO: 测试源
            },
          ),
        ],
      ),
      body: const Center(child: Text('RSS 源编辑功能待实现')),
    );
  }
}
