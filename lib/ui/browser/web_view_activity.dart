/// WebView 验证页面
///
/// 用于显示网页并处理验证
///
/// 对应原项目: io.legado.app.ui.browser.WebViewActivity
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/bootstrap/app_container.dart'; // appContainer（全局唯一容器）
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/app_toast.dart';
import 'package:legava/utils/url_encoder.dart'; // UrlEncoder（java.net.URLDecoder 语义）
import 'package:legava/helpers/download_path_helper.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:file_selector/file_selector.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/http/cookie_store.dart';
import 'package:legava/helpers/source/source_verification_help.dart';
import 'package:legava/helpers/source/source_help.dart';
import 'package:legava/models/analyze_rule/analyze_url.dart';
import 'package:legava/models/download.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/ui/association/on_line_import_activity.dart';
import 'package:legava/ui/browser/web_view_model.dart';
import 'package:legava/helpers/webview_env.dart';

/// WebView 验证页面
class WebViewVerificationPage extends StatefulWidget {
  /// URL
  final String url;

  /// 标题
  final String title;

  /// 源的键
  final String sourceKey;

  /// 源名称
  final String sourceName;

  /// 是否保存结果
  final bool? saveResult;

  /// 成功后是否重新获取
  final bool? refetchAfterSuccess;

  /// 请求头（对应原项目 WebViewModel.headerMap）
  final Map<String, String> headerMap;

  /// HTML 内容（对应原项目 WebViewModel.html）
  ///
  /// 当为 POST 请求时，viewModel.initData 会获取 HTML 内容
  /// 如果 html 不为空，使用 loadDataWithBaseURL 加载（对应原项目 Line 78）
  final String? html;

  const WebViewVerificationPage({
    super.key,
    required this.url,
    required this.title,
    required this.sourceKey,
    required this.sourceName,
    this.saveResult = false,
    this.refetchAfterSuccess = true,
    this.headerMap = const {},
    this.html,
  });

  @override
  State<WebViewVerificationPage> createState() =>
      _WebViewVerificationPageState();
}

class _WebViewVerificationPageState extends State<WebViewVerificationPage> {
  InAppWebViewController? _controller;
  double _progress = 0;
  String _currentUrl = '';
  bool _isCloudflareChallenge = false; // 标记是否是 Cloudflare 挑战
  bool _isFullScreen = false; // 全屏模式（对应原项目 isFullScreen）
  String _pageTitle = ''; // 页面标题（对应原项目从 WebView 获取的标题）

  /// WebView ViewModel（对应原项目 WebViewModel）
  ///
  /// 走全局容器取 notifier：WebViewModel 是 Riverpod Notifier，手工 `new` 出来的
  /// 实例没有绑定 element，一旦调到读写 `state` 的方法就会抛 StateError。
  /// `webViewModelProvider` 是 keepAlive，每次取到的是同一实例。
  WebViewModel get _viewModel =>
      appContainer.read(webViewModelProvider.notifier);

