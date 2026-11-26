/// 导入 订阅源对话框 - 对应原项目 ImportRssSourceDialog.kt (266行)
///
/// 功能：
/// - 显示待导入的 订阅源列表（带复选框）
/// - 支持批量选择/取消选择
/// - 支持查看和编辑 订阅源 JSON（CodeDialog）
/// - 支持自定义分组（新增/替换）
/// - 支持保持选项配置（名称/分组/启用状态）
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

import '../../data/app_database.dart';
import '../../data/entities/rss_source.dart';
import '../../helpers/config/app_config.dart';
import 'import_rss_source_view_model.dart';

import 'package:legava/utils/app_toast.dart';

/// 导入 订阅源对话框
class ImportRssSourceDialog extends ConsumerStatefulWidget {
  /// 待导入的 JSON 字符串或 URL
  final String source;

  /// 关闭时是否结束 Activity
  final bool finishOnDismiss;

  const ImportRssSourceDialog({
    super.key,
    required this.source,
    this.finishOnDismiss = false,
  });

  @override
  ConsumerState<ImportRssSourceDialog> createState() =>
      _ImportRssSourceDialogState();
}

class _ImportRssSourceDialogState extends ConsumerState<ImportRssSourceDialog> {
  /// 已展开的注释（对应上游点击注释在 3 行 / 39 行之间切换）
  final Set<String> _expandedComments = <String>{};
  late final ImportRssSourceViewModel notifier;

  /// 将 RssSource 转换为 JSON 字符串
  String _toJsonString(RssSource source) {
    return const JsonEncoder.withIndent('  ').convert(source.toJson());
  }

