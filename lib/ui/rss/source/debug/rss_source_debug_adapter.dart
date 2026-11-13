/// 订阅源调试适配器 - 对应原项目的 RssSourceDebugAdapter.kt
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';

/// 订阅源调试适配器
class RssSourceDebugAdapter extends StatelessWidget {
  final List<String> logs;

  const RssSourceDebugAdapter({super.key, required this.logs});

  @override
  Widget build(BuildContext context) {
    if (logs.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.bug_report, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            Text(
              'no_debug_logs'.getString(context),
              style: const TextStyle(fontSize: 18, color: Colors.grey),
            ),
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
