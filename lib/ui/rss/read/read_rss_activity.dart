/// RSS 阅读主页面 - 对应原项目的 ReadRssActivity.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:legado_flutter/data/entities/rss_source.dart';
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

  /// 获取 RSS 源（对应原项目 Line 95-97）
  RssSource? getSource() {
    return ref.read(readRssViewModelProvider.notifier).rssSource;
  }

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
    // 更新收藏（对应原项目 Line 189-199）
    final notifier = ref.read(readRssViewModelProvider.notifier);
    final article = notifier.rssArticle;

    if (article != null) {
      // 更新标题和分组
      if (title != null) {
        article.title = title;
      }
      if (group != null) {
        article.group = group;
      }
    }

    // 调用 ViewModel 更新收藏
    notifier.updateFavorite();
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
              // TTS 朗读功能（对应原项目 Line 176, 345-361）
              PopupMenuItem(
                value: 'tts',
                child: Row(
                  children: [
                    Icon(
                      state.isTtsPlaying ? Icons.stop : Icons.volume_up,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(state.isTtsPlaying ? '停止朗读' : '朗读'),
                  ],
                ),
              ),
            ],
            onSelected: (value) async {
              switch (value) {
                case 'refresh':
                  notifier.refresh();
                  break;
                case 'favorite_config':
                  _showFavoriteDialog();
                  break;
                case 'share':
                  // 分享（对应原项目 Line 168-174）
                  final state = ref.read(readRssViewModelProvider);
                  final url = state.url ?? notifier.rssArticle?.link;

                  if (url != null && url.isNotEmpty) {
                    await SharePlus.instance.share(
                      ShareParams(text: url, subject: widget.title ?? 'RSS 文章'),
                    );
                  } else {
                    if (!mounted) return;
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(const SnackBar(content: Text('URL 为空')));
                  }
                  break;
                case 'tts':
                  // TTS 朗读（对应原项目 Line 176, 345-361）
                  final articleContent = notifier.rssArticle?.description;

                  if (articleContent != null && articleContent.isNotEmpty) {
                    // 如果有文章内容，直接朗读
                    await notifier.readAloud(articleContent);
                  } else if (state.content != null &&
                      state.content!.isNotEmpty) {
                    // 如果有加载的内容，朗读内容
                    await notifier.readAloud(state.content!);
                  } else {
                    // 无法获取内容
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('无法获取文章内容，无法朗读')),
                    );
                  }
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

          // 自定义视频播放器覆盖层（对应原项目 Line 368-392）
          // 说明：Flutter 的 webview_flutter 已内置支持全屏视频播放
          // 原项目的 CustomWebChromeClient 在 Flutter 中由 webview_flutter 自动处理
          // 如需自定义控制，可在 VisibleWebView 中添加全屏监听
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
