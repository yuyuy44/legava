/// 应用日志对话框 - 对应原项目 AppLogDialog
///
/// 功能：
/// - 显示应用运行日志列表
/// - 支持清空日志
/// - 点击日志项查看详细信息（包括异常堆栈）
library;

import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import '../../constants/app_log.dart';
import '../../utils/log_utils.dart';

import 'dart:async';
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
      title: Text('app_log'.getString(context)),
      content: SizedBox(
        width: double.maxFinite,
        height: 400,
        child: logs.isEmpty
            ? Center(child: Text('no_app_log'.getString(context)))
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
          child: Text('clear_all'.getString(context)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('close'.getString(context)),
        ),
      ],
    );
  }

  /// 格式化时间（对应原项目 LogUtils.logTimeFormat.format(Date(item.first))）
  ///
  /// 原项目使用 LogUtils.logTimeFormat（格式: yy-MM-dd HH:mm:ss.SSS），
  /// 包含完整日期时间信息。
  String _formatTime(DateTime timestamp) {
    return LogUtils.formatLogTime(timestamp);
  }

  /// 显示异常详情
  void _showExceptionDetail(BuildContext context, Object exception) {
    unawaited(showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('exception_details'.getString(context)),
        content: SingleChildScrollView(
          child: SelectableText(exception.toString()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('close'.getString(context)),
          ),
        ],
      ),
    ));
  }
}
