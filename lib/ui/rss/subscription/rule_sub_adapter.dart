/// 规则订阅适配器 - 对应原项目的 RuleSubAdapter.kt
library;

import 'package:flutter/material.dart';
import 'package:legado_flutter/data/entities/rule_sub.dart';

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
  static const typeArray = ['书源', 'RSS源', '替换规则'];

  @override
  Widget build(BuildContext context) {
    if (widget.subscriptions.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.rss_feed, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text('暂无规则订阅', style: TextStyle(fontSize: 18, color: Colors.grey)),
          ],
        ),
      );
    }

    return ReorderableListView.builder(
      itemCount: widget.subscriptions.length,
      onReorder: _onReorder,
      itemBuilder: (context, index) {
        return _buildItem(widget.subscriptions[index], index);
      },
    );
  }

  /// 构建列表项
  Widget _buildItem(RuleSub ruleSub, int index) {
    return Card(
      key: ValueKey(ruleSub.id),
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: _getTypeColor(ruleSub.type),
          child: Text(
            typeArray[ruleSub.type],
            style: const TextStyle(color: Colors.white, fontSize: 12),
          ),
        ),
        title: Text(ruleSub.name),
        subtitle: Text(ruleSub.url),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () => widget.callback.editSubscription(ruleSub),
              tooltip: '编辑',
            ),
            PopupMenuButton<String>(
              itemBuilder: (context) => [
                const PopupMenuItem(value: 'del', child: Text('删除')),
              ],
              onSelected: (value) {
                if (value == 'del') {
                  widget.callback.delSubscription(ruleSub);
                }
              },
            ),
          ],
        ),
        onTap: () => widget.callback.openSubscription(ruleSub),
      ),
    );
  }

  /// 获取类型颜色
  Color _getTypeColor(int type) {
    switch (type) {
      case 0:
        return Colors.blue;
      case 1:
        return Colors.green;
      case 2:
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  /// 处理拖拽排序（对应原项目 Line 138-146）
  void _onReorder(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) {
      newIndex -= 1;
    }

    final item = widget.subscriptions.removeAt(oldIndex);
    widget.subscriptions.insert(newIndex, item);

    // 更新排序到数据库（调用 callback.upOrder）
    widget.callback.upOrder();
  }
}
