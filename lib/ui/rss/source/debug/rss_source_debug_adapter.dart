/// RSS 源调试适配器 - 对应原项目的 RssSourceDebugAdapter.kt
library;

import 'package:flutter/material.dart';

/// RSS 源调试适配器
class RssSourceDebugAdapter extends StatelessWidget {
  final List<String> logs;

  const RssSourceDebugAdapter({super.key, required this.logs});

  @override
  Widget build(BuildContext context) {
    if (logs.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.bug_report, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text('暂无调试日志', style: TextStyle(fontSize: 18, color: Colors.grey)),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: logs.length,
      itemBuilder: (context, index) {
        return _buildLogItem(logs[index]);
      },
    );
  }

  /// 构建日志项
  Widget _buildLogItem(String log) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: SelectableText(
        log,
        style: const TextStyle(fontFamily: 'monospace', fontSize: 14),
      ),
    );
  }
}
