import 'package:flutter/material.dart';
import 'package:legado_flutter/ui/book/bookmark/bookmark_adapter.dart';

/// 书签列表装饰器 - 对应原项目 BookmarkDecoration
///
/// 在 Flutter 中，我们使用 SliverPersistentHeader 或自定义 Widget
/// 来实现粘性分组头部效果，而不是 RecyclerView.ItemDecoration
class BookmarkDecoration {
  final BookmarkAdapter adapter;

  BookmarkDecoration({required this.adapter});

  /// 构建带粘性头部的书签列表
  ///
  /// 对应原项目的 onDrawOver 方法，实现粘性分组头部效果
  /// 使用 SliverPersistentHeader(pinned: true) 实现粘性头部
  Widget buildStickyHeaderList(BuildContext context, List<int> positions) {
    return CustomScrollView(
      slivers: [
        for (int i = 0; i < positions.length; i++) ...[
          // 如果是分组头部，添加粘性头部
          if (adapter.isItemHeader(positions[i]))
            SliverPersistentHeader(
              pinned: true,
              delegate: _BookmarkHeaderDelegate(
                headerText: adapter.getHeaderText(positions[i]),
                color: Theme.of(context).colorScheme.surfaceContainerHigh,
                textColor: Theme.of(context).colorScheme.primary,
              ),
            ),

          // 添加书签项（不显示内嵌头部，由粘性头部处理）
          SliverToBoxAdapter(
            child: adapter.buildItem(context, positions[i], showHeader: false),
          ),
        ],
      ],
    );
  }

  /// 构建简单的书签列表（不带粘性头部）
  Widget buildSimpleList(BuildContext context, List<int> positions) {
    return ListView.builder(
      itemCount: positions.length,
      itemBuilder: (context, index) {
        return adapter.buildItem(context, positions[index]);
      },
    );
  }
}

/// 书签头部委托 - 用于 SliverPersistentHeader
/// 对应原项目 BookmarkDecoration 中 onDrawOver 绘制的粘性头部
class _BookmarkHeaderDelegate extends SliverPersistentHeaderDelegate {
  final String headerText;
  final Color color;
  final Color textColor;

  _BookmarkHeaderDelegate({
    required this.headerText,
    required this.color,
    required this.textColor,
  });

  @override
  double get minExtent => 40;

  @override
  double get maxExtent => 40;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      width: double.infinity,
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      color: color,
      alignment: Alignment.centerLeft,
      child: Text(
        headerText,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: textColor,
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(_BookmarkHeaderDelegate oldDelegate) {
    return headerText != oldDelegate.headerText ||
        color != oldDelegate.color ||
        textColor != oldDelegate.textColor;
  }
}
