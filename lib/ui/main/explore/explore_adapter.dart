/// 发现页适配器 - 对应原 Android 项目的 ExploreAdapter.kt
library;

import 'package:flutter/material.dart';

/// 书源项数据模型
class BookSourceItem {
  final String bookSourceUrl;
  final String bookSourceName;
  final String? bookSourceGroup;
  final bool enabled;
  final int customOrder;

  const BookSourceItem({
    required this.bookSourceUrl,
    required this.bookSourceName,
    this.bookSourceGroup,
    this.enabled = true,
    this.customOrder = 0,
  });
}

/// 发现页适配器回调接口
abstract class ExploreAdapterCallback {
  /// 点击书源
  void clickSource(BookSourceItem source);

  /// 长按书源（显示菜单）
  void longClickSource(BookSourceItem source);

  /// 探索分类变化
  void exploreKindChanged(int index);
}

/// 发现页适配器
class ExploreAdapter extends StatefulWidget {
  final List<BookSourceItem> sources;
  final ExploreAdapterCallback callback;
  final int exIndex; // 当前选中的探索分类索引

  const ExploreAdapter({
    super.key,
    required this.sources,
    required this.callback,
    this.exIndex = -1,
  });

  @override
  State<ExploreAdapter> createState() => _ExploreAdapterState();
}

class _ExploreAdapterState extends State<ExploreAdapter> {
  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: widget.sources.length,
      itemBuilder: (context, index) {
        final source = widget.sources[index];
        return _buildSourceItem(source, index);
      },
    );
  }

  /// 构建书源项
  Widget _buildSourceItem(BookSourceItem source, int index) {
    return GestureDetector(
      onTap: () => widget.callback.clickSource(source),
      onLongPress: () => widget.callback.longClickSource(source),
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 书源名称
              Row(
                children: [
                  Expanded(
                    child: Text(
                      source.bookSourceName,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: source.enabled ? null : Colors.grey,
                      ),
                    ),
                  ),
                  // 启用状态指示器
                  Icon(
                    source.enabled ? Icons.check_circle : Icons.cancel,
                    color: source.enabled ? Colors.green : Colors.red,
                    size: 20,
                  ),
                ],
              ),

              const SizedBox(height: 4),

              // 书源分组
              if (source.bookSourceGroup != null &&
                  source.bookSourceGroup!.isNotEmpty)
                Text(
                  source.bookSourceGroup!,
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),

              const SizedBox(height: 8),

              // 探索分类标签（Flexbox 布局）
              // TODO: 实现动态加载探索分类
              // 对应原项目: item.exploreKinds
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  Chip(
                    label: const Text('全部'),
                    backgroundColor: widget.exIndex == 0
                        ? Theme.of(context).colorScheme.primaryContainer
                        : Colors.grey[200],
                    onDeleted: widget.exIndex == 0 ? null : () {},
                  ),
                  // TODO: 动态添加其他分类标签
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
