/// 词典规则适配器 - 对应原 Android 项目的 DictRuleAdapter.kt
library;

import 'package:flutter/material.dart';
import 'package:legado_flutter/data/entities/dict_rule.dart';

/// 词典规则适配器回调接口
abstract class DictRuleAdapterCallback {
  void update(DictRule rule);
  void delete(DictRule rule);
  void edit(DictRule rule);
  void upOrder();
  void upCountView(int selectedCount, int totalCount);
}

/// 词典规则适配器
class DictRuleAdapter extends StatefulWidget {
  final List<DictRule> rules;
  final DictRuleAdapterCallback callback;
  final Set<DictRule> selectedRules;

  const DictRuleAdapter({
    super.key,
    required this.rules,
    required this.callback,
    required this.selectedRules,
  });

  @override
  State<DictRuleAdapter> createState() => _DictRuleAdapterState();
}

class _DictRuleAdapterState extends State<DictRuleAdapter> {
  @override
  Widget build(BuildContext context) {
    if (widget.rules.isEmpty) {
      return const Center(child: Text('暂无词典规则'));
    }

    return ListView.builder(
      itemCount: widget.rules.length,
      itemBuilder: (context, index) {
        final rule = widget.rules[index];
        final isSelected = widget.selectedRules.contains(rule);

        return _DictRuleItem(
          rule: rule,
          isSelected: isSelected,
          onToggleSelected: () => _toggleSelection(rule),
          onEnabledChanged: (enabled) => _onEnabledChanged(rule, enabled),
          onEdit: () => widget.callback.edit(rule),
          onDelete: () => widget.callback.delete(rule),
        );
      },
    );
  }

  void _toggleSelection(DictRule rule) {
    setState(() {
      if (widget.selectedRules.contains(rule)) {
        widget.selectedRules.remove(rule);
      } else {
        widget.selectedRules.add(rule);
      }
    });
    widget.callback.upCountView(
      widget.selectedRules.length,
      widget.rules.length,
    );
  }

  void _onEnabledChanged(DictRule rule, bool enabled) {
    final updatedRule = rule.copyWith(enabled: enabled);
    widget.callback.update(updatedRule);
  }
}

/// 词典规则列表项
class _DictRuleItem extends StatelessWidget {
  final DictRule rule;
  final bool isSelected;
  final VoidCallback onToggleSelected;
  final ValueChanged<bool> onEnabledChanged;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _DictRuleItem({
    required this.rule,
    required this.isSelected,
    required this.onToggleSelected,
    required this.onEnabledChanged,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Theme.of(
        context,
      ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
      child: ListTile(
        leading: Checkbox(
          value: isSelected,
          onChanged: (_) => onToggleSelected(),
        ),
        title: Text(rule.name),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 启用/禁用开关
            Switch(
              value: rule.enabled,
              onChanged: (value) => onEnabledChanged(value),
            ),
            // 编辑按钮
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: onEdit,
              tooltip: '编辑',
            ),
            // 删除按钮
            IconButton(
              icon: const Icon(Icons.delete),
              onPressed: onDelete,
              tooltip: '删除',
            ),
          ],
        ),
        onTap: onToggleSelected,
      ),
    );
  }
}
