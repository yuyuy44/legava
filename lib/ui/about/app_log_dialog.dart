/// 应用日志对话框 - 对应原项目 AppLogDialog
///
/// 功能：
/// - 显示应用运行日志列表
/// - 支持清空日志
/// - 点击日志项查看详细信息（包括异常堆栈）
library;

import 'package:flutter/material.dart';
import '../../constants/app_log.dart';

/// 应用日志对话框
class AppLogDialog extends StatefulWidget {
  const AppLogDialog({super.key});

  @override
  State<AppLogDialog> createState() => _AppLogDialogState();
}

class _AppLogDialogState extends State<AppLogDialog> {
  @override
  Widget build(BuildContext context) {
    final appLog = AppLog();
    final logs = appLog.logs;

    return AlertDialog(
      title: const Text('应用日志'),
      content: SizedBox(
        width: double.maxFinite,
        height: 400,
        child: logs.isEmpty
            ? const Center(child: Text('暂无日志'))
            : ListView.builder(
                itemCount: logs.length,
                itemBuilder: (context, index) {
                  final log = logs[index];
                  return ListTile(
                    title: Text(log.message),
                    subtitle: Text(_formatTime(log.timestamp)),
                    trailing: log.error != null
                        ? const Icon(Icons.info_outline)
                        : null,
                    onTap: () {
                      if (log.error != null) {
                        _showExceptionDetail(context, log.error!);
                      }
                    },
                  );
                },
              ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            appLog.clear();
            setState(() {});
          },
          child: const Text('清空'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('关闭'),
        ),
      ],
    );
  }

  /// 格式化时间
  String _formatTime(DateTime timestamp) {
    return '${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}:${timestamp.second.toString().padLeft(2, '0')}';
  }

  /// 显示异常详情
  void _showExceptionDetail(BuildContext context, Object exception) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('异常详情'),
        content: SingleChildScrollView(
          child: SelectableText(exception.toString()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }
}
