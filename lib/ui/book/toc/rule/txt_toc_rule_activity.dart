import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // Clipboard
import 'dart:convert'; // jsonEncode
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'txt_toc_rule_view_model.dart';
import 'txt_toc_rule_adapter.dart';
import 'txt_toc_rule_edit_dialog.dart';
import 'package:legado_flutter/ui/association/import_txt_toc_rule_dialog.dart'; // 导入对话框

/// TXT 目录规则管理界面 - 对应原 Android 项目的 TxtTocRuleActivity.kt
class TxtTocRuleActivity extends ConsumerWidget {
  const TxtTocRuleActivity({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.watch(txtTocRuleViewModelProvider.notifier);
    final state = ref.watch(txtTocRuleViewModelProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('TXT 目录规则'),
        actions: [
          // 搜索按钮
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
              _showSearchDialog(context, notifier);
            },
          ),
          // 更多操作菜单
          PopupMenuButton<String>(
            onSelected: (value) {
              _handleMenuAction(context, value, notifier, state);
            },
            itemBuilder: (context) => [
              const PopupMenuItem<String>(value: 'import', child: Text('导入规则')),
              const PopupMenuItem<String>(value: 'export', child: Text('导出规则')),
              const PopupMenuItem<String>(value: 'sort', child: Text('排序')),
              const PopupMenuItem<String>(
                value: 'import_default',
                child: Text('导入默认规则'),
              ),
            ],
          ),
        ],
      ),
      body: _buildBody(context, state, notifier),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          _showEditDialog(context, null, notifier);
        },
        child: const Icon(Icons.add),
      ),
    );
  }

  /// 构建主体内容
  Widget _buildBody(
    BuildContext context,
    TxtTocRuleState state,
    TxtTocRuleViewModel notifier,
  ) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.rules.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.rule, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            Text('暂无规则', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () {
                notifier.importDefault();
              },
              icon: const Icon(Icons.download),
              label: const Text('导入默认规则'),
            ),
          ],
        ),
      );
    }

    return ReorderableListView.builder(
      itemCount: state.rules.length,
      onReorder: (oldIndex, newIndex) async {
        // 实现拖拽排序
        if (oldIndex < newIndex) {
          newIndex -= 1;
        }
        final rule = state.rules.removeAt(oldIndex);
        state.rules.insert(newIndex, rule);
        await notifier.reorder();
      },
      itemBuilder: (context, index) {
        final rule = state.rules[index];
        return TxtTocRuleAdapter(
          key: ValueKey(rule.id),
          rule: rule,
          isSelected: state.selectedRules.contains(rule),
          onEnabledChanged: (value) {
            if (value) {
              notifier.enableSelection([rule]);
            } else {
              notifier.disableSelection([rule]);
            }
          },
          onTap: () {
            _showEditDialog(context, rule, notifier);
          },
          onLongPress: () {
            notifier.toggleRuleSelection(rule);
          },
          onMoreActions: () {
            _showRuleActions(context, rule, notifier);
          },
        );
      },
    );
  }

  /// 处理菜单操作
  Future<void> _handleMenuAction(
    BuildContext context,
    String action,
    TxtTocRuleViewModel notifier,
    TxtTocRuleState state,
  ) async {
    switch (action) {
      case 'import':
        // 显示导入对话框（从剪贴板或 URL）
        await _showImportDialog(context, notifier);
        break;
      case 'export':
        // 导出所有规则到剪贴板
        await _exportRules(context, notifier, state);
        break;
      case 'sort':
        // 重新排序
        await notifier.reorder();
        if (!context.mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('已重新排序')));
        break;
      case 'import_default':
        notifier.importDefault();
        break;
    }
  }

  /// 显示编辑对话框
  void _showEditDialog(
    BuildContext context,
    dynamic rule,
    TxtTocRuleViewModel notifier,
  ) {
    showDialog(
      context: context,
      builder: (context) => TxtTocRuleEditDialog(
        rule: rule,
        onSave: (newRule) {
          if (rule == null) {
            notifier.save(newRule);
          } else {
            notifier.update([newRule]);
          }
        },
      ),
    );
  }

  /// 显示规则操作菜单
  void _showRuleActions(
    BuildContext context,
    dynamic rule,
    TxtTocRuleViewModel notifier,
  ) {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('编辑'),
              onTap: () {
                Navigator.pop(context);
                _showEditDialog(context, rule, notifier);
              },
            ),
            ListTile(
              leading: const Icon(Icons.arrow_upward),
              title: const Text('置顶'),
              onTap: () {
                Navigator.pop(context);
                notifier.toTop([rule]);
              },
            ),
            ListTile(
              leading: const Icon(Icons.arrow_downward),
              title: const Text('置底'),
              onTap: () {
                Navigator.pop(context);
                notifier.toBottom([rule]);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete),
              title: const Text('删除'),
              onTap: () {
                Navigator.pop(context);
                _showDeleteConfirmDialog(context, rule, notifier);
              },
            ),
          ],
        ),
      ),
    );
  }

  /// 显示删除确认对话框
  void _showDeleteConfirmDialog(
    BuildContext context,
    dynamic rule,
    TxtTocRuleViewModel notifier,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除规则'),
        content: Text('确定要删除规则 "${rule.name}" 吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              notifier.delete([rule]);
              Navigator.pop(context);
            },
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }

  /// 显示搜索对话框
  Future<void> _showSearchDialog(
    BuildContext context,
    TxtTocRuleViewModel notifier,
  ) async {
    final controller = TextEditingController();

    final searchKey = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('搜索规则'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: '输入规则名称或内容',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, null),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('搜索'),
          ),
        ],
      ),
    );

    if (searchKey != null && context.mounted) {
      await notifier.setSearchKey(searchKey);
    }
  }

  /// 显示导入对话框（对应原项目 showImportDialog Line 206-239）
  Future<void> _showImportDialog(
    BuildContext context,
    TxtTocRuleViewModel notifier,
  ) async {
    final controller = TextEditingController();

    final url = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('在线导入'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: '输入 JSON 文件 URL',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, null),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('导入'),
          ),
        ],
      ),
    );

    if (url == null || url.isEmpty || !context.mounted) return;

    // 显示导入对话框（对话框内部会更新数据库，ViewModel 会自动刷新）
    await showDialog(
      context: context,
      builder: (context) => ImportTxtTocRuleDialog(source: url),
    );
  }

  /// 导出规则到剪贴板（对应原项目 exportResult Line 65-81）
  Future<void> _exportRules(
    BuildContext context,
    TxtTocRuleViewModel notifier,
    TxtTocRuleState state,
  ) async {
    try {
      // 获取所有规则
      final rules = state.rules;

      if (rules.isEmpty) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('没有可导出的规则')));
        return;
      }

      // 转换为 JSON 格式
      final jsonList = rules.map((rule) => rule.toJson()).toList();
      final jsonString = jsonEncode(jsonList);

      // 复制到剪贴板
      await Clipboard.setData(ClipboardData(text: jsonString));

      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('已导出 ${rules.length} 个规则到剪贴板')));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('导出失败: $e')));
    }
  }
}
