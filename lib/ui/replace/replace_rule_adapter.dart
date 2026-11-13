/// 替换规则适配器 - 对应原 Android 项目的 ReplaceRuleAdapter.kt
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:legava/data/entities/replace_rule.dart';
import 'package:legava/models/replace/replace_preview.dart'; // 生效范围
import 'package:legava/ui/widget/recycler/drag_select_touch_helper.dart';
import 'package:flutter_localization/flutter_localization.dart';

/// 替换规则适配器回调接口
abstract class ReplaceRuleAdapterCallback {
  void update(ReplaceRule rule);
  Future<void> delete(ReplaceRule rule);
  void edit(ReplaceRule rule);
  void toTop(ReplaceRule rule);
  void toBottom(ReplaceRule rule);
  void upOrder();
  void reorder(int oldIndex, int newIndex);
  void upCountView(int selectedCount, int totalCount);
}

/// 替换规则适配器
///
/// 使用 DragSelectReorderableListView（方案 A）实现拖拽多选 + 拖拽排序，
/// 对应原项目 RecyclerView + DragSelectTouchHelper + ItemTouchHelper 三组件协作。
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
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.rule, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            Text(
              'no_replace_rule'.getString(context),
              style: const TextStyle(fontSize: 18, color: Colors.grey),
            ),
          ],
        ),
      );
    }

    // 使用 DragSelectReorderableListView（方案 A 实现）
    // 对应原项目 RecyclerView + DragSelectTouchHelper + ItemTouchHelper 协作
    // DragSelectMode.toggleAndReverse 对齐原项目 Mode.ToggleAndReverse（DragSelectConfig 默认值）
    // slideSelect=true 对齐原项目 activeSlideSelect()：页面打开即处于 SLIDE 选择模式
    return DragSelectReorderableListView(
      itemCount: widget.rules.length,
      callback: _ReplaceRuleDragSelectCallback(
        rules: widget.rules,
        onSelectChange: _handleSelectChange,
      ),
      selectedIndices: _getSelectedIndices(),
      onReorder: (oldIndex, newIndex) {
        widget.callback.reorder(oldIndex, newIndex);
      },
      keyBuilder: (index) => ValueKey(widget.rules[index].id),
      itemBuilder: (context, index) {
        final rule = widget.rules[index];
        final isSelected = widget.selected.contains(rule);
        return _buildRuleItem(rule, isSelected);
      },
    );
  }

  /// 获取已选中项的索引集合（将 `Set<ReplaceRule>` 转换为 `Set<int>`）
  Set<int> _getSelectedIndices() {
    final indices = <int>{};
    for (var i = 0; i < widget.rules.length; i++) {
      if (widget.selected.contains(widget.rules[i])) {
        indices.add(i);
      }
    }
    return indices;
  }

  /// 处理拖拽选择变化（由 DragSelectReorderableListView 调用）
  /// 对齐原项目 ReplaceRuleAdapter.updateSelectState
  void _handleSelectChange(int index, bool selected) {
    if (index < 0 || index >= widget.rules.length) return;
    final rule = widget.rules[index];
    _handleRuleSelect(rule, selected);
  }

  /// 处理单项选择切换（由 Checkbox 调用）
  void _handleRuleSelect(ReplaceRule rule, bool selected) {
    setState(() {
      if (selected) {
        widget.selected.add(rule);
      } else {
        widget.selected.remove(rule);
      }
    });
    widget.callback.upCountView(widget.selected.length, widget.rules.length);
  }

  /// 构建规则项 - 对应原项目 item_replace_rule.xml
  ///
  /// 移除 ReorderableDelayedDragStartListener（由 DragSelectReorderableListView
  /// 内部统一通过 SliverReorderableList + ReorderableDelayedDragStartListener 包装）
  Widget _buildRuleItem(ReplaceRule rule, bool isSelected) {
    return Container(
      // 对应原项目 root.setBackgroundColor(ColorUtils.withAlpha(context.backgroundColor, 0.5f))
      color: Theme.of(context).colorScheme.surfaceContainerHighest
          .withValues(alpha: 0.5),
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: Row(
        children: [
          // 对应原项目 cb_name（CheckBox 带文字，占据剩余空间）
          Expanded(
            child: Row(
              children: [
                Checkbox(
                  value: isSelected,
                  onChanged: (value) {
                    if (value == null) return;
                    _handleRuleSelect(rule, value);
                  },
                ),
                Expanded(
                  // 名称 + 生效范围副标题（起效规则查看：标题/正文/未勾选 + 匹配模式）
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _getDisplayNameGroup(rule),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        _buildScopeSummary(rule),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: rule.isEnabled
                              ? Theme.of(context).colorScheme.onSurfaceVariant
                              : Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // 对应原项目 swt_enabled（启用/禁用开关）
          Switch(
            value: rule.isEnabled,
            onChanged: (value) {
              rule.isEnabled = value;
              widget.callback.update(rule);
            },
          ),
          // 对应原项目 iv_edit（编辑按钮，36dp x 36dp）
          IconButton(
            icon: const Icon(Icons.edit, size: 20),
            onPressed: () => widget.callback.edit(rule),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          ),
          // 对应原项目 iv_menu_more（更多菜单，36dp x 36dp）
          PopupMenuButton<String>(
            onSelected: (value) => _onMenuSelected(value, rule),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'top',
                child: Text('to_top'.getString(context)),
              ),
              PopupMenuItem(
                value: 'bottom',
                child: Text('to_bottom'.getString(context)),
              ),
              PopupMenuItem(
                value: 'delete',
                child: Text('action_del'.getString(context)),
              ),
            ],
          ),
        ],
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

  /// 生效范围摘要（起效规则查看）
  ///
  /// 形如「生效范围: 标题 / 正文 · 正则」，禁用时前缀标记，便于列表内一眼分辨。
  String _buildScopeSummary(ReplaceRule rule) {
    final scope = ReplacePreview.scopeLabels(rule)
        .map((key) => key.getString(context))
        .join(' / ');
    final mode = rule.isRegex
        ? 'replace_mode_regex'.getString(context)
        : 'replace_mode_plain'.getString(context);
    final prefix = rule.isEnabled
        ? 'replace_scope'.getString(context)
        : 'replace_preview_disabled_hint'.getString(context);
    return '$prefix: $scope · $mode';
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
        // 直接调用 callback.delete（确认对话框由 activity 显示，对齐原项目 ReplaceRuleActivity.delete）
        unawaited(widget.callback.delete(rule));
        break;
    }
  }
}

/// 替换规则拖拽选择回调（对齐原项目 ReplaceRuleAdapter.dragSelectCallback）
///
/// 使用 DragSelectMode.toggleAndReverse 模式（DragSelectConfig 默认值），
/// 对应原项目 `Mode.ToggleAndReverse`。选中状态由 _ReplaceRuleAdapterState 维护。
class _ReplaceRuleDragSelectCallback extends DragSelectCallback {
  final List<ReplaceRule> rules;
  final void Function(int index, bool selected) _onSelectChange;

  _ReplaceRuleDragSelectCallback({
    required this.rules,
    required this._onSelectChange,
  });

  @override
  bool isIndexSelectable(int index) => index >= 0 && index < rules.length;

  @override
  void onSelectChange(int index, bool selected) =>
      _onSelectChange(index, selected);
}
