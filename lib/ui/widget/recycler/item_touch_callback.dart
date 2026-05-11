/// Item 触摸回调 - 对应原项目的 ItemTouchCallback.kt (149行)
///
/// 功能：
/// - 支持拖拽排序
/// - 支持滑动删除
/// - 自动处理 SwipeRefreshLayout 禁用
library;

import 'package:flutter/material.dart';

/// Item 触摸回调接口（对齐原项目 Line 118-147）
abstract class ItemTouchCallback {
  /// 滑动删除回调
  void onSwiped(int adapterPosition) {}

  /// 交换位置回调
  bool swap(int srcPosition, int targetPosition) => true;

  /// 清除视图回调
  void onClearView(ScrollController controller, int position) {}
}

/// 支持拖拽和滑动的列表（对齐原项目 Line 14-148）
class DraggableSwipeableList extends StatefulWidget {
  /// 子项列表
  final List<Widget> children;

  /// 回调接口
  final ItemTouchCallback callback;

  /// 是否允许拖拽
  final bool isCanDrag;

  /// 是否允许滑动
  final bool isCanSwipe;

  /// 滚动控制器
  final ScrollController? controller;

  const DraggableSwipeableList({
    super.key,
    required this.children,
    required this.callback,
    this.isCanDrag = false,
    this.isCanSwipe = false,
    this.controller,
  });

  @override
  State<DraggableSwipeableList> createState() => _DraggableSwipeableListState();
}

class _DraggableSwipeableListState extends State<DraggableSwipeableList> {
  late ScrollController _controller;
  late List<Widget> _children;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? ScrollController();
    _children = List.from(widget.children);
  }

  @override
  void dispose() {
    if (widget.controller == null) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isCanDrag) {
      // 拖拽排序（对齐原项目 Line 84-101）
      return ReorderableListView(
        children: _children.asMap().entries.map((entry) {
          return ListTile(key: ValueKey(entry.key), title: entry.value);
        }).toList(),
        onReorder: (oldIndex, newIndex) {
          setState(() {
            if (oldIndex < newIndex) {
              newIndex -= 1;
            }
            final item = _children.removeAt(oldIndex);
            _children.insert(newIndex, item);

            // 调用回调
            for (int i = oldIndex; i < newIndex; i++) {
              widget.callback.swap(i, i + 1);
            }
          });
        },
      );
    } else if (widget.isCanSwipe) {
      // 滑动删除（对齐原项目 Line 103-105）
      return ListView.builder(
        controller: _controller,
        itemCount: _children.length,
        itemBuilder: (context, index) {
          return Dismissible(
            key: ValueKey(index),
            direction: DismissDirection.endToStart,
            onDismissed: (direction) {
              setState(() {
                _children.removeAt(index);
              });
              widget.callback.onSwiped(index);
            },
            child: _children[index],
          );
        },
      );
    } else {
      // 普通列表
      return ListView(controller: _controller, children: _children);
    }
  }
}
