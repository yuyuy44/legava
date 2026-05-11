/// RSS 源调试主页面 - 对应原项目的 RssSourceDebugActivity.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/ui/rss/source/debug/rss_source_debug_adapter.dart';
import 'package:legado_flutter/ui/rss/source/debug/rss_source_debug_view_model.dart';

/// RSS 源调试主页面
class RssSourceDebugActivity extends ConsumerStatefulWidget {
  final String sourceUrl;

  const RssSourceDebugActivity({super.key, required this.sourceUrl});

  @override
  ConsumerState<RssSourceDebugActivity> createState() =>
      _RssSourceDebugActivityState();
}

class _RssSourceDebugActivityState
    extends ConsumerState<RssSourceDebugActivity> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initAndStartDebug();
    });
  }

  /// 初始化并开始调试
  Future<void> _initAndStartDebug() async {
    await ref
        .read(rssSourceDebugViewModelProvider.notifier)
        .initData(widget.sourceUrl);
    await ref.read(rssSourceDebugViewModelProvider.notifier).startDebug();
  }

  /// 显示源码对话框
  void _showSourceDialog(String title, String? source) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: double.maxFinite,
          height: 400,
          child: SingleChildScrollView(
            child: SelectableText(
              source ?? '无数据',
              style: const TextStyle(fontFamily: 'monospace'),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(rssSourceDebugViewModelProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('RSS 源调试'),
        actions: [
          // 列表源码
          IconButton(
            icon: const Icon(Icons.code),
            onPressed: () => _showSourceDialog('列表源码', state.listSrc),
            tooltip: '查看列表源码',
          ),
          // 内容源码
          IconButton(
            icon: const Icon(Icons.article),
            onPressed: () => _showSourceDialog('内容源码', state.contentSrc),
            tooltip: '查看内容源码',
          ),
        ],
      ),
      body: Stack(
        children: [
          // 日志列表
          RssSourceDebugAdapter(logs: state.logs),

          // 加载指示器
          if (state.isLoading)
            Container(
              color: Colors.black26,
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}
