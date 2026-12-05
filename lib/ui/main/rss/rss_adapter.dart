/// RSS 适配器 - 对应原 Android 项目的 RssAdapter.kt
library;

import 'package:material_ui/material_ui.dart';

/// 订阅源项数据模型
class RssSourceItem {
  final String sourceUrl;
  final String sourceName;
  final String? sourceIcon;
  final bool enabled;
  final int customOrder;

  const RssSourceItem({
    required this.sourceUrl,
    required this.sourceName,
    this.sourceIcon,
    this.enabled = true,
    this.customOrder = 0,
  });
}

/// RSS 适配器回调接口
abstract class RssAdapterCallback {
  /// 点击 订阅源
  void clickSource(RssSourceItem source);

  /// 长按 订阅源（显示菜单）
  void longClickSource(RssSourceItem source);
}

/// RSS 适配器
class RssAdapter extends StatefulWidget {
  final List<RssSourceItem> sources;
  final RssAdapterCallback callback;

  const RssAdapter({super.key, required this.sources, required this.callback});

  @override
  State<RssAdapter> createState() => _RssAdapterState();
}

class _RssAdapterState extends State<RssAdapter> {
  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: widget.sources.length,
      itemBuilder: (context, index) {
        final source = widget.sources[index];
        return _buildRssItem(source);
      },
    );
  }

  /// 构建 订阅源项
  Widget _buildRssItem(RssSourceItem source) {
    return GestureDetector(
      onTap: () => widget.callback.clickSource(source),
      onLongPress: () => widget.callback.longClickSource(source),
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: Theme.of(context)
                .colorScheme
                .surfaceContainerHighest,
            child: source.sourceIcon != null && source.sourceIcon!.isNotEmpty
                ? Image.network(
                    source.sourceIcon!,
                    fit: BoxFit.cover,
                    cacheWidth: 80,
                    errorBuilder: (context, error, stackTrace) {
                      return const Icon(Icons.rss_feed, color: Colors.grey);
                    },
                  )
                : const Icon(Icons.rss_feed, color: Colors.grey),
          ),
          title: Text(
            source.sourceName,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: source.enabled ? null : Colors.grey,
            ),
          ),
          subtitle: Text(
            source.sourceUrl,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12),
          ),
          trailing: Icon(
            source.enabled ? Icons.check_circle : Icons.cancel,
            color: source.enabled ? Colors.green : Colors.red,
            size: 20,
          ),
        ),
      ),
    );
  }
}
