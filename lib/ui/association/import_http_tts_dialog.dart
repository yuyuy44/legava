/// 导入 HTTP TTS 对话框 - 对应原项目 ImportHttpTtsDialog.kt (187行)
///
/// 功能：
/// - 显示待导入的 HTTP TTS 列表（带复选框）
/// - 支持批量选择/取消选择
/// - 支持查看和编辑 TTS JSON（CodeDialog）
/// - 确认导入到数据库
library;

import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:legava/ui/widget/code/code_highlight_controller.dart';
import 'package:legava/ui/widget/code/code_fullscreen_button.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/utils/app_i18n.dart';

import '../../data/entities/http_tts.dart';
import 'import_http_tts_view_model.dart';

import 'package:legava/utils/app_toast.dart';

/// 导入 HTTP TTS 对话框
class ImportHttpTtsDialog extends ConsumerStatefulWidget {
  /// 待导入的 JSON 字符串或 URL
  final String source;

  /// 关闭时是否结束 Activity
  final bool finishOnDismiss;

  const ImportHttpTtsDialog({
    super.key,
    required this.source,
    this.finishOnDismiss = false,
  });

  @override
  ConsumerState<ImportHttpTtsDialog> createState() =>
      _ImportHttpTtsDialogState();
}

class _ImportHttpTtsDialogState extends ConsumerState<ImportHttpTtsDialog> {
  late final ImportHttpTtsViewModel notifier;

  /// 将 HttpTTS 转换为 JSON 字符串
  String _toJsonString(HttpTTS tts) {
    return const JsonEncoder.withIndent('  ').convert(tts.toJson());
  }

  @override
  void initState() {
    super.initState();
    // 获取 Notifier 实例
    notifier = ref.read(importHttpTtsViewModelProvider.notifier);

    // 自动触发导入
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.source.isNotEmpty) {
        unawaited(notifier.import(widget.source));
      } else {
        Navigator.of(context).pop();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: MediaQuery.of(context).size.width > 600
          ? const EdgeInsets.symmetric(horizontal: 40, vertical: 24)
          : EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Toolbar
          _buildToolbar(),

          // 内容区域
          Flexible(child: _buildContent()),

          // 底部按钮
          _buildFooter(),
        ],
      ),
    );
  }

  /// 构建 Toolbar
  Widget _buildToolbar() {
    return Container(
      color: Theme.of(context).primaryColor,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'import_http_tts'.getString(context),
              style: TextStyle(
                color: Theme.of(context).appBarTheme.foregroundColor,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 构建内容区域
  Widget _buildContent() {
    return Consumer(
      builder: (context, ref, child) {
        final state = ref.watch(importHttpTtsViewModelProvider);

        // 加载中状态
        if (state.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }

        // 错误状态
        if (state.error != null) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 48, color: Colors.red),
                const SizedBox(height: 16),
                Text(
                  state.error!,
                  style: const TextStyle(color: Colors.red),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        }

        // 空状态
        if (state.ttsList.isEmpty) {
          return EmptyView(text: 'format_error'.getString(context));
        }

        // TTS 列表
        return ListView.builder(
          itemCount: state.ttsList.length,
          itemBuilder: (context, index) {
            final item = state.ttsList[index];
            final isSelected = item.isSelected;
            final existingTts = item.existingTts;

            // 判断状态
            String statusText;
            Color statusColor;
            if (existingTts == null) {
              statusText = 'status_new'.getString(context);
              statusColor = Colors.green;
            } else if (item.tts.lastUpdateTime > existingTts.lastUpdateTime) {
              statusText = 'status_update'.getString(context);
              statusColor = Colors.orange;
            } else {
              statusText = 'status_existing'.getString(context);
              statusColor = Colors.grey;
            }

            return ListTile(
              leading: Checkbox(
                value: isSelected,
                onChanged: (value) {
                  notifier.toggleSelect(index);
                },
              ),
              title: Text(item.tts.name),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 状态标签
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      statusText,
                      style: TextStyle(color: statusColor, fontSize: 12),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // 编辑按钮
                  IconButton(
                    icon: const Icon(Icons.edit, size: 20),
                    onPressed: () => _showEditDialog(index),
                  ),
                ],
              ),
              onTap: () {
                notifier.toggleSelect(index);
              },
            );
          },
        );
      },
    );
  }

  /// 显示编辑对话框
  Future<void> _showEditDialog(int index) async {
    final state = ref.read(importHttpTtsViewModelProvider);
    final item = state.ttsList[index];

    // 创建 TextEditingController
    final controller = CodeHighlightController(
      text: _toJsonString(item.tts),
      applyJsonPattern: true,
    );

    try {
      final result = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('edit_http_tts'.getString(context)),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: TextField(
                controller: controller,
                maxLines: 20,
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  hintText: 'json_format_hint'.getString(context),
                  suffixIcon: CodeFullscreenButton(
                    controller: controller,
                    title: 'edit_http_tts'.getString(context),
                  ),
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('cancel'.getString(context)),
            ),
            TextButton(
              onPressed: () {
                // 返回编辑后的 JSON 字符串
                Navigator.of(context).pop(controller.text);
              },
              child: Text('action_save'.getString(context)),
            ),
          ],
        ),
      );

      if (result != null && mounted) {
        try {
          // 解析 JSON 字符串
          final Map<String, dynamic> jsonMap = json.decode(result);
          final newTts = HttpTTS.fromJson(jsonMap);

          // 更新 Notifier 中的 TTS 列表
          notifier.updateTts(index, newTts);

          // 刷新 UI
          setState(() {});
        } catch (e) {
          if (mounted) {
            AppToast.showMessage(I18nFmt.jsonParseFailedFormat(e));
          }
        }
      }
    } finally {
      controller.dispose();
    }
  }

  /// 构建底部按钮
  Widget _buildFooter() {
    return Consumer(
      builder: (context, ref, child) {
        final state = ref.watch(importHttpTtsViewModelProvider);
        final selectCount = state.ttsList
            .where((item) => item.isSelected)
            .length;
        final totalCount = state.ttsList.length;
        final isSelectAll = selectCount == totalCount && totalCount > 0;

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.1),
                blurRadius: 4,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: Row(
            children: [
              // 全选/取消全选按钮
              Expanded(
                child: TextButton(
                  onPressed: () {
                    notifier.toggleSelectAll();
                  },
                  child: Text(
                    isSelectAll
                        ? I18nFmt.unselectAllShortFormat(
                            selectCount,
                            totalCount,
                          )
                        : I18nFmt.selectAllFormat(selectCount, totalCount),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // 取消按钮
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                },
                child: Text('cancel'.getString(context)),
              ),
              const SizedBox(width: 8),
              // 确定按钮
              ElevatedButton(
                onPressed: selectCount > 0
                    ? () async {
                        final navigator = Navigator.of(context);
                        await notifier.importSelected();
                        if (mounted) {
                          AppToast.showMessage(AppI18n.t('import_success'));
                          navigator.pop();
                        }
                      }
                    : null,
                child: Text('confirm'.getString(context)),
              ),
            ],
          ),
        );
      },
    );
  }
}
