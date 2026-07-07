/// 导入书源对话框 - 对应原项目 ImportBookSourceDialog.kt (288行)
///
/// 功能：
/// - 显示待导入的书源列表（带复选框）
/// - 支持批量选择/取消选择
/// - 支持全选新书源/全选需更新的书源
/// - 支持查看和编辑书源 JSON（CodeDialog）
/// - 支持自定义分组（新增/替换）
/// - 支持保持选项配置（名称/分组/启用状态）
/// - 确认导入到数据库
library;

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/app_database.dart';
import '../../data/entities/book_source.dart';
import '../../helpers/config/app_config.dart';
import 'import_book_source_view_model.dart';

/// 导入书源对话框
class ImportBookSourceDialog extends ConsumerStatefulWidget {
  /// 待导入的 JSON 字符串或 URL
  final String source;

  /// 关闭时是否结束 Activity
  final bool finishOnDismiss;

  const ImportBookSourceDialog({
    super.key,
    required this.source,
    this.finishOnDismiss = false,
  });

  @override
  ConsumerState<ImportBookSourceDialog> createState() =>
      _ImportBookSourceDialogState();
}

class _ImportBookSourceDialogState
    extends ConsumerState<ImportBookSourceDialog> {
  late final ImportBookSourceViewModel notifier;

  @override
  void initState() {
    super.initState();
    notifier = ref.read(importBookSourceProvider.notifier);

    // 自动触发导入
    WidgetsBinding.instance.addPostFrameCallback((_) {
      notifier.importSource(widget.source);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(importBookSourceProvider);
    final screenWidth = MediaQuery.of(context).size.width;

    return Dialog(
      // 对应原项目 setLayout(MATCH_PARENT, WRAP_CONTENT)
      // 窄屏：EdgeInsets.zero 实现宽度铺满（MATCH_PARENT）
      // 宽屏： symmetric 边距实现悬浮效果，不占全屏幕
      insetPadding: screenWidth > 600
          ? const EdgeInsets.symmetric(horizontal: 40, vertical: 24)
          : EdgeInsets.zero,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          // 对应原项目 WRAP_CONTENT：高度包裹内容，但限制最大高度避免列表过长
          maxHeight: MediaQuery.of(context).size.height * 0.8,
        ),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Toolbar
              _buildToolbar(state),

              // 分隔线
              const Divider(height: 1),

              // 内容区域
              Flexible(
                child: state.isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : state.error != null
                    ? _buildErrorView(state.error!)
                    : state.sources.isEmpty
                    ? const Center(child: Text('格式错误'))
                    : _buildSourceList(state),
              ),

              // 分隔线
              const Divider(height: 1),

              // 底部操作栏
              _buildFooter(state),
            ],
          ),
        ),
      ),
    );
  }

  /// 构建 Toolbar
  Widget _buildToolbar(ImportBookSourceState state) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: Theme.of(context).primaryColor,
      child: Row(
        children: [
          // 标题
          Expanded(
            child: Text(
              '导入书源',
              style: TextStyle(
                color: Theme.of(context).appBarTheme.foregroundColor,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),

          // 菜单按钮
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert, color: Theme.of(context).appBarTheme.foregroundColor),
            onSelected: (value) => _handleMenuSelect(value),
            itemBuilder: (context) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'new_group',
                child: Text(
                  notifier.groupName?.isNotEmpty == true
                      ? (notifier.isAddGroup
                            ? '+${notifier.groupName}'
                            : notifier.groupName!)
                      : '自定义分组',
                ),
              ),
              const PopupMenuItem<String>(
                value: 'select_new',
                child: Text('全选新书源'),
              ),
              const PopupMenuItem<String>(
                value: 'select_update',
                child: Text('全选需更新'),
              ),
              PopupMenuItem<String>(
                value: 'keep_name',
                child: Row(
                  children: [
                    AppConfig.instance.importKeepName
                        ? const Icon(Icons.check, size: 20)
                        : const SizedBox(width: 20),
                    const SizedBox(width: 8),
                    const Text('保持原名称'),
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
                    const Text('保持原分组'),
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
                    const Text('保持启用状态'),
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
        _showCustomGroupDialog();
        break;
      case 'select_new':
        notifier.toggleSelectAllNew();
        break;
      case 'select_update':
        notifier.toggleSelectAllUpdate();
        break;
      case 'keep_name':
        AppConfig.instance.importKeepName = !AppConfig.instance.importKeepName;
        break;
      case 'keep_group':
        AppConfig.instance.importKeepGroup =
            !AppConfig.instance.importKeepGroup;
        break;
      case 'keep_enable':
        AppConfig.instance.importKeepEnable =
            !AppConfig.instance.importKeepEnable;
        break;
    }
  }

  /// 显示自定义分组对话框
  Future<void> _showCustomGroupDialog() async {
    // 获取所有现有分组
    final allGroups = await appDb.bookSourceDao.allGroups();
    final groups = allGroups.whereType<String>().toList();

    // 检查 widget 是否仍然挂载
    if (!mounted) return;

    String? selectedGroup;
    bool isAddGroup = notifier.isAddGroup;

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('自定义书源分组'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 分组名称输入框（带自动完成）
            Autocomplete<String>(
              optionsBuilder: (TextEditingValue textEditingValue) {
                if (textEditingValue.text.isEmpty) {
                  return groups;
                }
                return groups.where((String option) {
                  return option.toLowerCase().contains(
                    textEditingValue.text.toLowerCase(),
                  );
                });
              },
              onSelected: (String selection) {
                selectedGroup = selection;
              },
              fieldViewBuilder:
                  (context, controller, focusNode, onFieldSubmitted) {
                    return TextField(
                      controller: controller,
                      focusNode: focusNode,
                      decoration: const InputDecoration(
                        labelText: '分组名称',
                        border: OutlineInputBorder(),
                      ),
                    );
                  },
            ),
            const SizedBox(height: 16),

            // 添加到现有分组开关
            SwitchListTile(
              title: const Text('添加到现有分组'),
              value: isAddGroup,
              onChanged: (value) {
                setState(() {
                  isAddGroup = value;
                });
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(
                context,
              ).pop({'group': selectedGroup ?? '', 'isAddGroup': isAddGroup});
            },
            child: const Text('确认'),
          ),
        ],
      ),
    );

    if (result != null && result['group'] != null) {
      final group = result['group'] as String;
      isAddGroup = result['isAddGroup'] as bool;

      setState(() {
        notifier.groupName = group.isEmpty ? null : group;
        notifier.isAddGroup = isAddGroup;
      });
    }
  }

  /// 构建错误视图
  Widget _buildErrorView(String error) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error, color: Colors.red, size: 48),
          const SizedBox(height: 16),
          Text(error, textAlign: TextAlign.center),
        ],
      ),
    );
  }

  /// 构建书源列表
  Widget _buildSourceList(ImportBookSourceState state) {
    return ListView.builder(
      itemCount: state.sources.length,
      itemBuilder: (context, index) {
        final item = state.sources[index];
        return _buildSourceItem(item, index);
      },
    );
  }

  /// 构建书源项
  Widget _buildSourceItem(BookSourceAdapter item, int index) {
    return ListTile(
      leading: Checkbox(
        value: item.isSelected,
        onChanged: (value) {
          if (value != null) {
            notifier.toggleSelect(index);
          }
        },
      ),
      title: Text(
        item.source.bookSourceName,
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
      subtitle: Text(item.source.bookSourceUrl),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 状态标签
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: item.isNew
                  ? Colors.green
                  : item.isUpdate
                  ? Colors.blue
                  : Colors.grey,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              item.isNew
                  ? '新增'
                  : item.isUpdate
                  ? '更新'
                  : '已有',
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
          const SizedBox(width: 8),

          // 编辑按钮
          IconButton(
            icon: const Icon(Icons.edit, size: 20),
            onPressed: () => _showCodeDialog(item.source, index),
            tooltip: '编辑',
          ),
        ],
      ),
      onTap: () {
        notifier.toggleSelect(index);
      },
    );
  }

  /// 显示代码编辑对话框
  Future<void> _showCodeDialog(BookSource source, int index) async {
    // 创建 TextEditingController
    final controller = TextEditingController(
      text: const JsonEncoder.withIndent('  ').convert(source.toJson()),
    );

    try {
      final result = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('编辑书源 - ${source.bookSourceName}'),
          content: SizedBox(
            width: double.maxFinite,
            height: 400,
            child: TextField(
              controller: controller,
              maxLines: null,
              expands: true,
              keyboardType: TextInputType.multiline,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'JSON 格式',
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () {
                // 返回编辑后的 JSON 字符串
                Navigator.of(context).pop(controller.text);
              },
              child: const Text('保存'),
            ),
          ],
        ),
      );

      if (result != null && mounted) {
        try {
          // 解析 JSON 字符串
          final Map<String, dynamic> jsonMap = json.decode(result);
          final newSource = BookSource.fromJson(jsonMap);

          // 更新 Notifier 中的书源列表
          notifier.updateSource(index, newSource);

          // 刷新 UI
          setState(() {});
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text('JSON 解析失败: $e')));
          }
        }
      }
    } finally {
      controller.dispose();
    }
  }

  /// 构建底部操作栏
  Widget _buildFooter(ImportBookSourceState state) {
    final selectAll = state.isSelectAll;
    final selectCount = state.selectCount;
    final totalCount = state.sources.length;

    return Padding(
      padding: const EdgeInsets.all(8),
      child: Row(
        children: [
          // 左侧：全选/取消全选
          Expanded(
            child: TextButton(
              onPressed: () => notifier.toggleSelectAll(),
              child: Text(
                selectAll
                    ? '取消全选 ($selectCount/$totalCount)'
                    : '全选 ($selectCount/$totalCount)',
              ),
            ),
          ),

          // 右侧：取消和确定按钮
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: state.sources.isEmpty || state.isLoading
                ? null
                : () => _confirmImport(),
            child: const Text('导入'),
          ),
        ],
      ),
    );
  }

  /// 确认导入
  Future<void> _confirmImport() async {
    // 显示加载对话框
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      await notifier.importSelected();

      if (mounted) {
        Navigator.of(context).pop(); // 关闭加载对话框

        // 显示成功提示
        final successCount = ref.read(importBookSourceProvider).successCount;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('成功导入 $successCount 个书源')));

        // 关闭对话框
        Navigator.of(context).pop();

        // 如果需要，结束 Activity（对应原项目 Line 64-66）
        // 在 Flutter 中，这意味着关闭承载 Dialog 的父页面
        if (widget.finishOnDismiss && mounted) {
          // 再关闭父页面（FileAssociationScreen 或 OnLineImportScreen）
          Navigator.of(context).pop();
        }
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop(); // 关闭加载对话框
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('导入失败: $e')));
      }
    }
  }
}
