import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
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
              ),
            ),

          // 添加书签项
          SliverToBoxAdapter(child: adapter.buildItem(context, positions[i])),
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
class _BookmarkHeaderDelegate extends SliverPersistentHeaderDelegate {
  final String headerText;

  _BookmarkHeaderDelegate({required this.headerText});

  @override
  double get minExtent => 32;

  @override
  double get maxExtent => 32;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      width: double.infinity,
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      color: Theme.of(context).colorScheme.surface,
      alignment: Alignment.centerLeft,
      child: Text(
        headerText,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(_BookmarkHeaderDelegate oldDelegate) {
    return headerText != oldDelegate.headerText;
  }
}
