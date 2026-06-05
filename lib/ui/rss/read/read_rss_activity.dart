/// RSS 阅读主页面 - 对应原项目的 ReadRssActivity.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:legado_flutter/data/entities/rss_source.dart';
import 'package:legado_flutter/models/analyze_rule/analyze_rule_tool.dart';
import 'package:legado_flutter/constants/app_log.dart';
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
          // 收藏按钮（对应原项目 Line 163-180）
          IconButton(
            icon: Icon(
              state.isStarred ? Icons.star : Icons.star_border,
              color: state.isStarred ? Colors.amber : null,
            ),
            onPressed: () {
              // 收藏时弹出 RssFavoritesDialog（对应原项目 Line 189-199）
              if (state.isStarred) {
                // 已收藏，弹出配置对话框
                _showFavoriteDialog();
              } else {
                // 未收藏，先添加收藏再弹出配置对话框
                notifier.addFavorite();
                _showFavoriteDialog();
              }
            },
            tooltip: state.isStarred ? '收藏配置' : '收藏',
          ),
          // 更多菜单
          PopupMenuButton<String>(
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'refresh', child: Text('刷新')),
              // 浏览器打开（对应原项目 Line 164-167）
              const PopupMenuItem(
                value: 'open_in_browser',
                child: Text('浏览器打开'),
              ),
              // 登录（对应原项目 Line 178-180）
              if (getSource()?.loginUrl != null &&
                  getSource()!.loginUrl!.isNotEmpty)
                const PopupMenuItem(
                  value: 'login',
                  child: Text('登录'),
                ),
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
                case 'open_in_browser':
                  // 浏览器打开（对应原项目 Line 164-167）
                  final url = notifier.rssArticle?.link ?? state.url;
                  final messenger = ScaffoldMessenger.of(context);
                  if (url != null && url.isNotEmpty) {
                    final uri = Uri.tryParse(url);
                    if (uri != null && await canLaunchUrl(uri)) {
                      await launchUrl(uri, mode: LaunchMode.externalApplication);
                    } else {
                      if (!mounted) return;
                      messenger.showSnackBar(
                        const SnackBar(content: Text('无法打开链接')),
                      );
                    }
                  } else {
                    if (!mounted) return;
                    messenger.showSnackBar(
                      const SnackBar(content: Text('URL 为空')),
                    );
                  }
                  break;
                case 'login':
                  // 登录（对应原项目 Line 178-180）
                  final loginUrl = getSource()?.loginUrl;
                  if (loginUrl != null && loginUrl.isNotEmpty) {
                    final uri = Uri.tryParse(loginUrl);
                    if (uri != null) {
                      await launchUrl(uri, mode: LaunchMode.externalApplication);
                    }
                  }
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
          // 内容区域（对应原项目 Line 368-392）
          if (state.content != null)
            // HTML 内容使用 WebView 渲染（对应原项目使用 WebView 加载 HTML）
            _buildContentWebView(state, notifier)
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

  /// 构建 HTML 内容 WebView（对应原项目使用 WebView 加载 HTML 内容）
  Widget _buildContentWebView(ReadRssState state, ReadRssViewModel notifier) {
    final source = notifier.rssSource;
    final content = state.content ?? '';
    final styledContent = notifier.clHtml(content);

    // 判断是否使用 baseUrl 加载（对应原项目 loadWithBaseUrl）
    final loadWithBaseUrl = source?.loadWithBaseUrl ?? true;
    final baseUrl = source?.sourceUrl ?? '';

    return InAppWebView(
      initialData: InAppWebViewInitialData(
        data: styledContent,
        baseUrl: loadWithBaseUrl && baseUrl.isNotEmpty ? WebUri(baseUrl) : null,
      ),
      initialSettings: InAppWebViewSettings(
        javaScriptEnabled: source?.enableJs ?? true,
        useShouldOverrideUrlLoading: true,
        supportZoom: false,
        useWideViewPort: false,
      ),
      shouldOverrideUrlLoading: (controller, navigationAction) async {
        // 对应原项目 shouldOverrideUrlLoading 规则
        final rule = source?.shouldOverrideUrlLoading;
        if (rule != null && rule.isNotEmpty) {
          try {
            final analyzeRule = AnalyzeRule(source: source);
            final result = analyzeRule.evalJS(
              rule,
              result: navigationAction.request.url.toString(),
            );
            if (result == 'true') {
              return NavigationActionPolicy.ALLOW;
            } else if (result is String && result.startsWith('http')) {
              // 重定向到新URL，使用系统浏览器打开
              final uri = Uri.tryParse(result);
              if (uri != null) {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              }
              return NavigationActionPolicy.CANCEL;
            }
            return NavigationActionPolicy.CANCEL;
          } catch (e) {
            AppLog().put('shouldOverrideUrlLoading error: $e');
          }
        }
        // 默认允许导航
        return NavigationActionPolicy.ALLOW;
      },
      onLoadStop: (controller, url) async {
        // 注入自定义 JS（对应原项目 injectJs）
        final injectJs = source?.injectJs;
        if (injectJs != null && injectJs.isNotEmpty) {
          await controller.evaluateJavascript(source: injectJs);
        }
      },
    );
  }
}
