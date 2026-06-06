/// 替换规则适配器 - 对应原 Android 项目的 ReplaceRuleAdapter.kt
library;

import 'package:flutter/material.dart';
import 'package:legado_flutter/data/entities/replace_rule.dart';

/// 替换规则适配器回调接口
abstract class ReplaceRuleAdapterCallback {
  void update(ReplaceRule rule);
  void delete(ReplaceRule rule);
  void edit(ReplaceRule rule);
  void toTop(ReplaceRule rule);
  void toBottom(ReplaceRule rule);
  void upOrder();
  void reorder(int oldIndex, int newIndex);
  void upCountView(int selectedCount, int totalCount);
}

/// 替换规则适配器
class ReplaceRuleAdapter extends StatefulWidget {
  final List<ReplaceRule> rules;
  final ReplaceRuleAdapterCallback callback;
  final Set<ReplaceRule> selected;

  const ReplaceRuleAdapter({
    super.key,
    required this.rules,
    required this.callback,
    required this.selected,
  });

  @override
  State<ReplaceRuleAdapter> createState() => _ReplaceRuleAdapterState();
}

class _ReplaceRuleAdapterState extends State<ReplaceRuleAdapter> {
  @override
  Widget build(BuildContext context) {
    if (widget.rules.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.rule, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text('暂无替换规则', style: TextStyle(fontSize: 18, color: Colors.grey)),
          ],
        ),
      );
    }

    return ReorderableListView.builder(
      itemCount: widget.rules.length,
      onReorderItem: (int oldIndex, int newIndex) {
        widget.callback.reorder(oldIndex, newIndex);
      },
      itemBuilder: (context, index) {
        final rule = widget.rules[index];
        return _buildRuleItem(rule);
      },
    );
  }

  /// 构建规则项
  Widget _buildRuleItem(ReplaceRule rule) {
    final isSelected = widget.selected.contains(rule);

    return Card(
      key: ValueKey(rule.id),
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: ListTile(
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ReorderableDragStartListener(
              index: widget.rules.indexOf(rule),
              child: const Icon(Icons.drag_handle, color: Colors.grey),
            ),
            Checkbox(
              value: isSelected,
              onChanged: (value) {
                setState(() {
                  if (value == true) {
                    widget.selected.add(rule);
                  } else {
                    widget.selected.remove(rule);
                  }
                });
                widget.callback.upCountView(
                  widget.selected.length,
                  widget.rules.length,
                );
              },
            ),
          ],
        ),
        title: Text(
          _getDisplayNameGroup(rule),
          style: TextStyle(
            decoration: rule.isEnabled ? null : TextDecoration.lineThrough,
            color: rule.isEnabled ? null : Colors.grey,
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 启用/禁用开关
            Switch(
              value: rule.isEnabled,
              onChanged: (value) {
                rule.isEnabled = value;
                widget.callback.update(rule);
              },
            ),
            // 编辑按钮
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () => widget.callback.edit(rule),
            ),
            // 更多菜单
            PopupMenuButton<String>(
              onSelected: (value) => _onMenuSelected(value, rule),
              itemBuilder: (context) => [
                const PopupMenuItem(value: 'top', child: Text('置顶')),
                const PopupMenuItem(value: 'bottom', child: Text('置底')),
                const PopupMenuItem(value: 'delete', child: Text('删除')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 获取显示名称（含分组）
  String _getDisplayNameGroup(ReplaceRule rule) {
    if (rule.group != null && rule.group!.isNotEmpty) {
      return '${rule.name} [${rule.group}]';
    }
    return rule.name;
  }

  /// 菜单选择处理
  void _onMenuSelected(String value, ReplaceRule rule) {
    switch (value) {
      case 'top':
        widget.callback.toTop(rule);
        break;
      case 'bottom':
        widget.callback.toBottom(rule);
        break;
      case 'delete':
        _confirmDelete(rule);
        break;
    }
  }

  /// 确认删除对话框
  Future<void> _confirmDelete(ReplaceRule rule) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认删除'),
        content: Text('确定要删除规则「${rule.name}」吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      widget.selected.remove(rule);
      widget.callback.delete(rule);
    }
  }
}
