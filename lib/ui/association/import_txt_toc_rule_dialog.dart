/// 导入 TXT 目录规则对话框 - 对应原项目 ImportTxtTocRuleDialog.kt (177行)
///
/// 功能：
/// - 显示待导入的 TXT 目录规则列表（带复选框）
/// - 支持批量选择/取消选择
/// - 支持查看规则 JSON（CodeDialog，只读）
/// - 确认导入到数据库
///
/// 注意：原项目未实现 CodeDialog.Callback，因此不支持编辑保存功能
library;

import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/utils/app_i18n.dart';

import '../../data/entities/txt_toc_rule.dart';
import 'import_txt_toc_rule_view_model.dart';

/// 导入 TXT 目录规则对话框
class ImportTxtTocRuleDialog extends ConsumerStatefulWidget {
  /// 待导入的 JSON 字符串或 URL
  final String source;

  /// 关闭时是否结束 Activity
  final bool finishOnDismiss;

  const ImportTxtTocRuleDialog({
    super.key,
    required this.source,
    this.finishOnDismiss = false,
  });

  @override
  ConsumerState<ImportTxtTocRuleDialog> createState() =>
      _ImportTxtTocRuleDialogState();
}

class _ImportTxtTocRuleDialogState
    extends ConsumerState<ImportTxtTocRuleDialog> {
  late final ImportTxtTocRuleViewModel notifier;

  /// 将 TxtTocRule 转换为 JSON 字符串
  String _toJsonString(TxtTocRule rule) {
    return const JsonEncoder.withIndent('  ').convert(rule.toJson());
  }

  @override
  void initState() {
    super.initState();
    // 获取 Notifier 实例
    notifier = ref.read(importTxtTocRuleViewModelProvider.notifier);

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
              'import_txt_toc_rule'.getString(context),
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
        final state = ref.watch(importTxtTocRuleViewModelProvider);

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
        if (state.rules.isEmpty) {
          return EmptyView(text: 'format_error'.getString(context));
        }

        // 规则列表
        return ListView.builder(
          itemCount: state.rules.length,
          itemBuilder: (context, index) {
            final item = state.rules[index];
            final isSelected = item.isSelected;
            final existingRule = item.existingRule;

            // 判断状态（使用对象比较，对齐原项目 Line 144-148）
            String statusText;
            Color statusColor;
            if (existingRule == null) {
              statusText = 'status_new'.getString(context);
              statusColor = Colors.green;
            } else if (item.rule != existingRule) {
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
              title: Text(item.rule.name),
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
                  // 查看按钮（只读，不可编辑）
                  IconButton(
                    icon: const Icon(Icons.visibility, size: 20),
                    onPressed: () => _showViewDialog(index),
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

  /// 显示查看对话框（只读，不可编辑）
  Future<void> _showViewDialog(int index) async {
    final state = ref.read(importTxtTocRuleViewModelProvider);
    final item = state.rules[index];

    await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('view_txt_toc_rule'.getString(context)),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: SelectableText(
              _toJsonString(item.rule),
              style: const TextStyle(fontFamily: 'monospace'),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('close'.getString(context)),
          ),
        ],
      ),
    );
  }

  /// 构建底部按钮
  Widget _buildFooter() {
    return Consumer(
      builder: (context, ref, child) {
        final state = ref.watch(importTxtTocRuleViewModelProvider);
        final selectCount = state.rules.where((item) => item.isSelected).length;
        final totalCount = state.rules.length;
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
                        ? AppI18n.tFormat('unselect_all_short_format', [
                            selectCount,
                            totalCount,
                          ])
                        : AppI18n.tFormat('select_all_format', [
                            selectCount,
                            totalCount,
                          ]),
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
                        final messenger = ScaffoldMessenger.of(context);
                        await notifier.importSelected();
                        if (mounted) {
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(AppI18n.t('import_success')),
                            ),
                          );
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
