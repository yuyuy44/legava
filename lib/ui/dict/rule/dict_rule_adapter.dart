/// 词典规则适配器 - 对应原 Android 项目的 DictRuleAdapter.kt
library;

import 'package:flutter/material.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:legava/data/entities/dict_rule.dart';
import 'package:legava/ui/widget/recycler/drag_select_touch_helper.dart';
import 'package:flutter_localization/flutter_localization.dart';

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
///
/// 使用 DragSelectReorderableListView（方案 A）实现拖拽多选 + 拖拽排序，
/// 对应原项目 RecyclerView + DragSelectTouchHelper + ItemTouchHelper 三组件协作。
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
      return EmptyView(text: 'no_dict_rule'.getString(context));
    }

    // 使用 DragSelectReorderableListView（方案 A 实现）
    // 对应原项目 RecyclerView + DragSelectTouchHelper + ItemTouchHelper 协作
    // DragSelectMode.toggleAndReverse 对齐原项目 Mode.ToggleAndReverse（DragSelectConfig 默认值）
    // slideSelect=true 对齐原项目 activeSlideSelect()：页面打开即处于 SLIDE 选择模式
    return DragSelectReorderableListView(
      itemCount: widget.rules.length,
      callback: _DictRuleDragSelectCallback(
        rules: widget.rules,
        onSelectChange: _handleSelectChange,
      ),
      selectedIndices: _getSelectedIndices(),
      onReorder: (oldIndex, newIndex) {
        // 对应原项目 ItemTouchCallback.swap
        widget.callback.reorder(oldIndex, newIndex);
      },
      keyBuilder: (index) => ValueKey(widget.rules[index].name),
      itemBuilder: (context, index) {
        final rule = widget.rules[index];
        final isSelected = widget.selectedRules.contains(rule);
        return _DictRuleItem(
          rule: rule,
          isSelected: isSelected,
          onToggleSelected: () => _handleRuleSelect(rule, !isSelected),
          onEnabledChanged: (enabled) => _onEnabledChanged(rule, enabled),
          onEdit: () => widget.callback.edit(rule),
          onDelete: () => widget.callback.delete(rule),
        );
      },
    );
  }

  /// 获取已选中项的索引集合（将 `Set<DictRule>` 转换为 `Set<int>`）
  Set<int> _getSelectedIndices() {
    final indices = <int>{};
    for (var i = 0; i < widget.rules.length; i++) {
      if (widget.selectedRules.contains(widget.rules[i])) {
        indices.add(i);
      }
    }
    return indices;
  }

  /// 处理拖拽选择变化（由 DragSelectReorderableListView 调用）
  /// 对齐原项目 DictRuleAdapter.updateSelectState
  void _handleSelectChange(int index, bool selected) {
    if (index < 0 || index >= widget.rules.length) return;
    final rule = widget.rules[index];
    _handleRuleSelect(rule, selected);
  }

  /// 处理单项选择切换（由 _DictRuleItem.onToggleSelected 调用）
  void _handleRuleSelect(DictRule rule, bool selected) {
    setState(() {
      if (selected) {
        widget.selectedRules.add(rule);
      } else {
        widget.selectedRules.remove(rule);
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
///
/// 移除 ReorderableDelayedDragStartListener（由 DragSelectReorderableListView
/// 内部统一通过 SliverReorderableList + ReorderableDelayedDragStartListener 包装）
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
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          color: Theme.of(
            context,
          ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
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
                tooltip: 'edit'.getString(context),
                padding: const EdgeInsets.all(6.0),
                constraints: const BoxConstraints(
                  minWidth: 36.0,
                  minHeight: 36.0,
                ),
              ),
              // 对应原项目 iv_delete (36dp x 36dp, padding=6dp)
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 20),
                onPressed: onDelete,
                tooltip: 'action_del'.getString(context),
                padding: const EdgeInsets.all(6.0),
                constraints: const BoxConstraints(
                  minWidth: 36.0,
                  minHeight: 36.0,
                ),
              ),
            ],
          ),
        ),
        // 对应原项目 binding.recyclerView.addItemDecoration(VerticalDivider(this))
        const Divider(height: 1, thickness: 1),
      ],
    );
  }
}

/// 词典规则拖拽选择回调（对齐原项目 DictRuleAdapter.dragSelectCallback）
///
/// 使用 DragSelectMode.toggleAndReverse 模式（DragSelectConfig 默认值），
/// 对应原项目 `Mode.ToggleAndReverse`。选中状态由 _DictRuleAdapterState 维护。
class _DictRuleDragSelectCallback extends DragSelectCallback {
  final List<DictRule> rules;
  final void Function(int index, bool selected) _onSelectChange;

  _DictRuleDragSelectCallback({
    required this.rules,
    required this._onSelectChange,
  });

  @override
  bool isIndexSelectable(int index) => index >= 0 && index < rules.length;

  @override
  void onSelectChange(int index, bool selected) =>
      _onSelectChange(index, selected);
}
