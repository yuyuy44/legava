/// 规则订阅适配器 - 对应原项目的 RuleSubAdapter.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava_flutter/data/entities/rule_sub.dart';
import 'package:legava_flutter/ui/widget/text/accent_bg_text_view.dart';

/// 规则订阅适配器回调接口
abstract class RuleSubCallback {
  void openSubscription(RuleSub ruleSub);
  void editSubscription(RuleSub ruleSub);
  void delSubscription(RuleSub ruleSub);
  void updateSourceSub(List<RuleSub> ruleSubs);
  void upOrder();
}

/// 规则订阅适配器
class RuleSubAdapter extends StatefulWidget {
  final List<RuleSub> subscriptions;
  final RuleSubCallback callback;

  const RuleSubAdapter({
    super.key,
    required this.subscriptions,
    required this.callback,
  });

  @override
  State<RuleSubAdapter> createState() => _RuleSubAdapterState();
}

class _RuleSubAdapterState extends State<RuleSubAdapter> {
  @override
  Widget build(BuildContext context) {
    // 类型标签数组（对应原项目 typeArray = arrayOf(...)）
    // 原项目使用 R.string.book_source / R.string.rss_source / R.string.replace_rule
    final typeArray = [
      'book_source'.getString(context),
      'rss_source'.getString(context),
      'replace_rule'.getString(context),
    ];

    // 空状态 UI（对应原项目 tvEmptyMsg）
    if (widget.subscriptions.isEmpty) {
      return Center(
        child: Text(
          'no_rule_subscriptions'.getString(context),
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
            color: Theme.of(context).disabledColor,
          ),
        ),
      );
    }

    // 拖拽排序列表（对应原项目 ItemTouchHelper + isCanDrag=true）
    return ReorderableListView.builder(
      itemCount: widget.subscriptions.length,
      onReorderItem: _onReorderItem,
      itemBuilder: (context, index) {
        return _buildItem(widget.subscriptions[index], index, typeArray);
      },
    );
  }

  /// 构建列表项（对齐原项目 item_rule_sub.xml ConstraintLayout）
  /// 布局:
  ///   tv_name (16sp, primaryText) - 顶部
  ///   tv_type (AccentBgTextView, 12sp, padding 3dp, radius 2dp) - tv_name 下方左侧
  ///   tv_url (12sp, secondaryText, ellipsize=middle, singleLine) - tv_type 右侧
  ///   iv_edit (36dp, ic_edit, tint=primaryText) - 右侧
  ///   iv_menu_more (36dp, ic_more_vert, tint=primaryText) - 最右
  Widget _buildItem(RuleSub ruleSub, int index, List<String> typeArray) {
    final theme = Theme.of(context);
    return Card(
      key: ValueKey(ruleSub.id),
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: InkWell(
        onTap: () => widget.callback.openSubscription(ruleSub),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // tv_name
              Text(
                ruleSub.name,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontSize: 16,
                  color: theme.textTheme.bodyLarge?.color,
                ),
              ),
              const SizedBox(height: 3),
              // tv_type + tv_url
              Row(
                children: [
                  // tv_type: AccentBgTextView (padding 3dp, textSize 12sp, radius 2dp)
                  AccentBgTextView(
                    text: typeArray[ruleSub.type],
                    radius: 2,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 3,
                      vertical: 3,
                    ),
                    style: const TextStyle(fontSize: 12),
                  ),
                  const SizedBox(width: 3),
                  // tv_url (12sp, secondaryText, ellipsize=middle, singleLine)
                  Expanded(
                    child: Text(
                      ruleSub.url,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 12,
                      ),
                    ),
                  ),
                  // iv_edit + iv_menu_more + drag handle
                  // 拖拽手柄（对应原项目 ItemTouchHelper 拖拽排序）
                  ReorderableDelayedDragStartListener(
                    index: index,
                    child: const Icon(Icons.drag_handle),
                  ),
                  IconButton(
                    iconSize: 20,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 36,
                    ),
                    icon: const Icon(Icons.edit),
                    onPressed: () =>
                        widget.callback.editSubscription(ruleSub),
                    tooltip: 'edit'.getString(context),
                  ),
                  PopupMenuButton<String>(
                    iconSize: 20,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 36,
                    ),
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'del',
                        child: Text('delete'.getString(context)),
                      ),
                    ],
                    onSelected: (value) {
                      if (value == 'del') {
                        widget.callback.delSubscription(ruleSub);
                      }
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 处理拖拽排序（对应原项目 Line 138-146）
  void _onReorderItem(int oldIndex, int newIndex) {
    final item = widget.subscriptions.removeAt(oldIndex);
    widget.subscriptions.insert(newIndex, item);

    // 更新排序到数据库（调用 callback.upOrder）
    widget.callback.upOrder();
  }
}
