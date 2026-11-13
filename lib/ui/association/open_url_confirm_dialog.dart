/// URL 确认对话框 - 对应原项目 OpenUrlConfirmDialog.kt (133行)
///
/// 功能：
/// - 显示 URL 跳转确认对话框
/// - 显示来源书源名称
/// - 提供"取消"和"确认跳转"按钮
/// - Toolbar 菜单：禁用书源、删除书源
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/utils/app_i18n.dart';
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
          .read(openUrlConfirmViewModelProvider(widget.uri).notifier)
          .initData(
            mimeType: widget.mimeType,
            sourceOrigin: widget.sourceOrigin,
            sourceName: widget.sourceName,
            sourceType: widget.sourceType,
          );
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(openUrlConfirmViewModelProvider(widget.uri));

    return AlertDialog(
      title: Row(
        children: [
          Expanded(child: Text('open_url_confirm'.getString(context))),
          PopupMenuButton<String>(
            onSelected: (result) {
              final notifier = ref.read(
                openUrlConfirmViewModelProvider(widget.uri).notifier,
              );
              switch (result) {
                case 'disable':
                  unawaited(_disableSource(notifier));
                  break;
                case 'delete':
                  unawaited(_confirmDelete(notifier));
                  break;
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem<String>(
                value: 'disable',
                child: Text('disable_book_source'.getString(context)),
              ),
              PopupMenuItem<String>(
                value: 'delete',
                child: Text('delete_book_source'.getString(context)),
              ),
            ],
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppI18n.tFormat('open_url_confirm_prompt_format', [
              state.sourceName,
            ]),
          ),
          if (state.uri.isNotEmpty) ...[
            const SizedBox(height: 8),
            SelectableText(state.uri, style: const TextStyle(fontSize: 12)),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text('cancel'.getString(context)),
        ),
        TextButton(
          onPressed: () async {
            final navigator = Navigator.of(context);
            await _openUrl(state.uri, state.mimeType);
            if (mounted) {
              navigator.pop(true);
            }
          },
          child: Text('confirm'.getString(context)),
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

        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(AppI18n.t('link_opened'))));
      } else {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppI18n.tFormat('cannot_open_link_format', [uri])),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppI18n.tFormat('open_link_failed_format', [e])),
        ),
      );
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppI18n.tFormat('disable_source_failed_format', [e])),
          ),
        );
      }
    }
  }

  /// 确认删除书源
  ///
  /// 对应原项目: OpenUrlConfirmDialog.onMenuAdapterClick(R.id.menu_delete_source) L112-122
  Future<void> _confirmDelete(OpenUrlConfirmViewModel notifier) async {
    final state = ref.read(openUrlConfirmViewModelProvider(widget.uri));

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('warning'.getString(context)),
        content: Text(
          AppI18n.tFormat('confirm_delete_format', [state.sourceName]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('confirm'.getString(context)),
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
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppI18n.tFormat('delete_source_failed_format', [e]),
              ),
            ),
          );
        }
      }
    }
  }
}