  @override
  void initState() {
    super.initState();
    // 获取 Notifier 实例
    notifier = ref.read(importRssSourceViewModelProvider.notifier);

    // 自动触发导入
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.source.isNotEmpty) {
        unawaited(notifier.importSource(widget.source));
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'import_rss_source'.getString(context),
              style: TextStyle(
                color: Theme.of(context).appBarTheme.foregroundColor,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          // 菜单按钮
          PopupMenuButton<String>(
            icon: Icon(
              Icons.more_vert,
              color: Theme.of(context).appBarTheme.foregroundColor,
            ),
            onSelected: (value) => _handleMenuSelect(value),
            itemBuilder: (context) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'new_group',
                child: Text(
                  notifier.groupName?.isNotEmpty == true
                      ? (notifier.isAddGroup
                            ? '+${notifier.groupName}'
                            : notifier.groupName!)
                      : 'custom_group'.getString(context),
                ),
              ),
              PopupMenuItem<String>(
                value: 'remember_group',
                child: Row(
                  children: [
                    AppConfig.instance.importRememberGroup
                        ? const Icon(Icons.check, size: 20)
                        : const SizedBox(width: 20),
                    const SizedBox(width: 8),
                    Text('remember_last_group'.getString(context)),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'show_comment',
                child: Row(
                  children: [
                    AppConfig.instance.importShowComment
                        ? const Icon(Icons.check, size: 20)
                        : const SizedBox(width: 20),
                    const SizedBox(width: 8),
                    Text('show_source_comment'.getString(context)),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'keep_name',
                child: Row(
                  children: [
                    AppConfig.instance.importKeepName
                        ? const Icon(Icons.check, size: 20)
                        : const SizedBox(width: 20),
                    const SizedBox(width: 8),
                    Text('keep_name'.getString(context)),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'keep_group',
                child: Row(
                  children: [
                    AppConfig.instance.importKeepGroup
                        ? const Icon(Icons.check, size: 20)
                        : const SizedBox(width: 20),
                    const SizedBox(width: 8),
                    Text('keep_group_rss'.getString(context)),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'keep_enable',
                child: Row(
                  children: [
                    AppConfig.instance.importKeepEnable
                        ? const Icon(Icons.check, size: 20)
                        : const SizedBox(width: 20),
                    const SizedBox(width: 8),
                    Text('keep_enable_rss'.getString(context)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 处理菜单选择
  void _handleMenuSelect(String value) {
    switch (value) {
      case 'new_group':
        unawaited(_showCustomGroupDialog());
        break;
      case 'remember_group':
        // 记住上次分组（对应上游 menu_remember_group，默认关闭）
        AppConfig.instance.importRememberGroup =
            !AppConfig.instance.importRememberGroup;
        if (!AppConfig.instance.importRememberGroup) {
          AppConfig.instance.importLastGroup = '';
          AppConfig.instance.importLastGroupAdd = false;
          notifier.groupName = null;
          notifier.isAddGroup = false;
        } else {
          // 打开时立刻沿用上次的分组与勾选状态
          notifier.groupName = AppConfig.instance.importLastGroup.isEmpty
              ? null
              : AppConfig.instance.importLastGroup;
          notifier.isAddGroup = AppConfig.instance.importLastGroupAdd;
        }
        setState(() {});
        break;
      case 'show_comment':
        // 显示源注释（对应上游 menu_show_comment，默认关闭）
        AppConfig.instance.importShowComment =
            !AppConfig.instance.importShowComment;
        setState(() {});
        break;
      case 'keep_name':
        // 切换保持名称选项
        AppConfig.instance.importKeepName = !AppConfig.instance.importKeepName;
        setState(() {});
        break;
      case 'keep_group':
        // 切换保持分组选项
        AppConfig.instance.importKeepGroup =
            !AppConfig.instance.importKeepGroup;
        setState(() {});
        break;
      case 'keep_enable':
        // 切换保持启用选项
        AppConfig.instance.importKeepEnable =
            !AppConfig.instance.importKeepEnable;
        setState(() {});
        break;
    }
  }

  /// 显示自定义分组对话框
  Future<void> _showCustomGroupDialog() async {
    // 获取所有现有分组
    final groups = await appDb.rssSourceDao.allGroups();

    if (!mounted) return;

    String? selectedGroup = notifier.groupName;
    bool isAddGroup = notifier.isAddGroup;

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('custom_group'.getString(context)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 分组输入框（带自动完成）
            Autocomplete<String>(
              optionsBuilder: (TextEditingValue textEditingValue) {
                if (textEditingValue.text.isEmpty) {
                  return groups;
                }
                return groups.where((String option) {
                  return option.contains(textEditingValue.text.toLowerCase());
                });
              },
              fieldViewBuilder:
                  (
                    context,
                    textEditingController,
                    focusNode,
                    onFieldSubmitted,
                  ) {
                    textEditingController.text = selectedGroup ?? '';
                    return TextField(
                      controller: textEditingController,
                      focusNode: focusNode,
                      decoration: InputDecoration(
                        labelText: 'group_name'.getString(context),
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (value) {
                        selectedGroup = value;
                      },
                    );
                  },
              onSelected: (String selection) {
                selectedGroup = selection;
              },
            ),
            const SizedBox(height: 16),
            // 是否添加到现有分组的开关
            SwitchListTile(
              title: Text('add_to_existing_group'.getString(context)),
              value: isAddGroup,
              onChanged: (value) {
                isAddGroup = value;
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context)
                  .pop({'groupName': selectedGroup, 'isAddGroup': isAddGroup});
            },
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    );

    if (result != null) {
      setState(() {
        notifier.groupName = result['groupName'] as String?;
        notifier.isAddGroup = result['isAddGroup'] as bool;
      });
    }
  }

  /// 构建内容区域
  /// 订阅源项副标题：源注释（勾选「显示源注释」且非空时才显示）
  ///
  /// 点一下在 3 行 / 39 行之间切换（对应上游 `showComment.maxLines`）。
  Widget _buildSourceSubtitle(RssSourceAdapter item) {
    final comment = item.source.sourceComment;
    final showComment =
        AppConfig.instance.importShowComment &&
        comment != null &&
        comment.trim().isNotEmpty;
    if (!showComment) return const SizedBox.shrink();
    final key = item.source.sourceUrl;
    final expanded = _expandedComments.contains(key);
    return GestureDetector(
      onTap: () {
        setState(() {
          if (expanded) {
            _expandedComments.remove(key);
          } else {
            _expandedComments.add(key);
          }
        });
      },
      child: Text(
        comment.trim(),
        maxLines: expanded ? 39 : 3,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12),
      ),
    );
  }

  Widget _buildContent() {
    return Consumer(
      builder: (context, ref, child) {
        final state = ref.watch(importRssSourceViewModelProvider);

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
        if (state.sources.isEmpty) {
          return EmptyView(text: 'format_error'.getString(context));
        }

        // 订阅源列表
        return ListView.builder(
          itemCount: state.sources.length,
          itemBuilder: (context, index) {
            final item = state.sources[index];
            final isSelected = item.isSelected;
            final existingSource = item.existingSource;

            // 判断状态
            String statusText;
            Color statusColor;
            if (existingSource == null) {
              statusText = 'status_new'.getString(context);
              statusColor = Colors.green;
            } else if (item.source.lastUpdateTime >
                existingSource.lastUpdateTime) {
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
              title: Text(item.source.sourceName),
              subtitle: _buildSourceSubtitle(item),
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
    final state = ref.read(importRssSourceViewModelProvider);
    final item = state.sources[index];

    // 创建 TextEditingController
    final controller = CodeHighlightController(
      text: _toJsonString(item.source),
      applyJsonPattern: true,
    );

    try {
      final result = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('rss_source_edit'.getString(context)),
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
                    title: 'rss_source_edit'.getString(context),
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
          final newSource = RssSource.fromJson(jsonMap);

          // 更新 Notifier 中的源列表
          notifier.updateSource(index, newSource);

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
        final state = ref.watch(importRssSourceViewModelProvider);
        final selectCount = state.sources
            .where((item) => item.isSelected)
            .length;
        final totalCount = state.sources.length;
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
                        await notifier.importSelected();
                        // 导入成功后记住本次分组选择（对应上游 importLastGroup*）
                        notifier.saveLastGroup();
                        if (!context.mounted) return;
                        final navigator = Navigator.of(context);
                        AppToast.showMessage(AppI18n.t('import_success'));
                        navigator.pop();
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
