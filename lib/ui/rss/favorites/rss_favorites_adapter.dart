/// RSS 收藏适配器 - 对应原项目的 RssFavoritesAdapter.kt
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/data/entities/rss_star.dart';

/// RSS 收藏适配器回调接口
abstract class RssFavoritesCallback {
  void readRss(RssStar rssStar);
  void delStar(RssStar rssStar);
}

/// RSS 收藏适配器
class RssFavoritesAdapter extends StatefulWidget {
  final List<RssStar> favorites;
  final RssFavoritesCallback callback;

  const RssFavoritesAdapter({
    super.key,
    required this.favorites,
    required this.callback,
  });

  @override
  State<RssFavoritesAdapter> createState() => _RssFavoritesAdapterState();
}

class _RssFavoritesAdapterState extends State<RssFavoritesAdapter> {
  @override
  Widget build(BuildContext context) {
    if (widget.favorites.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.star_border, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            Text(
              'no_favorites'.getString(context),
              style: const TextStyle(fontSize: 18, color: Colors.grey),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      itemCount: widget.favorites.length,
      // 对应原项目 recyclerView.addItemDecoration(VerticalDivider(requireContext()))
      separatorBuilder: (context, index) =>
          const Divider(height: 0.5, thickness: 0.5),
      itemBuilder: (context, index) {
        return RepaintBoundary(child: _buildItem(widget.favorites[index]));
      },
    );
  }

  /// 构建列表项（对应原项目 item_rss_article.xml 扁平 ConstraintLayout 布局）
  Widget _buildItem(RssStar star) {
    final hasImage = star.image != null && star.image!.isNotEmpty;

    return InkWell(
      onTap: () => widget.callback.readRss(star),
      onLongPress: () => widget.callback.delStar(star),
      child: Container(
        // 对应原项目固定高度 100dp
        constraints: const BoxConstraints(minHeight: 100),
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 标题和日期（左侧，对应原项目 tv_title + tv_pub_date）
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 标题（对应原项目 tv_title，加粗 16sp，最多 2 行）
                  Text(
                    star.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  // 发布日期（对应原项目 tv_pub_date，12sp，斜体，最多 1 行）
                  if (star.pubDate != null && star.pubDate!.isNotEmpty)
                    Text(
                      star.pubDate!,
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).hintColor,
                        fontStyle: FontStyle.italic,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            // 图片（右侧，对应原项目 image_view，110x68，visibility=gone 默认隐藏）
            if (hasImage)
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: Image.network(
                    star.image!,
                    cacheWidth: 220,
                    width: 110,
                    height: 68,
                    fit: BoxFit.cover,
                    // 对应原项目加载失败时 imageView.gone()
                    errorBuilder: (context, error, stackTrace) {
                      return const SizedBox.shrink();
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
