/// URL 确认对话框 - 对应原项目 OpenUrlConfirmDialog.kt (133行)
///
/// 功能：
/// - 显示 URL 跳转确认对话框
/// - 显示来源书源名称
/// - 提供"取消"和"确认跳转"按钮
/// - Toolbar 菜单：禁用书源、删除书源
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'open_url_confirm_view_model.dart';

/// URL 确认对话框
class OpenUrlConfirmDialog extends ConsumerStatefulWidget {
  /// URI
  final String uri;

  /// MIME 类型
  final String? mimeType;

  /// 书源 origin
  final String sourceOrigin;

  /// 书源名称
  final String sourceName;

  /// 书源类型（1=书籍, 2=RSS）
  final int sourceType;

  const OpenUrlConfirmDialog({
    super.key,
    required this.uri,
    this.mimeType,
    required this.sourceOrigin,
    required this.sourceName,
    this.sourceType = 1,
  });

  @override
  ConsumerState<OpenUrlConfirmDialog> createState() =>
      _OpenUrlConfirmDialogState();
}

class _OpenUrlConfirmDialogState extends ConsumerState<OpenUrlConfirmDialog> {
  @override
  void initState() {
    super.initState();
    // 初始化数据
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(openUrlConfirmProvider.notifier)
          .initData(
            uri: widget.uri,
            mimeType: widget.mimeType,
            sourceOrigin: widget.sourceOrigin,
            sourceName: widget.sourceName,
            sourceType: widget.sourceType,
          );
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(openUrlConfirmProvider);
    final notifier = ref.read(openUrlConfirmProvider.notifier);

    return AlertDialog(
      title: const Text('打开链接确认'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${state.sourceName} 正在请求跳转链接/应用，是否跳转？'),
          if (state.uri.isNotEmpty) ...[
            const SizedBox(height: 8),
            SelectableText(state.uri, style: const TextStyle(fontSize: 12)),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: () async {
            await _openUrl(state.uri, state.mimeType);
            // ignore: use_build_context_synchronously
            if (mounted) {
              Navigator.of(context).pop(true);
            }
          },
          child: const Text('确认'),
        ),
      ],
    );
  }

  /// 打开 URL
  ///
  /// 对应原项目: OpenUrlConfirmDialog.openUrl() L78-102
  Future<void> _openUrl(String uri, String? mimeType) async {
    try {
      final url = Uri.parse(uri);

      // 使用 url_launcher 跨平台打开 URL
      if (await canLaunchUrl(url)) {
        await launchUrl(
          url,
          mode: LaunchMode.externalApplication, // 在外部应用中打开（浏览器、文件查看器等）
        );

        if (!mounted) return;

        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('已打开链接')));
      } else {
        if (!mounted) return;

        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('无法打开链接: $uri')));
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('打开链接失败: $e')));
    }
  }

  /// 显示菜单
  Future<void> _showMenu() async {
    final state = ref.read(openUrlConfirmProvider);
    final notifier = ref.read(openUrlConfirmProvider.notifier);

    final result = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        MediaQuery.of(context).size.width - 50,
        kToolbarHeight,
        0,
        0,
      ),
      items: [
        const PopupMenuItem<String>(value: 'disable', child: Text('禁用书源')),
        const PopupMenuItem<String>(value: 'delete', child: Text('删除书源')),
      ],
    );

    if (result == null || !mounted) return;

    switch (result) {
      case 'disable':
        await _disableSource(notifier);
        break;
      case 'delete':
        await _confirmDelete(notifier);
        break;
    }
  }

  /// 禁用书源
  ///
  /// 对应原项目: OpenUrlConfirmDialog.onMenuAdapterClick(R.id.menu_disable_source) L106-110
  Future<void> _disableSource(OpenUrlConfirmViewModel notifier) async {
    try {
      await notifier.disableSource();
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('禁用书源失败: $e')));
      }
    }
  }

  /// 确认删除书源
  ///
  /// 对应原项目: OpenUrlConfirmDialog.onMenuAdapterClick(R.id.menu_delete_source) L112-122
  Future<void> _confirmDelete(OpenUrlConfirmViewModel notifier) async {
    final state = ref.read(openUrlConfirmProvider);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('警告'),
        content: Text('确定删除\n${state.sourceName}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('确定'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        await notifier.deleteSource();
        if (mounted) {
          Navigator.of(context).pop();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('删除书源失败: $e')));
        }
      }
    }
  }
}
