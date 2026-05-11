/// 更新对话框 - 对应原项目 UpdateDialog
///
/// 功能：
/// - 显示新版本信息
/// - 显示更新日志（Markdown 格式）
/// - 提供下载按钮
library;

import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// 更新对话框
class UpdateDialog extends StatelessWidget {
  // 示例数据（实际应从 AppUpdate 获取）
  final String newVersion;
  final String updateLog;
  final String downloadUrl;
  final String fileName;

  const UpdateDialog({
    super.key,
    this.newVersion = '3.0.1',
    this.updateLog = '',
    this.downloadUrl = '',
    this.fileName = '',
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('新版本 $newVersion'),
      content: SizedBox(
        width: double.maxFinite,
        height: 400,
        child: updateLog.isEmpty
            ? const Center(child: Text('暂无更新日志'))
            : MarkdownBody(
                data: updateLog,
                selectable: true,
                styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context)),
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('稍后'),
        ),
        ElevatedButton(
          onPressed: downloadUrl.isEmpty ? null : () => _startDownload(context),
          child: const Text('下载'),
        ),
      ],
    );
  }

  /// 开始下载
  Future<void> _startDownload(BuildContext context) async {
    if (downloadUrl.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('下载地址为空')));
      return;
    }

    try {
      final uri = Uri.parse(downloadUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        // ignore: use_build_context_synchronously
        Navigator.pop(context);
        // ignore: use_build_context_synchronously
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('已在浏览器中打开下载链接')));
      } else {
        // ignore: use_build_context_synchronously
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('无法打开下载链接')));
      }
    } catch (e) {
      // ignore: use_build_context_synchronously
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('下载失败: $e')));
    }
  }
}
