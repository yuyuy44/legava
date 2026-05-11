/// RSS 阅读主页面 - 对应原项目的 ReadRssActivity.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/ui/rss/read/visible_web_view.dart';
import 'package:legado_flutter/ui/rss/read/read_rss_view_model.dart';
import 'package:legado_flutter/ui/rss/favorites/rss_favorites_dialog.dart';

/// RSS 阅读主页面
class ReadRssActivity extends ConsumerStatefulWidget {
  final String origin;
  final String? link;
  final String? title;

  const ReadRssActivity({
    super.key,
    required this.origin,
    this.link,
    this.title,
  });

  @override
  ConsumerState<ReadRssActivity> createState() => _ReadRssActivityState();
}

class _ReadRssActivityState extends ConsumerState<ReadRssActivity>
    implements RssFavoritesDialogCallback {
  bool _isFullScreen = false;

  @override
  void initState() {
    super.initState();
    // 初始化数据
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(readRssViewModelProvider.notifier)
          .initData(
            origin: widget.origin,
            link: widget.link,
            title: widget.title,
          );
    });
  }

  /// 显示收藏对话框
  void _showFavoriteDialog() {
    final notifier = ref.read(readRssViewModelProvider.notifier);
    final article = notifier.rssArticle;

    if (article == null) return;

    showDialog(
      context: context,
      builder: (context) => RssFavoritesDialog(
        title: article.title,
        group: article.group,
        callback: this,
      ),
    );
  }

  @override
  void updateFavorite(String? title, String? group) {
    // TODO: 实现更新收藏
    ref.read(readRssViewModelProvider.notifier).updateFavorite();
  }

  @override
  void deleteFavorite() {
    ref.read(readRssViewModelProvider.notifier).delFavorite();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(readRssViewModelProvider);
    final notifier = ref.read(readRssViewModelProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title ?? 'RSS 阅读'),
        actions: [
          // 收藏按钮
          IconButton(
            icon: Icon(
              state.isStarred ? Icons.star : Icons.star_border,
              color: state.isStarred ? Colors.amber : null,
            ),
            onPressed: () => notifier.favorite(),
            tooltip: state.isStarred ? '取消收藏' : '收藏',
          ),
          // 更多菜单
          PopupMenuButton<String>(
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'refresh', child: Text('刷新')),
              const PopupMenuItem(
                value: 'favorite_config',
                child: Text('收藏配置'),
              ),
              const PopupMenuItem(value: 'share', child: Text('分享')),
              // TODO: TTS 朗读功能待实现
              // const PopupMenuItem(value: 'tts', child: Text('朗读')),
            ],
            onSelected: (value) {
              switch (value) {
                case 'refresh':
                  notifier.refresh();
                  break;
                case 'favorite_config':
                  _showFavoriteDialog();
                  break;
                case 'share':
                  // TODO: 实现分享功能
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(const SnackBar(content: Text('分享功能待实现')));
                  break;
              }
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          // 内容区域
          if (state.content != null)
            // HTML 内容
            SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: SelectableText(
                state.content!,
                style: const TextStyle(fontSize: 16),
              ),
            )
          else if (state.url != null)
            // WebView
            VisibleWebView(
              initialUrl: state.url!,
              headers: notifier.headerMap.isNotEmpty
                  ? notifier.headerMap
                  : null,
            )
          else
            // 加载中
            const Center(child: CircularProgressIndicator()),

          // TODO: 自定义视频播放器覆盖层
        ],
      ),
      floatingActionButton: _isFullScreen
          ? FloatingActionButton(
              onPressed: () {
                setState(() {
                  _isFullScreen = false;
                });
              },
              child: const Icon(Icons.fullscreen_exit),
            )
          : null,
    );
  }
}
