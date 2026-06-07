/// RSS 源调试主页面 - 对应原项目的 RssSourceDebugActivity.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/ui/widget/dialog/text_dialog.dart';
import 'rss_source_debug_view_model.dart';

/// RSS 源调试主页面
class RssSourceDebugActivity extends ConsumerStatefulWidget {
  final String? sourceUrl;

  const RssSourceDebugActivity({super.key, this.sourceUrl});

  @override
  ConsumerState<RssSourceDebugActivity> createState() =>
      _RssSourceDebugActivityState();
}

class _RssSourceDebugActivityState
    extends ConsumerState<RssSourceDebugActivity> {
  @override
  void initState() {
    super.initState();

    // 加载数据并自动启动调试（对应原项目 Line 42-44）
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await ref
          .read(rssSourceDebugViewModelProvider.notifier)
          .initData(widget.sourceUrl);
      // 自动启动调试
      if (mounted) {
        ref.read(rssSourceDebugViewModelProvider.notifier).startDebug();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(rssSourceDebugViewModelProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('RSS源调试'),
        actions: [
          // 列表页源码菜单（对应原项目 Line 54）
          if (state.listSrc != null && state.listSrc!.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.code),
              tooltip: '列表页源码',
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) => TextDialog(
                    title: 'Html',
                    content: state.listSrc!,
                    mode: TextDialogMode.html,
                  ),
                );
              },
            ),
          // 内容页源码菜单（对应原项目 Line 55）
          if (state.contentSrc != null && state.contentSrc!.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.article),
              tooltip: '内容页源码',
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) => TextDialog(
                    title: 'Html',
                    content: state.contentSrc!,
                    mode: TextDialogMode.html,
                  ),
                );
              },
            ),
        ],
      ),
      body: Stack(
        children: [
          // 日志列表（对应原项目 Line 60-63）
          ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: state.logs.length,
            itemBuilder: (context, index) {
              final log = state.logs[index];
              return _buildLogItem(log);
            },
          ),
          // 加载动画（对应原项目 Line 64, 74）
          if (state.isLoading)
            Container(
              color: Colors.black.withValues(alpha: 0.3),
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          // 开始调试（对应原项目 Line 71-76）
          ref.read(rssSourceDebugViewModelProvider.notifier).startDebug();
        },
        tooltip: '开始调试',
        child: const Icon(Icons.play_arrow),
      ),
    );
  }

  /// 构建日志项
  Widget _buildLogItem(DebugLogItem log) {
    Color textColor;
    IconData? icon;

    // 根据状态码设置颜色（对应原项目的不同状态）
    switch (log.state) {
      case -1:
        textColor = Colors.red;
        icon = Icons.error;
        break;
      case 1000:
        textColor = Colors.green;
        icon = Icons.check_circle;
        break;
      case 10:
      case 20:
        textColor = Colors.blue;
        icon = Icons.info;
        break;
      default:
        textColor =
            Theme.of(context).textTheme.bodyMedium?.color ?? Colors.black;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Icon(icon, size: 16, color: textColor),
            ),
          Expanded(
            child: SelectableText(
              log.msg,
              style: TextStyle(color: textColor, fontFamily: 'monospace'),
            ),
          ),
        ],
      ),
    );
  }
}
