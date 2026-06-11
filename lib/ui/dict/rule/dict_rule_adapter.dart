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
  void reorder(int oldIndex, int newIndex);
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

    // 对应原项目 ItemTouchCallback(isCanDrag = true) + ReorderableListView
    return ReorderableListView.builder(
      itemCount: widget.rules.length,
      onReorderItem: (int oldIndex, int newIndex) {
        // 对应原项目 ItemTouchCallback.swap
        widget.callback.reorder(oldIndex, newIndex);
      },
      itemBuilder: (context, index) {
        final rule = widget.rules[index];
        final isSelected = widget.selectedRules.contains(rule);

        return _DictRuleItem(
          key: ValueKey(rule.name),
          rule: rule,
          index: index,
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

/// 词典规则列表项 - 对应原项目 item_dict_rule.xml
///
/// 原项目布局结构：
/// LinearLayout (horizontal, padding=8dp, gravity=center)
///   ├── ThemeCheckBox (cb_name, weight=1, 带文字)
///   ├── ThemeSwitch (swt_enabled, marginLeft/Right=6dp)
///   ├── AppCompatImageView (iv_edit, 36dp x 36dp, padding=6dp)
///   └── AppCompatImageView (iv_delete, 36dp x 36dp, padding=6dp)
class _DictRuleItem extends StatelessWidget {
  final DictRule rule;
  final int index;
  final bool isSelected;
  final VoidCallback onToggleSelected;
  final ValueChanged<bool> onEnabledChanged;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _DictRuleItem({
    super.key,
    required this.rule,
    required this.index,
    required this.isSelected,
    required this.onToggleSelected,
    required this.onEnabledChanged,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    // 对应原项目 root.setBackgroundColor(ColorUtils.withAlpha(context.backgroundColor, 0.5f))
    return ReorderableDelayedDragStartListener(
      index: index,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            color: Theme.of(context)
                .colorScheme
                .surfaceContainerHighest
                .withValues(alpha: 0.5),
            // 对应原项目 LinearLayout padding=8dp
            padding: const EdgeInsets.all(8.0),
            child: Row(
              children: [
                // 对应原项目 cb_name (CheckBox, weight=1, 带文字)
                Expanded(
                  child: Row(
                    children: [
                      Checkbox(
                        value: isSelected,
                        onChanged: (_) => onToggleSelected(),
                      ),
                      Expanded(
                        child: Text(
                          rule.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                // 对应原项目 swt_enabled (Switch, marginLeft/Right=6dp)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6.0),
                  child: Switch(
                    value: rule.enabled,
                    onChanged: (value) => onEnabledChanged(value),
                  ),
                ),
                // 对应原项目 iv_edit (36dp x 36dp, padding=6dp)
                IconButton(
                  icon: const Icon(Icons.edit, size: 20),
                  onPressed: onEdit,
                  tooltip: '编辑',
                  padding: const EdgeInsets.all(6.0),
                  constraints:
                      const BoxConstraints(minWidth: 36.0, minHeight: 36.0),
                ),
                // 对应原项目 iv_delete (36dp x 36dp, padding=6dp)
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 20),
                  onPressed: onDelete,
                  tooltip: '删除',
                  padding: const EdgeInsets.all(6.0),
                  constraints:
                      const BoxConstraints(minWidth: 36.0, minHeight: 36.0),
                ),
              ],
            ),
          ),
          // 对应原项目 binding.recyclerView.addItemDecoration(VerticalDivider(this))
          const Divider(height: 1, thickness: 1),
        ],
      ),
    );
  }
}
