/// RSS 源适配器 - 对应原项目的 RssSourceAdapter.kt
library;

import 'package:flutter/material.dart';
import 'package:legado_flutter/data/entities/rss_source.dart';

/// RSS 源适配器回调接口
abstract class RssSourceCallback {
  void onEdit(RssSource source);
  void onDelete(RssSource source);
  void onToggleEnabled(RssSource source);
}

/// RSS 源适配器
class RssSourceAdapter extends StatefulWidget {
  final List<RssSource> sources;
  final RssSourceCallback callback;

  const RssSourceAdapter({
    super.key,
    required this.sources,
    required this.callback,
  });

  @override
  State<RssSourceAdapter> createState() => _RssSourceAdapterState();
}

class _RssSourceAdapterState extends State<RssSourceAdapter> {
  @override
  Widget build(BuildContext context) {
    if (widget.sources.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.rss_feed, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text('暂无RSS源', style: TextStyle(fontSize: 18, color: Colors.grey)),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: widget.sources.length,
      itemBuilder: (context, index) {
        return _buildItem(widget.sources[index]);
      },
    );
  }

  Widget _buildItem(RssSource source) {
    return ListTile(
      title: Text(source.sourceName),
      subtitle: Text(source.sourceUrl),
      trailing: Switch(
        value: source.enabled,
        onChanged: (value) => widget.callback.onToggleEnabled(source),
      ),
      onTap: () => widget.callback.onEdit(source),
      onLongPress: () => widget.callback.onDelete(source),
    );
  }
}
