import 'package:material_ui/material_ui.dart';

import 'manga_adapter.dart';
import 'manga_vh.dart';

/// 条漫滚动视图 - 对应原项目 WebtoonRecyclerView.kt
class WebtoonRecyclerView extends StatefulWidget {
  final MangaAdapter adapter;

  const WebtoonRecyclerView({super.key, required this.adapter});

  @override
  State<WebtoonRecyclerView> createState() => _WebtoonRecyclerViewState();
}

class _WebtoonRecyclerViewState extends State<WebtoonRecyclerView> {
  @override
  Widget build(BuildContext context) {
    // 实现条漫滚动视图（对应原项目 Line 17-28）
    // 这是漫画阅读器的核心组件

    return ListView.builder(
      itemCount: widget.adapter.itemCount,
      itemBuilder: (context, index) {
        // 渲染漫画页面
        final page = widget.adapter.getItem(index);
        if (page == null) {
          return RepaintBoundary(child: MangaVH.loading().buildWidget());
        }

        // RepaintBoundary 隔离整页图片渲染，避免滚动时连带重绘
        return RepaintBoundary(child: MangaVH.content(page).buildWidget());
      },
    );
  }
}