  @override
  void dispose() {
    // 对应原项目 finish() 中调用 SourceVerificationHelp.checkResult
    if (widget.sourceKey.isNotEmpty) {
      SourceVerificationHelp.checkResult(widget.sourceKey);
    }
    // 退出全屏模式，恢复系统 UI
    if (_isFullScreen) {
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    }
    // 不调用 _controller.dispose()：控制器由 InAppWebView 组件创建并持有，
    // 组件销毁时插件已将其释放；此处再释放就是 use-after-dispose，
    // Windows 端会抛
    // "A WindowsInAppWebViewController was used after being disposed"。
    _controller = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 使用 PopScope 处理返回键（对应原项目 onBackPressedDispatcher）
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        await _handleBackButton();
      },
      child: Scaffold(
        appBar: _isFullScreen
            ? null
            : AppBar(
                title: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _pageTitle.isNotEmpty ? _pageTitle : widget.title,
                      style: const TextStyle(fontSize: 18),
                    ),
                    if (widget.sourceName.isNotEmpty)
                      Text(
                        widget.sourceName,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.normal,
                          color: Theme.of(context).hintColor,
                        ),
                      ),
                  ],
                ),
                // 关闭按钮固定在左上角，与其他 webview 页面统一。
                // 页面内的后退/前进/历史移至左下角按钮组。
                leading: IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: 'close'.getString(context),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                actions: [
                  // 完成按钮（对应原项目 menu_ok，showAsAction="always"，自动保存验证结果或直接关闭）
                  IconButton(
                    icon: const Icon(Icons.check),
                    onPressed: _onOkPressed,
                  ),
                  // 更多菜单（对应原项目 web_view.xml）
                  PopupMenuButton<String>(
                    iconColor: Theme.of(context).appBarTheme.foregroundColor,
                    tooltip: 'more_options'.getString(context),
                    onSelected: _onMenuSelected,
                    itemBuilder: (context) => [
                      // 在浏览器中打开（对应原项目 menu_open_in_browser）
                      PopupMenuItem(
                        value: 'open_in_browser',
                        child: Row(
                          children: [
                            const Icon(Icons.open_in_browser),
                            const SizedBox(width: 8),
                            Text('open_in_browser'.getString(context)),
                          ],
                        ),
                      ),
                      // 复制URL（对应原项目 menu_copy_url）
                      PopupMenuItem(
                        value: 'copy_url',
                        child: Row(
                          children: [
                            const Icon(Icons.content_copy),
                            const SizedBox(width: 8),
                            Text('copy_url_label'.getString(context)),
                          ],
                        ),
                      ),
                      // 全屏（对应原项目 menu_full_screen）
                      PopupMenuItem(
                        value: 'full_screen',
                        child: Row(
                          children: [
                            Icon(
                              _isFullScreen
                                  ? Icons.fullscreen_exit
                                  : Icons.fullscreen,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _isFullScreen
                                  ? 'exit_full_screen'.getString(context)
                                  : 'full_screen'.getString(context),
                            ),
                          ],
                        ),
                      ),
                      // 禁用书源（对应原项目 menu_disable_source，visible=false 默认隐藏）
                      if (widget.sourceKey.isNotEmpty)
                        PopupMenuItem(
                          value: 'disable_source',
                          child: Row(
                            children: [
                              const Icon(Icons.block),
                              const SizedBox(width: 8),
                              Text('disable_book_source'.getString(context)),
                            ],
                          ),
                        ),
                      // 删除书源（对应原项目 menu_delete_source，visible=false 默认隐藏）
                      if (widget.sourceKey.isNotEmpty)
                        PopupMenuItem(
                          value: 'delete_source',
                          child: Row(
                            children: [
                              const Icon(Icons.delete),
                              const SizedBox(width: 8),
                              Text('delete_book_source'.getString(context)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
        body: Stack(
          children: [
            Column(
              children: [
                // 进度条
                if (_progress < 1.0) LinearProgressIndicator(value: _progress),

                // WebView
                Expanded(
                  child: InAppWebView(
                    // 修复2b: loadDataWithBaseURL（对应原项目 Line 75-79）
                    // 原项目逻辑: 如果 html 不为空，使用 loadDataWithBaseURL 加载；否则使用 loadUrl
                    // Flutter 中: 如果 html 不为空，使用 initialData 加载；否则使用 initialUrlRequest
                    webViewEnvironment: WebViewEnv.instance,
                    initialData:
                        (widget.html != null && widget.html!.isNotEmpty)
                        ? InAppWebViewInitialData(
                            data: widget.html!,
                            baseUrl: WebUri(widget.url),
                            encoding: 'utf-8',
                          )
                        : null,
                    initialUrlRequest: URLRequest(
                      url: WebUri(widget.url),
                      headers: widget.headerMap,
                    ),
                    initialSettings: InAppWebViewSettings(
                      useShouldOverrideUrlLoading: true,
                      mediaPlaybackRequiresUserGesture: false,
                      // 对应原项目 initWebView Line 176-178: headerMap[AppConst.UA_NAME]?.let { userAgentString = it }
                      userAgent: widget.headerMap['User-Agent'],
                      // 修复2d: 补全 WebSettings 配置（对应原项目 Line 162-179）
                      // 对应原项目 setDarkeningAllowed(AppConfig.isNightTheme) Line 167
                      // Flutter 中使用 forceDark 实现夜间模式暗化
                      forceDark: AppConfig.instance.isNightTheme
                          ? ForceDark.ON
                          : ForceDark.OFF,
                      // 对应原项目 mixedContentMode = WebSettings.MIXED_CONTENT_ALWAYS_ALLOW Line 168
                      // Flutter 中使用 MixedContentMode.MIXED_CONTENT_ALWAYS_ALLOW 允许混合内容
                      mixedContentMode:
                          MixedContentMode.MIXED_CONTENT_ALWAYS_ALLOW,
                      // 修复2a: 启用下载监听（对应原项目 setDownloadListener Line 203-209）
                      useOnDownloadStart: true,
                    ),
                    onWebViewCreated: (controller) {
                      _controller = controller;
                    },
                    onLoadStart: (controller, url) {
                      setState(() {
                        _currentUrl = url?.toString() ?? '';
                        _progress = 0;
                      });
                    },
                    onLoadStop: (controller, url) async {
                      setState(() {
                        _progress = 1.0;
                      });

                      // 对应原项目 onPageFinished Line 288-310
                      // 1. 更新页面标题（对应原项目 Line 294-299）
                      try {
                        final title = await controller.getTitle();
                        if (title != null &&
                            title.isNotEmpty &&
                            title != url.toString()) {
                          setState(() {
                            _pageTitle = title;
                          });
                        }
                      } catch (e) {
                        AppLog().put('WebView: 获取页面标题失败: $e');
                      }

                      // 2. 保存 Cookie（对应原项目 Line 290-293: CookieStore.setCookie）
                      try {
                        if (url != null) {
                          final cookieManager = CookieManager.instance();
                          final cookies = await cookieManager.getCookies(
                            url: url,
                          );
                          if (cookies.isNotEmpty) {
                            final cookieStr = cookies
                                .map((c) => '${c.name}=${c.value}')
                                .join('; ');
                            // 对应原项目 CookieStore.setCookie(url, cookieManager.getCookie(url))
                            cookieStore.setCookie(url.toString(), cookieStr);
                            AppLog().put(
                              'WebView: 保存 Cookie: ${cookieStr.length} 字符',
                            );
                          }
                        }
                      } catch (e) {
                        AppLog().put('WebView: 保存 Cookie 失败: $e');
                      }

                      // 3. 注入 JavaScript 检测 Cloudflare 挑战（对应原项目 Line 300-308）
                      try {
                        final result = await controller.evaluateJavascript(
                          source: '!!window._cf_chl_opt',
                        );

                        if (result == true || result == 'true') {
                          // 检测到 Cloudflare 挑战
                          _isCloudflareChallenge = true;
                          AppLog().put('WebView: 检测到 Cloudflare 挑战');
                        } else if (_isCloudflareChallenge &&
                            widget.saveResult == true) {
                          // Cloudflare 挑战已完成，自动保存验证结果
                          AppLog().put('WebView: Cloudflare 挑战完成，自动保存验证结果');
                          await _autoSaveVerificationResult(controller);
                        }
                      } catch (e) {
                        AppLog().put('WebView: 检测 Cloudflare 挑战失败: $e');
                      }
                    },
                    onProgressChanged: (controller, progress) {
                      setState(() {
                        _progress = progress / 100;
                      });
                      // 加载完成后刷新「后退/前进」可用性
                      if (progress >= 100) unawaited(_updateNavState());
                    },
                    shouldOverrideUrlLoading: (controller, navigationAction) async {
                      final url = navigationAction.request.url;
                      if (url != null) {
                        final scheme = url.scheme.toLowerCase();
                        // 对应原项目 shouldOverrideUrlLoading Line 312-331
                        if (scheme == 'http' || scheme == 'https') {
                          // http/https 协议，允许加载（对应原项目 Line 314-316）
                          setState(() {
                            _currentUrl = url.toString();
                          });
                          return NavigationActionPolicy.ALLOW;
                        }
                        if (scheme == 'legado' || scheme == 'yuedu') {
                          // 拦截 legado:// 和 yuedu:// scheme，跳转到 OnLineImportActivity
                          // （对应原项目 Line 318-323）
                          if (mounted) {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (context) =>
                                    OnLineImportActivity(url: url.toString()),
                              ),
                            );
                          }
                          return NavigationActionPolicy.CANCEL;
                        }
                        // 修复2c: 非 http/https 协议，弹出确认对话框（对应原项目 Line 325-330）
                        // 原项目逻辑: binding.root.longSnackbar(R.string.jump_to_another_app, R.string.confirm) { openUrl(url) }
                        if (mounted) {
                          _showJumpConfirmSnackBar(url.toString());
                        }
                        return NavigationActionPolicy.CANCEL;
                      }
                      return NavigationActionPolicy.ALLOW;
                    },
                    // 修复2a: 下载监听（对应原项目 setDownloadListener Line 203-209）
                    // 原项目逻辑:
                    //   var fileName = URLUtil.guessFileName(downloadUrl, contentDisposition, null)
                    //   fileName = URLDecoder.decode(fileName, "UTF-8")
                    //   binding.llView.longSnackbar(fileName, getString(R.string.action_download)) {
                    //     Download.start(this, downloadUrl, fileName)
                    //   }
                    onDownloadStartRequest: (controller, request) async {
                      final downloadUrl = request.url.toString();
                      // 对应原项目 URLUtil.guessFileName(downloadUrl, contentDisposition, null)
                      var fileName =
                          request.suggestedFilename ??
                          Uri.tryParse(downloadUrl)?.pathSegments.lastOrNull ??
                          downloadUrl;
                      // 对应原项目 WebViewActivity.kt:205 URLDecoder.decode(fileName, "UTF-8")
                      // 是 java.net.URLDecoder，会把 '+' 解成空格；Uri.decodeComponent 不认 '+'
                      try {
                        fileName = UrlEncoder.javaUrlDecode(fileName);
                      } catch (_) {
                        // 解码失败使用原始文件名
                      }
                      if (!mounted) return;
                      // 对应原项目 binding.llView.longSnackbar(fileName, getString(R.string.action_download)) { Download.start(...) }
                      AppToast.showActionContext(
                        context,
                        message: fileName,
                        actionLabel: 'action_download'.getString(context),
                        duration: const Duration(seconds: 10),
                        bottomMargin: 56,
                        onAction: () {
                          // 对应原项目 Download.start(this, downloadUrl, fileName)
                          unawaited(
                            Download().start(
                              url: downloadUrl,
                              fileName: fileName,
                              onProgress: (progress) {
                                AppLog().put('WebView: 下载进度 $progress%');
                              },
                              onComplete: (path) {
                                AppLog().put('WebView: 下载完成 $path');
                              },
                              onError: (error) {
                                AppLog().put('WebView: 下载失败 $error');
                              },
                            ),
                          );
                        },
                      );
                    },
                    // 对应原项目 onReceivedSslError handler?.proceed() Line 334-341
                    onReceivedServerTrustAuthRequest:
                        (controller, challenge) async {
                          return ServerTrustAuthResponse(
                            action: ServerTrustAuthResponseAction.PROCEED,
                          );
                        },
                    // 对应原项目 setOnLongClickListener 检测 IMAGE_TYPE 保存图片功能
                    // 对应原项目 WebViewActivity.initWebView Line 181-202
                    onLongPressHitTestResult: (controller, hitTestResult) {
                      final imgSrc = hitTestResult.extra;
                      if (imgSrc == null || imgSrc.isEmpty) return;

                      // 对应原项目 HitTestResult.IMAGE_TYPE || SRC_IMAGE_ANCHOR_TYPE
                      if (hitTestResult.type ==
                              InAppWebViewHitTestResultType.IMAGE_TYPE ||
                          hitTestResult.type ==
                              InAppWebViewHitTestResultType
                                  .SRC_IMAGE_ANCHOR_TYPE) {
                        // 对应原项目 selector 弹出选择对话框
                        unawaited(
                          showModalBottomSheet(
                            context: context,
                            builder: (sheetContext) => SafeArea(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  // 对应原项目 SelectItem(getString(R.string.action_save), "save")
                                  ListTile(
                                    leading: const Icon(Icons.save),
                                    title: Text(
                                      'save_image'.getString(context),
                                    ),
                                    onTap: () {
                                      Navigator.pop(sheetContext);
                                      unawaited(_saveImage(imgSrc));
                                    },
                                  ),
                                  // 对应原项目 SelectItem(getString(R.string.select_folder), "selectFolder")
                                  ListTile(
                                    leading: const Icon(Icons.folder),
                                    title: Text(
                                      'select_folder'.getString(context),
                                    ),
                                    onTap: () {
                                      Navigator.pop(sheetContext);
                                      unawaited(_selectFolderAndSave(imgSrc));
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
            // 导航按钮组已改为底部工具栏（见下方 bottomNavigationBar），
            // 不再悬浮在内容之上。
          ],
        ),
        // 导航作为底部工具栏：占独立空间，内容区自动上移，不遮挡内容。
        bottomNavigationBar: _buildNavToolbar(context),
      ),
    );
  }

  /// 保存图片到下载目录（对应原项目 saveImage Line 67-84）
  Future<void> _saveImage(String webPic) async {
    try {
      final directory = await DownloadPathHelper.getDownloadDir();

      // 对应原项目 viewModel.saveImage(webPic)
      await _viewModel.saveImage(
        webPic,
        directory.path,
        onSuccess: (msg) {
          if (!mounted) return;
          AppToast.show(context, msg, bottomMargin: 56);
        },
        onError: (msg) {
          if (!mounted) return;
          AppToast.show(context, msg, bottomMargin: 56);
        },
      );
    } catch (e) {
      AppLog().put('保存图片失败: $e');
      if (!mounted) return;
      AppToast.show(
        context,
        AppI18n.tFormat('save_image_failed_format', [e]),
        bottomMargin: 56,
      );
    }
  }

  /// 选择文件夹并保存图片（对应原项目 selectSaveFolder Line 203-213）
  Future<void> _selectFolderAndSave(String webPic) async {
    try {
      // 对应原项目 selectSaveFolder: 使用 file_selector 的 getDirectoryPath 选择文件夹
      final String? selectedPath = await getDirectoryPath();
      if (selectedPath == null) return;

      // 对应原项目 viewModel.saveImage(webPic, path)
      await _viewModel.saveImage(
        webPic,
        selectedPath,
        onSuccess: (msg) {
          if (!mounted) return;
          AppToast.show(context, msg, bottomMargin: 56);
        },
        onError: (msg) {
          if (!mounted) return;
          AppToast.show(context, msg, bottomMargin: 56);
        },
      );
    } catch (e) {
      AppLog().put('选择文件夹保存图片失败: $e');
      if (!mounted) return;
      AppToast.show(
        context,
        AppI18n.tFormat('select_folder_save_image_failed_format', [e]),
        bottomMargin: 56,
      );
    }
  }

  /// 是否可后退 / 前进（用于禁用导航按钮，而不是点击后才提示）
  bool _canGoBack = false;
  bool _canGoForward = false;

  Future<void> _updateNavState() async {
    final controller = _controller;
    if (controller == null) return;
    final back = await controller.canGoBack();
    final forward = await controller.canGoForward();
    if (!mounted) return;
    setState(() {
      _canGoBack = back;
      _canGoForward = forward;
    });
  }

  /// 底部导航工具栏：后退 / 前进 / 历史记录
  ///
  /// 作为 Scaffold 的 bottomNavigationBar，占据独立空间（内容区自动上移），
  /// 不遮挡内容；按钮靠左排列。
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
          // 无上一页/下一页时置灰不可点，不再点击后弹提示
          // （提示出现在底部会遮挡工具栏）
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

  Future<void> _goForward() async {
    final controller = _controller;
    if (controller == null) return;
    if (await controller.canGoForward()) {
      await controller.goForward();
      await _updateNavState();
    }
  }

  /// 显示浏览历史，点击可跳转到对应条目
  Future<void> _showHistory(BuildContext context) async {
    final controller = _controller;
    if (controller == null) return;
    final history = await controller.getCopyBackForwardList();
    final items = history?.list ?? [];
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

  /// 返回上一页（仅回退 WebView 历史，不退出页面）
  ///
  /// 与「关闭」区分：关闭是完全退出页面，不回退历史。
  Future<void> _goBack() async {
    final controller = _controller;
    if (controller == null) return;
    if (await controller.canGoBack()) {
      await controller.goBack();
      await _updateNavState();
      return;
    }
    if (mounted) {
      AppToast.show(
        context,
        'no_prev_page'.getString(context),
        bottomMargin: 56,
      );
    }
  }

  /// 处理返回按钮（对应原项目 onBackPressedDispatcher Line 81-96）
  Future<void> _handleBackButton() async {
    // 1. 如果全屏模式，先退出全屏
    if (_isFullScreen) {
      _toggleFullScreen();
      return;
    }

    // 2. 如果 WebView 可以后退，则后退（对应原项目 Line 85-89）
    if (_controller != null) {
      final canGoBack = await _controller!.canGoBack();
      if (canGoBack) {
        unawaited(_controller!.goBack());
        return;
      }
    }

    // 3. 关闭页面
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  /// 显示跳转外部应用确认 SnackBar（对应原项目 Line 325-330）
  ///
  /// 原项目逻辑: binding.root.longSnackbar(R.string.jump_to_another_app, R.string.confirm) { openUrl(url) }
  /// Flutter 中使用 SnackBar 实现长按提示，用户点击"确认"后用外部浏览器打开
  void _showJumpConfirmSnackBar(String url) {
    AppToast.showActionContext(
      context,
      message: AppI18n.t('jump_to_other_app'),
      actionLabel: 'confirm'.getString(context),
      duration: const Duration(seconds: 10),
      bottomMargin: 56,
      onAction: () async {
        // 对应原项目 openUrl(url)
        try {
          final uri = Uri.parse(url);
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          } else {
            if (mounted) {
              AppToast.show(
                context,
                AppI18n.tFormat('cannot_open_link_format', [url]),
                bottomMargin: 56,
              );
            }
          }
        } catch (e) {
          AppLog().put('WebView: 打开外部链接失败: $e');
        }
      },
    );
  }

  /// 菜单选择处理（对应原项目 WebViewActivity.onCompatOptionsItemSelected Line 112-146）
  Future<void> _onMenuSelected(String value) async {
    switch (value) {
      // 在浏览器中打开（对应原项目 Line 114: openUrl(viewModel.baseUrl)）
      case 'open_in_browser':
        final url = _currentUrl.isNotEmpty ? _currentUrl : widget.url;
        try {
          final uri = Uri.parse(url);
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          } else {
            if (mounted) {
              AppToast.show(
                context,
                AppI18n.tFormat('cannot_open_url_format', [url]),
                bottomMargin: 56,
              );
            }
          }
        } catch (e) {
          if (mounted) {
            AppToast.show(
              context,
              AppI18n.tFormat('open_browser_failed_format', [e]),
              bottomMargin: 56,
            );
          }
        }
        break;

      // 复制URL（对应原项目 Line 115: sendToClip(viewModel.baseUrl)）
      case 'copy_url':
        final url = _currentUrl.isNotEmpty ? _currentUrl : widget.url;
        await Clipboard.setData(ClipboardData(text: url));
        if (mounted) {
          AppToast.show(context, AppI18n.t('url_copied'), bottomMargin: 56);
        }
        break;

      // 全屏（对应原项目 Line 126: toggleFullScreen()）
      case 'full_screen':
        _toggleFullScreen();
        break;

      // 禁用书源（对应原项目 Line 127-131）
      case 'disable_source':
        try {
          await SourceHelp.enableSource(
            widget.sourceKey,
            isBookSource: true,
            enable: false,
          );
          if (mounted) {
            AppToast.show(
              context,
              AppI18n.t('source_disabled'),
              bottomMargin: 56,
            );
            Navigator.of(context).pop();
          }
        } catch (e) {
          if (mounted) {
            AppToast.show(
              context,
              AppI18n.tFormat('disable_source_failed_format', [e]),
              bottomMargin: 56,
            );
          }
        }
        break;

      // 删除书源（对应原项目 Line 133-143）
      // alert(R.string.draw) { setMessage(R.string.sure_del + "\n" + viewModel.sourceName) ... }
      case 'delete_source':
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('draw'.getString(context)),
            content: Text(
              AppI18n.tFormat('confirm_delete_source_format', [
                widget.sourceName,
              ]),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text('no'.getString(context)),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text('yes'.getString(context)),
              ),
            ],
          ),
        );
        if (confirmed == true) {
          try {
            await SourceHelp.deleteSource(widget.sourceKey, 0);
            if (mounted) {
              AppToast.show(
                context,
                AppI18n.t('source_deleted'),
                bottomMargin: 56,
              );
              Navigator.of(context).pop();
            }
          } catch (e) {
            if (mounted) {
              AppToast.show(
                context,
                AppI18n.tFormat('delete_source_failed_format', [e]),
                bottomMargin: 56,
              );
            }
          }
        }
        break;
    }
  }

  /// 完成按钮处理（对应原项目 menu_ok Line 116-124）
  /// 如果 sourceVerificationEnable（saveResult），自动保存验证结果；否则直接关闭
  Future<void> _onOkPressed() async {
    if (widget.saveResult == true && _controller != null) {
      // 对应原项目: viewModel.saveVerificationResult(binding.webView) { finish() }
      await _autoSaveVerificationResult(_controller!);
    } else {
      // 对应原项目: finish()
      if (mounted) {
        Navigator.of(context).pop();
      }
    }
  }

  /// 切换全屏模式（对应原项目 toggleFullScreen Line 149-159）
  void _toggleFullScreen() {
    setState(() {
      _isFullScreen = !_isFullScreen;
    });

    // 对应原项目 toggleSystemBar(!isFullScreen)
    if (_isFullScreen) {
      // 全屏模式：隐藏系统状态栏和导航栏
      unawaited(
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
      );
    } else {
      // 非全屏模式：恢复系统 UI
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    }
  }

  /// 自动保存验证结果（对应原项目 saveVerificationResult Line 96-124）
  Future<void> _autoSaveVerificationResult(
    InAppWebViewController controller,
  ) async {
    if (widget.saveResult != true) {
      // 不需要保存结果，直接关闭
      if (mounted) {
        Navigator.of(context).pop();
      }
      return;
    }

    try {
      String htmlContent;

      if (widget.refetchAfterSuccess == true) {
        // 重新获取页面内容（对应原项目 Line 100-113）
        AppLog().put('WebView: 重新获取页面内容');

        try {
          // 1. 从数据库获取书源
          final bookSource = await appDb.bookSourceDao.getBookSource(
            widget.sourceKey,
          );

          if (bookSource != null) {
            // 2. 使用 AnalyzeUrl 重新获取页面内容
            final analyzeUrl = AnalyzeUrl(
              mUrl: widget.url,
              source: bookSource,
              headerMapF: {}, // 空 headerMap，AnalyzeUrl 会从书源中获取
            );

            // 3. 发送 HTTP 请求获取页面内容
            final response = await analyzeUrl.getStrResponseAwait(
              useWebViewParam: false, // 不使用 WebView，直接 HTTP 请求
            );

            htmlContent = response.body ?? '';
            AppLog().put(
              'WebView: 通过 AnalyzeUrl 重新获取成功 (${htmlContent.length} 字符)',
            );
          } else {
            // 书源不存在，降级为 JavaScript 获取
            AppLog().put('WebView: 书源不存在，降级为 JavaScript 获取');
            final result = await controller.evaluateJavascript(
              source: 'document.documentElement.outerHTML',
            );
            htmlContent = result?.toString() ?? '';
          }
        } catch (e) {
          AppLog().put('WebView: AnalyzeUrl 重新获取失败: $e，降级为 JavaScript 获取');
          // 降级为 JavaScript 获取
          final result = await controller.evaluateJavascript(
            source: 'document.documentElement.outerHTML',
          );
          htmlContent = result?.toString() ?? '';
        }
      } else {
        // 通过 JavaScript 获取当前页面 HTML（对应原项目 Line 115-122）
        final result = await controller.evaluateJavascript(
          source: 'document.documentElement.outerHTML',
        );
        htmlContent = result?.toString() ?? '';
      }

      // 清理 HTML 字符串（去除转义字符）
      htmlContent = htmlContent.replaceAll('\\"', '"').replaceAll('\\n', '\n');

      // 保存验证结果
      SourceVerificationHelp.setResult(widget.sourceKey, htmlContent);

      AppLog().put('WebView: 验证结果已保存 (${htmlContent.length} 字符)');

      // 关闭页面
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      AppLog().put('WebView: 自动保存验证结果失败: $e');
      if (mounted) {
        AppToast.show(
          context,
          AppI18n.tFormat('auto_save_failed_format', [e]),
          bottomMargin: 56,
        );
      }
    }
  }
}

/// 导航到 WebView 验证页面
///
/// [context] BuildContext
/// [url] URL
/// [title] 标题
/// [sourceKey] 源的键
/// [sourceName] 源名称
/// [saveResult] 是否保存结果
/// [refetchAfterSuccess] 成功后是否重新获取
/// [headerMap] 请求头
/// [html] HTML 内容（POST 请求时使用，对应原项目 loadDataWithBaseURL Line 78）
Future<void> navigateToWebViewVerification({
  required BuildContext context,
  required String url,
  required String title,
  required String sourceKey,
  required String sourceName,
  bool? saveResult = false,
  bool? refetchAfterSuccess = true,
  Map<String, String> headerMap = const {},
  String? html,
}) async {
  await Navigator.of(context).push(
    MaterialPageRoute(
      builder: (context) => WebViewVerificationPage(
        url: url,
        title: title,
        sourceKey: sourceKey,
        sourceName: sourceName,
        saveResult: saveResult,
        refetchAfterSuccess: refetchAfterSuccess,
        headerMap: headerMap,
        html: html,
      ),
    ),
  );
}
