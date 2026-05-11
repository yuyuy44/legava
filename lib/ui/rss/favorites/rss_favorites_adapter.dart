/// RSS 收藏适配器 - 对应原项目的 RssFavoritesAdapter.kt
library;

import 'package:flutter/material.dart';
import 'package:legado_flutter/data/entities/rss_star.dart';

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
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.star_border, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text('暂无收藏', style: TextStyle(fontSize: 18, color: Colors.grey)),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: widget.favorites.length,
      itemBuilder: (context, index) {
        return _buildItem(widget.favorites[index]);
      },
    );
  }

  /// 构建列表项
  Widget _buildItem(RssStar star) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: InkWell(
        onTap: () => widget.callback.readRss(star),
        onLongPress: () => widget.callback.delStar(star),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 图片（左侧）
              if (star.image != null && star.image!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: Image.network(
                      star.image!,
                      width: 80,
                      height: 80,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          width: 80,
                          height: 80,
                          color: Colors.grey[200],
                          child: const Icon(
                            Icons.broken_image,
                            color: Colors.grey,
                          ),
                        );
                      },
                    ),
                  ),
                ),
              // 标题和日期
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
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
                    if (star.pubDate != null && star.pubDate!.isNotEmpty)
                      Text(
                        star.pubDate!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
