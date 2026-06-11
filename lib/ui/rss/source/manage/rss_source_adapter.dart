/// RSS 源适配器 - 对应原项目的 RssSourceAdapter.kt
library;

import 'package:flutter/material.dart';
import 'package:legado_flutter/data/entities/rss_source.dart';

/// RSS 源适配器回调接口
/// 对应原项目 RssSourceAdapter.CallBack
abstract class RssSourceCallback {
  void onEdit(RssSource source);
  void onDelete(RssSource source);
  void onToggleEnabled(RssSource source);
  void onToTop(RssSource source);
  void onToBottom(RssSource source);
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

  /// 构建列表项 - 对应原项目 item_rss_source.xml 布局：
  /// cb_source(名称+分组) + swt_enabled(开关) + iv_edit(编辑) + iv_menu_more(更多菜单)
  Widget _buildItem(RssSource source) {
    return ListTile(
      title: Text(source.getDisplayNameGroup()),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // swt_enabled（对应原项目 ThemeSwitch）
          Switch(
            value: source.enabled,
            onChanged: (value) => widget.callback.onToggleEnabled(source),
          ),
          // iv_edit（对应原项目编辑图标按钮）
          IconButton(
            icon: const Icon(Icons.edit, size: 20),
            tooltip: '编辑',
            onPressed: () => widget.callback.onEdit(source),
          ),
          // iv_menu_more（对应原项目更多菜单图标按钮）
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, size: 20),
            tooltip: '更多',
            padding: EdgeInsets.zero,
            onSelected: (value) => _onItemMenuSelected(value, source),
            itemBuilder: (context) => [
              // 对应原项目 rss_source_item.xml 菜单
              const PopupMenuItem(
                value: 'top',
                child: Text('置顶'),
              ),
              const PopupMenuItem(
                value: 'bottom',
                child: Text('置底'),
              ),
              const PopupMenuItem(
                value: 'del',
                child: Text('删除'),
              ),
            ],
          ),
        ],
      ),
      onTap: () => widget.callback.onEdit(source),
      onLongPress: () => widget.callback.onDelete(source),
    );
  }

  /// 列表项更多菜单选择处理（对应原项目 RssSourceAdapter.showMenu）
  void _onItemMenuSelected(String value, RssSource source) {
    switch (value) {
      case 'top':
        widget.callback.onToTop(source);
      case 'bottom':
        widget.callback.onToBottom(source);
      case 'del':
        widget.callback.onDelete(source);
    }
  }
}
