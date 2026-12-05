/// 应用日志对话框 - 对应原项目 AppLogDialog
///
/// 功能：
/// - 显示应用运行日志列表，随日志写入实时刷新
/// - 支持导出/分享（文本直接分享，超过 64KB 写缓存文件后分享文件）
/// - 支持清空日志（清空前需确认，防误触）
/// - 点击日志项查看详细信息（包括异常堆栈）
library;

import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:flutter_localization/flutter_localization.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../constants/app_log.dart';
import '../../constants/event_bus.dart';
import '../../helpers/http/http_log_store.dart';
import '../../utils/log_utils.dart';

import 'package:legava/utils/app_toast.dart';

/// 超过该长度改写文件分享（对应原项目 MAX_SHARE_TEXT = 64_000）
const int _maxShareText = 64000;

/// 应用日志对话框
class AppLogDialog extends StatefulWidget {
  const AppLogDialog({super.key});

  @override
  State<AppLogDialog> createState() => _AppLogDialogState();
}

class _AppLogDialogState extends State<AppLogDialog> {
  final AppLog _appLog = AppLog();
  final List<void Function()> _disposeListeners = [];
  List<LogEntry> _logs = const [];

  @override
  void initState() {
    super.initState();
    _logs = _appLog.logs;
    // 日志写入后实时刷新（对应原项目 observeEvent EventBus.APP_LOG_UPDATED）
    _disposeListeners.add(
      observeEvent(EventBus.appLogUpdated, (_) {
        if (mounted) setState(() => _logs = _appLog.logs);
      }),
    );
  }

  @override
  void dispose() {
    for (final cancel in _disposeListeners) {
      cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('app_log'.getString(context)),
      content: SizedBox(
        width: double.maxFinite,
        height: 400,
        child: _logs.isEmpty
            ? EmptyView(text: 'no_app_log'.getString(context))
            : Scrollbar(
                thumbVisibility: true,
                child: ListView.builder(
                  itemCount: _logs.length,
                  itemBuilder: (context, index) {
                    final log = _logs[index];
                    // 对应上游 item_app_log.xml：时间一行、内容一行，
                    // 内容可长按选择/复制（textIsSelectable="true"）
                    return InkWell(
                      onTap: () => _onLogTap(context, log),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _formatTime(log.timestamp),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            SelectableText(log.message),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
      ),
      actions: [
        // 导出/分享（对应原项目 menu_export -> exportLogs）
        TextButton(
          onPressed: _exportLogs,
          child: Text('export'.getString(context)),
        ),
        // 清空（清空前需确认，对应原项目 alert(clear, clear_log_confirm)）
        TextButton(
          onPressed: _confirmClear,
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

  /// 导出/分享日志（对应原项目 AppLogDialog.exportLogs Line 90-107）
  ///
  /// - 空日志：toast 提示；
  /// - ≤ 64KB：直接分享文本；
  /// - 超过：写 cacheDir/applog.txt 后分享文件（Intent 传大文本会被系统截断）。
  Future<void> _exportLogs() async {
    final text = AppLog.exportText(_logs);
    if (text.trim().isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('no_app_log'.getString(context))));
      return;
    }

    // 提前取好字符串：await 之后不再使用 context
    // （规避 use_build_context_synchronously）
    final subject = 'log'.getString(context);
    try {
      if (text.length <= _maxShareText) {
        await SharePlus.instance.share(
          ShareParams(text: text, subject: subject),
        );
        return;
      }
      final cacheDir = await getTemporaryDirectory();
      final file = File('${cacheDir.path}/applog.txt');
      await file.writeAsString(text);
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path)], subject: subject),
      );
    } catch (e) {
      if (!mounted) return;
      AppToast.showMessage('can_not_share'.getString(context));
    }
  }

  /// 清空日志前确认（对应原项目 alert(R.string.clear, R.string.clear_log_confirm)）
  Future<void> _confirmClear() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('clear'.getString(ctx)),
        content: Text('clear_log_confirm'.getString(ctx)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('cancel'.getString(ctx)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('confirm'.getString(ctx)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    _appLog.clear();
    // 对应上游 AppLogDialog 的 clear 分支：连 HTTP 日志一起清
    HttpLogStore.clear();
    setState(() => _logs = _appLog.logs);
  }

  /// 点击日志项（对应上游 LogAdapter.registerListener 的 onClick）
  ///
  /// - 消息里带 `[HTTP#id]`：打开该请求的详情（方法/URL/头/体/耗时）；
  /// - 否则有异常时：打开堆栈详情。
  void _onLogTap(BuildContext context, LogEntry log) {
    final httpId = HttpLogRecord.parseId(log.message);
    if (httpId != null) {
      final record = HttpLogStore.get(httpId);
      _showTextDetail(context, 'HTTP', record?.detail ?? log.message);
      return;
    }
    final error = log.error;
    if (error != null) {
      _showTextDetail(context, 'Log', error.toString());
    }
  }

  /// 显示纯文本详情（上游用 TextDialog(title, content)）
  void _showTextDetail(BuildContext context, String title, String content) {
    unawaited(
      showDialog(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(child: SelectableText(content)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('close'.getString(dialogContext)),
            ),
          ],
        ),
      ),
    );
  }
}
