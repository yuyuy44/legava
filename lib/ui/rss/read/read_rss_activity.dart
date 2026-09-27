/// RSS 阅读主页面 - 对应原项目的 ReadRssActivity.kt
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:legava/constants/app_log.dart';
import 'package:legava/data/entities/rss_source.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/helpers/http/cookie_store.dart';
import 'package:legava/helpers/http/http_helper.dart';
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart';
import 'package:legava/services/download_service.dart';
import 'package:legava/ui/association/on_line_import_activity.dart';
import 'package:legava/ui/login/source_login_activity.dart';
import 'package:legava/ui/rss/favorites/rss_favorites_dialog.dart';
import 'package:legava/ui/rss/read/read_rss_view_model.dart';
import 'package:legava/ui/rss/read/visible_web_view.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/java_regex.dart'; // JavaRegex（Java 内联标志兼容层）
import 'package:legava/utils/network_utils.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:legava/helpers/webview_env.dart';
import 'package:legava/utils/app_toast.dart';
import 'package:legava/helpers/download_path_helper.dart';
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
  /// WebView 控制器（用于返回键处理）
  InAppWebViewController? _webViewController;

  /// 页面标题（对应原项目 onPageFinished 中更新标题）
  String? _pageTitle;

  /// 页面加载进度（对应原项目 progressBar，0-100，100时隐藏）
  int _loadingProgress = 0;

  /// 本页数据是否已到位（决定何时创建 WebView）
  ///
  /// readRssViewModelProvider 是 keepAlive，state 会跨页面留存；而 Riverpod
  /// **禁止**在 initState 等生命周期中修改 provider，所以无法在首帧之前清空
  /// 残留状态。改由本页本地标志控制：数据到位前一律不渲染 WebView。
  ///
  /// 否则首帧会拿上一篇的 url/content 建一次 WebView，等 initData 完成后
  /// 再销毁重建 —— Windows 端 InAppWebView 的 dispose/create 会卡死。
  bool _dataReady = false;

  /// 获取订阅源（对应原项目 Line 95-97）
  RssSource? getSource() {
    return ref.read(readRssViewModelProvider.notifier).rssSource;
  }

  @override
  void initState() {
    super.initState();

    // 注意：不能在这里改 provider（Riverpod 禁止在 initState 等生命周期中
    // 修改，会抛 "Tried to modify a provider while the widget tree was
    // building"）。改用本页的 _dataReady 标志控制何时渲染 WebView，见其注释。

    // 初始化数据
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await ref.read(readRssViewModelProvider.notifier).initData(
            origin: widget.origin,
            link: widget.link,
            title: widget.title,
          );
      // 数据到位后才允许渲染 WebView，保证全程只创建一次
      if (mounted) {
        setState(() => _dataReady = true);
      }
    });
  }

  @override
  void dispose() {
    // 不能调用 _webViewController.dispose()。
    //
    // 控制器由 InAppWebView 组件创建并持有：路由 pop 时框架先销毁该组件、
    // 插件随即释放控制器，而本方法在其**之后**执行，再调 dispose() 就是对
    // 已释放对象的使用 —— 抛
    // "A WindowsInAppWebViewController was used after being disposed"，
    // 并导致界面卡死。这里只丢弃引用，释放交给插件。
    _webViewController = null;
    super.dispose();
  }

  /// 显示收藏对话框
  void _showFavoriteDialog() {
    final notifier = ref.read(readRssViewModelProvider.notifier);
    final article = notifier.rssArticle;

    if (article == null) return;

    unawaited(showDialog(
      context: context,
      builder: (context) => RssFavoritesDialog(
        title: article.title,
        group: article.group,
        callback: this,
      ),
    ));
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
    unawaited(notifier.updateFavorite());
  }

  @override
  void deleteFavorite() {
    unawaited(ref.read(readRssViewModelProvider.notifier).delFavorite());
  }

  @override
  Widget build(BuildContext context) {
    // 仅订阅 body 所需字段（content / url），避免 isStarred/isTtsPlaying 变化触发 WebView 重建
    final content = ref.watch(
      readRssViewModelProvider.select((s) => s.content),
    );
    final url = ref.watch(readRssViewModelProvider.select((s) => s.url));
    final notifier = ref.read(readRssViewModelProvider.notifier);

    return PopScope(
      // 对应原项目 onBackPressedDispatcher.addCallback（修复4: 返回键处理）
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        // 提前捕获 Navigator，避免异步安全问题
        final navigator = Navigator.of(context);
        // 检查 WebView 是否可以返回（对应原项目 Line 108-118）
        //
        // 必须先判 mounted 再访问控制器，并吞掉其异常：
        // 组件销毁后控制器即被插件释放，此时调用会抛
        // "WindowsInAppWebViewController was used after being disposed"。
        if (mounted && _webViewController != null) {
          try {
            final canGoBack = await _webViewController!.canGoBack();
            if (canGoBack) {
              unawaited(_webViewController!.goBack());
              return;
            }
          } catch (_) {
            // 控制器已释放，按“不可回退”处理，继续退出页面
          }
        }
        if (!mounted) return;
        navigator.pop(result);
      },
      child: Scaffold(
        appBar: AppBar(
          // 对应原项目 onPageFinished 中更新标题（修复6: 页面标题同步）
          title: Text(
            _pageTitle ?? widget.title ?? 'rss_read'.getString(context),
          ),
          // 关闭按钮固定在左上角（替代默认的返回箭头）：
          // 页面内的前进/后退移至左下角按钮组，与浏览器页统一。
          leading: IconButton(
            icon: const Icon(Icons.close),
            tooltip: 'close'.getString(context),
            onPressed: () => Navigator.of(context).pop(),
          ),
          actions: [
            // 刷新按钮（对应原项目 menu_rss_refresh, showAsAction="always"）
            // 原项目逻辑：refresh { webView.reload() }，即使有内容也会 reload WebView
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: () async {
                // 对应原项目 viewModel.refresh { binding.webView.reload() }
                // 有内容时直接 reload WebView，无内容时先加载内容再 reload
                if (_webViewController != null) {
                  unawaited(_webViewController!.reload());
                }
                unawaited(notifier.refresh());
              },
              tooltip: 'refresh'.getString(context),
            ),
            // 收藏按钮与朗读按钮：通过 Consumer 仅订阅 isStarred/isTtsPlaying，
            // 这些字段变化时不触发 body WebView 重建
            Consumer(
              builder: (context, ref, _) {
                final isStarred = ref.watch(
                  readRssViewModelProvider.select((s) => s.isStarred),
                );
                final isTtsPlaying = ref.watch(
                  readRssViewModelProvider.select((s) => s.isTtsPlaying),
                );
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 收藏按钮（对应原项目 menu_rss_star, showAsAction="always"）
                    // 原项目行为：点击总是先 addFavorite() 再弹对话框，图标用 primaryTextColor 着色
                    IconButton(
                      icon: Icon(isStarred ? Icons.star : Icons.star_border),
                      onPressed: () {
                        // 对应原项目：总是先 addFavorite 再弹配置对话框
                        unawaited(notifier.addFavorite());
                        _showFavoriteDialog();
                      },
                      // tooltip 对齐原项目 ReadRssActivity.kt:323,326:
                      //   已收藏: R.string.in_favorites = "已收藏"
                      //   未收藏: R.string.out_favorites = "未收藏"
                      tooltip: isStarred
                          ? 'in_favorites'.getString(context)
                          : 'out_favorites'.getString(context),
                    ),
                    // 朗读按钮（对应原项目 menu_aloud, showAsAction="ifRoom"）
                    IconButton(
                      icon: Icon(isTtsPlaying ? Icons.stop : Icons.volume_up),
                      onPressed: () =>
                          _startTtsFromWebView(notifier, isTtsPlaying, content),
                      // tooltip 对齐原项目 ReadRssActivity.kt:335,338:
                      //   播放中: R.string.aloud_stop = "朗读停止"
                      //   未播放: R.string.read_aloud = "朗读"
                      tooltip: isTtsPlaying
                          ? 'aloud_stop'.getString(context)
                          : 'read_aloud'.getString(context),
                    ),
                  ],
                );
              },
            ),
            // 分享按钮（对应原项目 menu_share_it, showAsAction="ifRoom"）
            // 原项目逻辑：优先取 binding.webView.url，再取 rssArticle?.link
            IconButton(
              icon: const Icon(Icons.share),
              onPressed: () async {
                // 提前捕获本地化字符串，避免 async 后使用 BuildContext
                final shareSubject =
                    widget.title ?? 'rss_article'.getString(context);
                final nullUrlMsg = 'null_url'.getString(context);
                // 对应原项目 Line 168-174：优先取 WebView 当前 URL
                String? shareUrl;
                if (_webViewController != null) {
                  try {
                    final currentUrl = await _webViewController!.getUrl();
                    shareUrl = currentUrl?.toString();
                  } catch (_) {}
                }
                if (!mounted) return;
                shareUrl ??= notifier.rssArticle?.link ?? url;

                if (shareUrl != null && shareUrl.isNotEmpty) {
                  await SharePlus.instance.share(
                    ShareParams(
                      text: shareUrl,
                      subject: shareSubject,
                    ),
                  );
                } else {
                  AppToast.show(this.context, nullUrlMsg, bottomMargin: 56);
                }
              },
              tooltip: 'share'.getString(context),
            ),
            // 更多菜单（对应原项目 showAsAction="never" 的菜单项）
            PopupMenuButton<String>(
              // 必须显式指定：PopupMenuButton 不会继承 AppBar 的 iconTheme，
              // 未设置时图标用默认色（黑），与同排其它按钮（白）不一致。
              iconColor: Theme.of(context).appBarTheme.foregroundColor,
              itemBuilder: (context) => [
                // 浏览器打开（对应原项目 Line 164-167）
                PopupMenuItem(
                  value: 'open_in_browser',
                  child: Text('open_in_browser'.getString(context)),
                ),
                // 登录（对应原项目 Line 178-180）
                if (getSource()?.loginUrl != null &&
                    getSource()!.loginUrl!.isNotEmpty)
                  PopupMenuItem(
                    value: 'login',
                    child: Text('login'.getString(context)),
                  ),
              ],
              onSelected: (value) async {
                switch (value) {
                  case 'open_in_browser':
                    // 浏览器打开（对应原项目 Line 164-167）
                    // 原项目逻辑：优先取 binding.webView.url
                    String? openUrl;
                    if (_webViewController != null) {
                      try {
                        final currentUrl = await _webViewController!.getUrl();
                        openUrl = currentUrl?.toString();
                      } catch (_) {}
                    }
                    if (!mounted) return;
                    openUrl ??= notifier.rssArticle?.link ?? url;
                    final messenger = ScaffoldMessenger.of(this.context);
                    if (openUrl != null && openUrl.isNotEmpty) {
                      final uri = Uri.tryParse(openUrl);
                      if (uri != null && await canLaunchUrl(uri)) {
                        await launchUrl(
                          uri,
                          mode: LaunchMode.externalApplication,
                        );
                      } else {
                        if (!mounted) return;
                        // 对齐原项目 ContextExtensions.kt:354:
                        //   toastOnUi(e.localizedMessage ?: "open url error")
                        AppToast.showMessenger(
                          messenger,
                          AppI18n.t('open_url_error'),
                          bottomMargin: 56,
                        );
                      }
                    } else {
                      if (!mounted) return;
                      // 对齐原项目 ReadRssActivity.kt:184: toastOnUi("url null")
                      AppToast.showMessenger(
                        messenger,
                        AppI18n.t('url_is_empty'),
                        bottomMargin: 56,
                      );
                    }
                    break;
                  case 'login':
                    // 登录（对应原项目 Line 177-179: startActivity<SourceLoginActivity>）
                    final rssSource = getSource();
                    if (rssSource != null && rssSource.sourceUrl.isNotEmpty) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => SourceLoginActivity(
                            sourceType: 'rssSource',
                            sourceKey: rssSource.sourceUrl,
                          ),
                        ),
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
            //
            // 数据未到位前**不渲染任何 WebView**：provider 是 keepAlive，
            // 此时 state 里还是上一篇的 url/content，若据此创建，initData
            // 完成后就会被销毁重建 —— Windows 端会卡死。
            // 见 _dataReady 的注释。
            if (!_dataReady)
              // 数据未到位：显示加载指示，不能是空白页
              const Center(child: CircularProgressIndicator())
            else if (content != null)
              // HTML 内容使用 WebView 渲染（对应原项目使用 WebView 加载 HTML）
              _buildContentWebView(content, notifier)
            else if (url != null)
              // WebView
              //
              // 刻意**不设 key**：按 key 重建会让 Windows 端走
              // InAppWebView 的 dispose/create，实测直接卡死
              //（[WindowsInAppWebViewWidget] calling "dispose"）。
              // 地址变化改由 VisibleWebView 内部 loadUrl 导航，见其
              // didUpdateWidget —— 复用同一个组件，不销毁重建。
              VisibleWebView(
                initialUrl: url,
                headers: notifier.headerMap.isNotEmpty
                    ? notifier.headerMap
                    : null,
                rssSource: getSource(),
                onWebViewCreated: (controller) {
                  _webViewController = controller;
                },
                onPageFinished: (pageUrl) {
                  unawaited(_updatePageTitle());
                  // 页面加载完成后刷新「后退/前进」可用性
                  unawaited(_updateNavState());
                },
              )
            else
              // 加载中
              const Center(child: CircularProgressIndicator()),
            // 导航按钮组已改为底部工具栏（见 Scaffold.bottomNavigationBar），
            // 不再悬浮在内容之上。
            // 页面加载进度条（对应原项目 progressBar，accentColor 着色，加载完成时隐藏）
            if (_loadingProgress > 0 && _loadingProgress < 100)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: LinearProgressIndicator(
                  value: _loadingProgress / 100.0,
                  backgroundColor: Colors.transparent,
                  // 对齐原项目 ReadRssActivity.kt:221:
                  //   binding.progressBar.fontColor = accentColor
                  valueColor: AlwaysStoppedAnimation<Color>(
                    Color(ThemeConfig.getAccentColor()),
                  ),
                ),
              ),
          ],
        ),
        // 关闭按钮已移到 AppBar 左上角（leading），
        // 原先右下角的悬浮关闭按钮造成两个「关闭」入口，故删除。
        // 导航作为底部工具栏：占独立空间，内容区自动上移，不遮挡内容。
        bottomNavigationBar: _buildNavToolbar(context),
      ),
    );
  }

  /// 从 WebView 提取渲染后的内容进行 TTS 朗读（对应原项目 Line 345-361）
  ///
  /// 原项目逻辑：
  /// 1. binding.webView.evaluateJavascript("document.documentElement.outerHTML")
  /// 2. Jsoup.parse(html).textArray() 提取文本
  /// 3. 使用 TTS 朗读提取的文本
  Future<void> _startTtsFromWebView(
    ReadRssViewModel notifier,
    bool isTtsPlaying,
    String? content,
  ) async {
    // 如果正在朗读，则停止
    if (isTtsPlaying) {
      await notifier.stopReadAloud();
      return;
    }

    // 尝试从 WebView 获取渲染后的 HTML（对应原项目 evaluateJavascript）
    if (_webViewController != null) {
      try {
        final result = await _webViewController!.evaluateJavascript(
          source: 'document.documentElement.outerHTML',
        );

        if (result != null && result is String && result.isNotEmpty) {
          // evaluateJavascript 返回的字符串可能是 JSON 编码的（带引号和转义），
          // 需要解码获取实际 HTML
          String html = result;
          if (html.startsWith('"') && html.endsWith('"')) {
            try {
              html = jsonDecode(html) as String;
            } catch (_) {
              // JSON 解码失败，使用原始字符串
            }
          }

          // 解析 HTML 提取文本（对应原项目 Jsoup.parse(html).textArray()）
          final text = _parseHtmlToText(html);

          if (text.isNotEmpty) {
            await notifier.readAloud(text);
            return;
          }
        }
      } catch (e) {
        AppLog().put('TTS: 从 WebView 提取内容失败: $e');
      }
    }

    // WebView 不可用或提取失败，回退到原始数据
    final articleContent = notifier.rssArticle?.description;
    if (articleContent != null && articleContent.isNotEmpty) {
      await notifier.readAloud(articleContent);
    } else if (content != null && content.isNotEmpty) {
      await notifier.readAloud(content);
    }
    // 原项目无 else 分支提示，朗读失败时静默处理
  }

  /// 解析 HTML 提取纯文本（对应原项目 Jsoup.parse(html).textArray()）
  ///
  /// 剥离 HTML 标签，解码 HTML 实体，返回干净的文本内容
  String _parseHtmlToText(String html) {
    try {
      final document = html_parser.parse(html);
      final body = document.body;
      if (body == null) return '';

      // 收集所有文本节点，按块级元素分段（对应原项目 textArray()）
      final buffer = StringBuffer();
      _extractTextNodes(body, buffer);
      return buffer.toString().trim();
    } catch (e) {
      AppLog().put('HTML 解析失败: $e');
      // 后备方案：正则移除标签
      var text = html.replaceAll(RegExp(r'<[^>]*>'), '');
      text = _decodeHtmlEntities(text);
      return text.trim();
    }
  }

  /// 递归提取 DOM 节点中的文本，块级元素后添加换行（对应原项目 textArray 逻辑）
  void _extractTextNodes(dom.Node node, StringBuffer buffer) {
    // 块级元素标签（对应原项目 Jsoup 块级元素分段行为）
    const blockTags = {
      'p',
      'div',
      'br',
      'h1',
      'h2',
      'h3',
      'h4',
      'h5',
      'h6',
      'li',
      'tr',
      'blockquote',
      'section',
      'article',
      'header',
      'footer',
      'main',
      'aside',
      'nav',
      'details',
      'summary',
    };

    if (node is dom.Text) {
      final text = node.text;
      if (text.isNotEmpty) {
        buffer.write(text);
      }
    } else if (node is dom.Element) {
      final tag = node.localName?.toLowerCase() ?? '';
      final isBlock = blockTags.contains(tag);

      if (tag == 'br') {
        buffer.write('\n');
        return;
      }

      // 块级元素前换行
      if (isBlock && buffer.isNotEmpty && !buffer.toString().endsWith('\n')) {
        buffer.write('\n');
      }

      // 递归处理子节点
      for (final child in node.nodes) {
        _extractTextNodes(child, buffer);
      }

      // 块级元素后换行
      if (isBlock) {
        buffer.write('\n');
      }
    } else {
      // 其他节点类型（如注释等），递归处理子节点
      for (final child in node.nodes) {
        _extractTextNodes(child, buffer);
      }
    }
  }

  /// 解码常见 HTML 实体
  String _decodeHtmlEntities(String text) {
    return text
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&nbsp;', ' ');
  }

  /// 保存图片到下载目录（对应原项目 saveImage Line 265-272）
  Future<void> _saveImage(String webPic) async {
    try {
      final messenger = ScaffoldMessenger.of(context);
      final directory = await DownloadPathHelper.getDownloadDir();

      final fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';
      final filePath = '${directory.path}${Platform.pathSeparator}$fileName';

      // 判断是 URL 还是 Base64 数据（对应原项目 webData2bitmap Line 190-198）
      if (webPic.startsWith('http')) {
        // URL 图片，使用 Dio 下载
        await HttpHelper().dio.download(webPic, filePath);
      } else if (webPic.startsWith('data:')) {
        // Base64 图片
        final base64Data = webPic.split(',').last;
        final bytes = base64Decode(base64Data);
        final file = File(filePath);
        await file.writeAsBytes(bytes);
      } else {
        if (!mounted) return;
        AppToast.showMessenger(
          messenger,
          'unsupported_image_format'.getString(context),
          bottomMargin: 56,
        );
        return;
      }

      if (!mounted) return;
      AppToast.showMessenger(
        messenger,
        'save_image_success_with_arg'.getString(context).replaceAll('%s', fileName),
        bottomMargin: 56,
      );
    } catch (e) {
      AppLog().put(
        'save_image_failed_with_arg'.getString(context).replaceAll('%s', '$e'),
      );
      if (!mounted) return;
      AppToast.show(
        context,
        'save_image_failed_with_arg'.getString(context).replaceAll('%s', '$e'),
        bottomMargin: 56,
      );
    }
  }

  /// 长按图片弹出保存选项（对应原项目 initWebView Line 233-254）
  void _onLongPressHitTestResult(
    InAppWebViewController controller,
    InAppWebViewHitTestResult hitTestResult,
  ) {
    final imgSrc = hitTestResult.extra;
    if (imgSrc == null || imgSrc.isEmpty) return;

    // 对应原项目 HitTestResult.IMAGE_TYPE || SRC_IMAGE_ANCHOR_TYPE
    if (hitTestResult.type == InAppWebViewHitTestResultType.IMAGE_TYPE ||
        hitTestResult.type ==
            InAppWebViewHitTestResultType.SRC_IMAGE_ANCHOR_TYPE) {
      unawaited(showModalBottomSheet(
        context: context,
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.save),
                // R.string.action_save = "保存"
                title: Text('action_save'.getString(context)),
                onTap: () {
                  Navigator.pop(context);
                  unawaited(_saveImage(imgSrc));
                },
              ),
              ListTile(
                leading: const Icon(Icons.folder),
                // R.string.select_folder = "选择文件夹"
                title: Text('select_folder'.getString(context)),
                onTap: () {
                  Navigator.pop(context);
                  // 选择文件夹保存（对应原项目 selectSaveFolder Line 274-284）
                  unawaited(_selectFolderAndSave(imgSrc));
                },
              ),
            ],
          ),
        ),
      ));
    }
  }

  /// 选择文件夹并保存图片（对应原项目 selectSaveFolder Line 274-284）
  Future<void> _selectFolderAndSave(String webPic) async {
    // 提前捕获本地化字符串，避免 async 后使用 BuildContext
    final selectFolderLabel = 'select_folder_to_save'.getString(context);
    try {
      // 实际保存位置由 _saveImage 统一走 DownloadPathHelper 解析
      await _saveImage(webPic);
    } catch (e) {
      AppLog().put('$selectFolderLabel: $e');
    }
  }

  /// 黑白名单过滤（对应原项目 shouldInterceptRequest Line 413-447）
  ///
  /// 如果有黑名单,黑名单匹配返回空白,
  /// 没有黑名单再判断白名单,在白名单中的才通过,
  /// 都没有不做处理
  Future<WebResourceResponse?> _shouldInterceptRequest(
    String url,
    RssSource? source,
  ) async {
    if (source == null) return null;

    // 黑名单过滤
    final blacklist = source.contentBlacklist;
    if (blacklist != null && blacklist.trim().isNotEmpty) {
      final patterns = blacklist.split(',').where((s) => s.trim().isNotEmpty);
      for (final pattern in patterns) {
        try {
          // 原项目: url.startsWith(it) || url.matches(it.toRegex())
          if (url.startsWith(pattern.trim()) ||
              JavaRegex.matches(url, pattern.trim())) {
            // 返回空响应（对应原项目 createEmptyResource Line 470-476）
            return WebResourceResponse(
              contentType: 'text/plain',
              contentEncoding: 'utf-8',
              data: Uint8List(0),
            );
          }
        } catch (e) {
          AppLog().put('黑名单规则正则语法错误 源名称:${source.sourceName} 正则:$pattern');
        }
      }
    } else {
      // 白名单过滤
      final whitelist = source.contentWhitelist;
      if (whitelist != null && whitelist.trim().isNotEmpty) {
        final patterns = whitelist.split(',').where((s) => s.trim().isNotEmpty);
        for (final pattern in patterns) {
          try {
            // 原项目: url.startsWith(it) || url.matches(it.toRegex())
            if (url.startsWith(pattern.trim()) ||
                JavaRegex.matches(url, pattern.trim())) {
              // 在白名单中，允许通过
              return null;
            }
          } catch (e) {
            AppLog().put('白名单规则正则语法错误 源名称:${source.sourceName} 正则:$pattern');
          }
        }
        // 不在白名单中，返回空响应
        return WebResourceResponse(
          contentType: 'text/plain',
          contentEncoding: 'utf-8',
          data: Uint8List(0),
        );
      }
    }

    // 都没有设置，不做处理
    return null;
  }

  /// 注入 Cookie 到 WebView（对应原项目 CookieManager.applyToWebView）
  Future<void> _applyCookiesToWebView(String url) async {
    try {
      final baseUrl = NetworkUtils.getBaseUrl(url);
      if (baseUrl == null) return;

      final cookieStr = cookieStore.getCookie(url);
      if (cookieStr == null || cookieStr.isEmpty) return;

      final cookieManager = CookieManager.instance();
      final cookies = cookieStr.split(';').where((s) => s.trim().isNotEmpty);
      for (final cookie in cookies) {
        final trimmed = cookie.trim();
        final eqIndex = trimmed.indexOf('=');
        if (eqIndex > 0) {
          final name = trimmed.substring(0, eqIndex).trim();
          final value = trimmed.substring(eqIndex + 1).trim();
          await cookieManager.setCookie(
            url: WebUri(baseUrl),
            name: name,
            value: value,
          );
        }
      }
    } catch (e) {
      AppLog().put('ReadRssActivity: 注入 Cookie 失败: $e');
    }
  }

  /// 注入 thisActivity JS 桥接对象（对应原项目 addJavascriptInterface(this, "thisActivity") Line 232）
  ///
  /// 原项目通过 @JavascriptInterface 暴露 isNightTheme() 方法，
  /// Flutter InAppWebView 不支持同步 JS 接口，因此直接注入当前值。
  void _injectThisActivityBridge(InAppWebViewController controller) {
    final isNight = AppConfig.instance.isNightTheme;
    unawaited(controller.evaluateJavascript(
      source:
          '''
      window.thisActivity = {
        isNightTheme: function() { return $isNight; }
      };
    ''',
    ));
  }

  /// 更新页面标题（对应原项目 onPageFinished Line 449-462）
  Future<void> _updatePageTitle() async {
    if (_webViewController == null) return;
    try {
      final title = await _webViewController!.getTitle();
      final url = await _webViewController!.getUrl();
      // 等待期间页面可能已被销毁（onPageFinished 与路由 pop 存在竞态），
      // 此时 setState 会抛 "setState() called after dispose()"
      if (!mounted) return;
      if (title != null &&
          title.isNotEmpty &&
          title != (url?.toString() ?? '') &&
          (url?.toString() ?? '') != 'about:blank' &&
          !(url?.toString() ?? '').contains(title)) {
        setState(() {
          _pageTitle = title;
        });
      } else {
        setState(() {
          _pageTitle = widget.title;
        });
      }
    } catch (e) {
      AppLog().put('获取页面标题失败: $e');
    }
  }

  /// shouldOverrideUrlLoading 完整逻辑（对应原项目 Line 478-519）
  Future<NavigationActionPolicy> _handleShouldOverrideUrlLoading(
    RssSource? source,
    Uri uri,
  ) async {
    // 提前捕获 Navigator 和 ScaffoldMessenger，避免异步后使用 BuildContext
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // 对应原项目 shouldOverrideUrlLoading JS 规则
    final rule = source?.shouldOverrideUrlLoading;
    if (rule != null && rule.isNotEmpty) {
      try {
        final analyzeRule = AnalyzeRule(source: source);
        final result = await analyzeRule.evalJSAsync(
          rule,
          result: uri.toString(),
        );
        if (result == 'true') {
          return NavigationActionPolicy.ALLOW;
        } else if (result is String && result.startsWith('http')) {
          final parsedUri = Uri.tryParse(result);
          if (parsedUri != null) {
            await launchUrl(parsedUri, mode: LaunchMode.externalApplication);
          }
          return NavigationActionPolicy.CANCEL;
        }
        return NavigationActionPolicy.CANCEL;
      } catch (e) {
        AppLog().put('shouldOverrideUrlLoading error: $e');
      }
    }

    // 对应原项目 Line 500-518: scheme 处理
    final scheme = uri.scheme.toLowerCase();
    switch (scheme) {
      case 'http':
      case 'https':
      case 'jsbridge':
        return NavigationActionPolicy.ALLOW;
      case 'legado':
      case 'yuedu':
        // 对应原项目 Line 505-509: 跳转在线导入页面
        if (mounted) {
          navigator.push(
            MaterialPageRoute(
              builder: (context) => OnLineImportActivity(url: uri.toString()),
            ),
          );
        }
        return NavigationActionPolicy.CANCEL;
      default:
        // 对应原项目 Line 512-517:
        //   binding.root.longSnackbar(R.string.jump_to_another_app, R.string.confirm) {
        //     openUrl(url)
        //   }
        // 使用 SnackBar + action 替代 AlertDialog，对齐原项目 longSnackbar 行为
        if (mounted) {
          AppToast.showActionMessenger(
            messenger,
            message: '${'jump_to_another_app'.getString(context)}\n$uri',
            actionLabel: 'confirm'.getString(context),
            duration: const Duration(seconds: 10),
            bottomMargin: 56,
            onAction: () async {
              final parsedUri = Uri.tryParse(uri.toString());
              if (parsedUri != null) {
                await launchUrl(
                  parsedUri,
                  mode: LaunchMode.externalApplication,
                );
              }
            },
          );
        }
        return NavigationActionPolicy.CANCEL;
    }
  }

  /// 是否可后退 / 前进（用于禁用左下角导航按钮，而不是点击后才提示）
  bool _canGoBack = false;
  bool _canGoForward = false;

  /// 刷新导航按钮可用状态
  Future<void> _updateNavState() async {
    final controller = _webViewController;
    if (controller == null) return;
    bool back = false;
    bool forward = false;
    try {
      // 控制器可能已被释放（onPageFinished 与路由 pop 存在竞态），
      // 调用会抛 use-after-dispose，不能让它冒泡
      back = await controller.canGoBack();
      forward = await controller.canGoForward();
    } catch (_) {
      return;
    }
    if (!mounted) return;
    setState(() {
      _canGoBack = back;
      _canGoForward = forward;
    });
  }

  /// 返回上一页（仅回退 WebView 历史，不退出页面）
  ///
  /// 与「关闭」区分：关闭是完全退出页面，不回退历史。
  Future<void> _goBack() async {
    final controller = _webViewController;
    if (controller == null) return;
    try {
      // 控制器可能已被释放，调用会抛 use-after-dispose
      if (await controller.canGoBack()) {
        await controller.goBack();
        await _updateNavState();
      }
    } catch (_) {
      // 已释放，忽略
    }
  }

  /// 底部导航工具栏：后退 / 前进 / 历史记录
  ///
  /// 作为 Scaffold 的 bottomNavigationBar，占据独立空间（内容区自动上移），
  /// 不遮挡正文；按钮靠左排列。与浏览器页保持一致。
  Widget _buildNavToolbar(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(top: BorderSide(color: theme.dividerColor)),
      ),
      child: Row(
        children: [
          const SizedBox(width: 8),
          // 无上一页/下一页时置灰不可点（onPressed 为 null 即禁用），
          // 不再点击后弹提示——提示出现在底部会遮挡工具栏。
          IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'prev_page'.getString(context),
            onPressed: _canGoBack ? _goBack : null,
          ),
          IconButton(
            icon: const Icon(Icons.arrow_forward),
            tooltip: 'next_page'.getString(context),
            onPressed: _canGoForward ? _goForward : null,
          ),
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: 'history'.getString(context),
            onPressed: () => _showHistory(context),
          ),
        ],
      ),
    );
  }

  /// 前进（仅前进 WebView 历史，不退出页面）
  Future<void> _goForward() async {
    final controller = _webViewController;
    if (controller == null) return;
    try {
      // 控制器可能已被释放，调用会抛 use-after-dispose
      if (await controller.canGoForward()) {
        await controller.goForward();
        await _updateNavState();
      }
    } catch (_) {
      // 已释放，忽略
    }
  }

  /// 显示浏览历史，点击可跳转到对应条目
  Future<void> _showHistory(BuildContext context) async {
    final controller = _webViewController;
    if (controller == null) return;

    List<dynamic> items;
    try {
      // 控制器可能已被释放，调用会抛 use-after-dispose
      final history = await controller.getCopyBackForwardList();
      items = history?.list ?? [];
    } catch (_) {
      return;
    }
    if (!context.mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('history'.getString(dialogContext)),
        content: items.isEmpty
            ? const SizedBox.shrink()
            : SizedBox(
                width: double.maxFinite,
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: items.length,
                  itemBuilder: (itemContext, index) {
                    final item = items[index];
                    final title = (item.title?.isNotEmpty ?? false)
                        ? item.title!
                        : (item.url?.toString() ?? '');
                    return ListTile(
                      title: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () {
                        Navigator.pop(dialogContext);
                        unawaited(controller.goTo(historyItem: item));
                      },
                    );
                  },
                ),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('close'.getString(dialogContext)),
          ),
        ],
      ),
    );
  }

  /// 在 HTML 中注入 base 标签（`<base href>`）
  ///
  /// data: URI 加载时不携带 baseUrl，若不注入，正文里的相对路径资源
  ///（图片等）会解析失败。
  static String _insertBaseTag(String html, String baseUrl) {
    final baseTag = '<base href="$baseUrl">';
    final headIndex = html.indexOf('<head>');
    if (headIndex >= 0) {
      return html.replaceFirst('<head>', '<head>$baseTag');
    }
    // 无 `<head>` 时置于开头，浏览器解析时同样生效
    return baseTag + html;
  }

  /// 构建 HTML 内容 WebView（对应原项目使用 WebView 加载 HTML 内容）
  Widget _buildContentWebView(String content, ReadRssViewModel notifier) {
    final source = notifier.rssSource;
    final styledContent = notifier.clHtml(content);

    // 判断是否使用 baseUrl 加载（对应原项目 loadWithBaseUrl）
    final loadWithBaseUrl = source?.loadWithBaseUrl ?? true;
    final baseUrl = source?.sourceUrl ?? '';

    // Windows / iOS 上改用 data: URI 加载（即走 URL 请求路径）。
    //
    // 原因：这两个平台上通过 initialData 加载本地 HTML 时整页空白，
    // 而通过 initialUrlRequest 加载则正常——
    // 实测「浏览器功能可访问网页、RSS 正文全空白」正是这一差异的表现：
    // 浏览器页用 initialUrlRequest 正常，正文页用 initialData 全白。
    // 故这两个平台与浏览器页走同一条加载路径。
    //
    // 数据层已确认会正确产出 content（文章为空 / 查询异常均已回退为按链接打开），
    // 排除数据问题后，两者唯一剩下的差异就是加载方式。
    //
    // data: URI 不携带 baseUrl，故把 <base href> 注入 HTML，
    // 否则正文里的相对路径资源（图片等）无法解析。
    final useDataUri = Platform.isIOS || Platform.isWindows;
    final html = useDataUri && loadWithBaseUrl && baseUrl.isNotEmpty
        ? _insertBaseTag(styledContent, baseUrl)
        : styledContent;

    // 修复5: 夜间模式暗化（对应原项目 setDarkeningAllowed(AppConfig.isNightTheme) Line 230）
    final isNightTheme = AppConfig.instance.isNightTheme;

    return InAppWebView(
      webViewEnvironment: WebViewEnv.instance,
      initialData: useDataUri
          ? null
          : InAppWebViewInitialData(
              data: styledContent,
              baseUrl: loadWithBaseUrl && baseUrl.isNotEmpty
                  ? WebUri(baseUrl)
                  : null,
            ),
      initialUrlRequest: useDataUri
          ? URLRequest(
              url: WebUri(
                Uri.dataFromString(
                  html,
                  mimeType: 'text/html',
                  encoding: utf8,
                ).toString(),
              ),
            )
          : null,
      initialSettings: InAppWebViewSettings(
        // 对应原项目：enableJs == true 时才启用，默认不启用
        javaScriptEnabled: source?.enableJs ?? false,
        useShouldOverrideUrlLoading: true,
        // 对应原项目：builtInZoomControls = true, displayZoomControls = false
        supportZoom: true,
        builtInZoomControls: true,
        displayZoomControls: false,
        useWideViewPort: false,
        // 修复5: 夜间模式暗化
        forceDark: isNightTheme ? ForceDark.ON : ForceDark.OFF,
        // 下载监听（对应原项目 setDownloadListener Line 255-261）
        useOnDownloadStart: true,
      ),
      onWebViewCreated: (controller) {
        _webViewController = controller;
        // 注入 Cookie（对应原项目 CookieManager.applyToWebView）
        unawaited(_applyCookiesToWebView(baseUrl));
        // 对应原项目 addJavascriptInterface(this, "thisActivity") Line 232
        _injectThisActivityBridge(controller);
      },
      shouldOverrideUrlLoading: (controller, navigationAction) async {
        final uri = navigationAction.request.url;
        if (uri == null) return NavigationActionPolicy.ALLOW;
        return _handleShouldOverrideUrlLoading(
          source,
          Uri.parse(uri.toString()),
        );
      },
      // 图片长按保存（对应原项目 setOnLongClickListener Line 233-254）
      onLongPressHitTestResult: (controller, hitTestResult) {
        _onLongPressHitTestResult(controller, hitTestResult);
      },
      // 黑白名单过滤（对应原项目 shouldInterceptRequest Line 413-447）
      shouldInterceptRequest: (controller, request) async {
        final url = request.url.toString();
        return _shouldInterceptRequest(url, source);
      },
      // 修复2: SSL 错误处理（对应原项目 onReceivedSslError handler.proceed() Line 522-528）
      onReceivedServerTrustAuthRequest: (controller, challenge) async {
        return ServerTrustAuthResponse(
          action: ServerTrustAuthResponseAction.PROCEED,
        );
      },
      // 页面加载进度（对应原项目 CustomWebChromeClient.onProgressChanged Line 370-374）
      onProgressChanged: (controller, progress) {
        setState(() {
          _loadingProgress = progress;
        });
      },
      onLoadStop: (controller, url) async {
        // 修复6: 页面标题同步（对应原项目 onPageFinished Line 449-462）
        await _updatePageTitle();

        // 重新注入 thisActivity 桥接对象（页面导航后 JS 上下文会重置）
        _injectThisActivityBridge(controller);

        // 注入自定义 JS（对应原项目 injectJs Line 463-467）
        final injectJs = source?.injectJs;
        if (injectJs != null && injectJs.isNotEmpty) {
          await controller.evaluateJavascript(source: injectJs);
        }
      },
      // 下载监听（对应原项目 setDownloadListener Line 255-261）
      onDownloadStartRequest: (controller, request) async {
        final urlStr = request.url.toString();
        // 对应原项目 URLUtil.guessFileName + URLDecoder.decode
        var fileName =
            request.suggestedFilename ??
            Uri.tryParse(urlStr)?.pathSegments.lastOrNull ??
            urlStr;
        try {
          fileName = Uri.decodeComponent(fileName);
        } catch (_) {
          // 解码失败使用原始文件名
        }
        if (!mounted) return;
        AppToast.showActionContext(
          context,
          message: fileName,
          actionLabel: 'action_download'.getString(context),
          bottomMargin: 56,
          onAction: () {
            unawaited(DownloadService().startDownload(urlStr, fileName: fileName));
          },
        );
      },
    );
  }
}
