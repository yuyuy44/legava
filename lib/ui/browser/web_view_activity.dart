/// WebView 验证页面
///
/// 用于显示网页并处理验证
///
/// 对应原项目: io.legado.app.ui.browser.WebViewActivity
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:file_selector/file_selector.dart';
import 'package:path_provider/path_provider.dart';
import 'package:legado_flutter/constants/app_log.dart';
import 'package:legado_flutter/helpers/http/cookie_store.dart';
import 'package:legado_flutter/helpers/source/source_verification_help.dart';
import 'package:legado_flutter/helpers/source/source_help.dart';
import 'package:legado_flutter/models/analyze_rule/analyze_url.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/ui/association/on_line_import_activity.dart';
import 'package:legado_flutter/ui/browser/web_view_model.dart';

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

  const WebViewVerificationPage({
    super.key,
    required this.url,
    required this.title,
    required this.sourceKey,
    required this.sourceName,
    this.saveResult = false,
    this.refetchAfterSuccess = true,
    this.headerMap = const {},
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
  final WebViewModel _viewModel = WebViewModel();

  @override
  void dispose() {
    // 对应原项目 finish() 中调用 SourceVerificationHelp.checkResult
    if (widget.sourceKey.isNotEmpty) {
      SourceVerificationHelp.checkResult(widget.sourceKey);
    }
    // 退出全屏模式，恢复系统 UI
    if (_isFullScreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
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
              actions: [
                // 完成按钮（对应原项目 menu_ok，showAsAction="always"，自动保存验证结果或直接关闭）
                IconButton(icon: const Icon(Icons.check), onPressed: _onOkPressed),
                // 更多菜单（对应原项目 web_view.xml）
                PopupMenuButton<String>(
                  onSelected: _onMenuSelected,
                  itemBuilder: (context) => [
                    // 在浏览器中打开（对应原项目 menu_open_in_browser）
                    const PopupMenuItem(
                      value: 'open_in_browser',
                      child: Row(
                        children: [
                          Icon(Icons.open_in_browser),
                          SizedBox(width: 8),
                          Text('在浏览器中打开'),
                        ],
                      ),
                    ),
                    // 复制URL（对应原项目 menu_copy_url）
                    const PopupMenuItem(
                      value: 'copy_url',
                      child: Row(
                        children: [
                          Icon(Icons.content_copy),
                          SizedBox(width: 8),
                          Text('复制URL'),
                        ],
                      ),
                    ),
                    // 全屏（对应原项目 menu_full_screen）
                    PopupMenuItem(
                      value: 'full_screen',
                      child: Row(
                        children: [
                          Icon(_isFullScreen
                              ? Icons.fullscreen_exit
                              : Icons.fullscreen),
                          const SizedBox(width: 8),
                          Text(_isFullScreen ? '退出全屏' : '全屏'),
                        ],
                      ),
                    ),
                    // 禁用书源（对应原项目 menu_disable_source，visible=false 默认隐藏）
                    if (widget.sourceKey.isNotEmpty)
                      const PopupMenuItem(
                        value: 'disable_source',
                        child: Row(
                          children: [
                            Icon(Icons.block),
                            SizedBox(width: 8),
                            Text('禁用书源'),
                          ],
                        ),
                      ),
                    // 删除书源（对应原项目 menu_delete_source，visible=false 默认隐藏）
                    if (widget.sourceKey.isNotEmpty)
                      const PopupMenuItem(
                        value: 'delete_source',
                        child: Row(
                          children: [
                            Icon(Icons.delete),
                            SizedBox(width: 8),
                            Text('删除书源'),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
      body: Column(
        children: [
          // 进度条
          if (_progress < 1.0) LinearProgressIndicator(value: _progress),

          // WebView
          Expanded(
            child: InAppWebView(
              initialUrlRequest: URLRequest(url: WebUri(widget.url)),
              initialSettings: InAppWebViewSettings(
                javaScriptEnabled: true,
                useShouldOverrideUrlLoading: true,
                mediaPlaybackRequiresUserGesture: false,
                // 对应原项目 initWebView Line 176-178: headerMap[AppConst.UA_NAME]?.let { userAgentString = it }
                userAgent: widget.headerMap['User-Agent'],
                // 对应原项目：builtInZoomControls = true, displayZoomControls = false
                supportZoom: true,
                builtInZoomControls: true,
                displayZoomControls: false,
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
                    final cookies = await cookieManager.getCookies(url: url);
                    if (cookies.isNotEmpty) {
                      final cookieStr = cookies
                          .map((c) => '${c.name}=${c.value}')
                          .join('; ');
                      // 对应原项目 CookieStore.setCookie(url, cookieManager.getCookie(url))
                      cookieStore.setCookie(url.toString(), cookieStr);
                      AppLog().put('WebView: 保存 Cookie: ${cookieStr.length} 字符');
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
              },
              shouldOverrideUrlLoading: (controller, navigationAction) async {
                final url = navigationAction.request.url;
                if (url != null) {
                  final scheme = url.scheme.toLowerCase();
                  // 对应原项目 shouldOverrideUrlLoading Line 312-331
                  if (scheme == 'legado' || scheme == 'yuedu') {
                    // 拦截 legado:// 和 yuedu:// scheme，跳转到 OnLineImportActivity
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
                  if (scheme != 'http' && scheme != 'https') {
                    // 非 http/https 协议，尝试用外部浏览器打开
                    try {
                      final uri = Uri.parse(url.toString());
                      if (await canLaunchUrl(uri)) {
                        await launchUrl(uri, mode: LaunchMode.externalApplication);
                      }
                    } catch (e) {
                      AppLog().put('WebView: 打开外部链接失败: $e');
                    }
                    return NavigationActionPolicy.CANCEL;
                  }
                  setState(() {
                    _currentUrl = url.toString();
                  });
                }
                return NavigationActionPolicy.ALLOW;
              },
              // 对应原项目 onReceivedSslError handler?.proceed() Line 334-341
              onReceivedServerTrustAuthRequest: (controller, challenge) async {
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
                  showModalBottomSheet(
                    context: context,
                    builder: (sheetContext) => SafeArea(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // 对应原项目 SelectItem(getString(R.string.action_save), "save")
                          ListTile(
                            leading: const Icon(Icons.save),
                            title: const Text('保存图片'),
                            onTap: () {
                              Navigator.pop(sheetContext);
                              _saveImage(imgSrc);
                            },
                          ),
                          // 对应原项目 SelectItem(getString(R.string.select_folder), "selectFolder")
                          ListTile(
                            leading: const Icon(Icons.folder),
                            title: const Text('选择文件夹'),
                            onTap: () {
                              Navigator.pop(sheetContext);
                              _selectFolderAndSave(imgSrc);
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                }
              },
            ),
          ),
        ],
      ),
    ),
    );
  }

  /// 保存图片到下载目录（对应原项目 saveImage Line 67-84）
  Future<void> _saveImage(String webPic) async {
    try {
      final messenger = ScaffoldMessenger.of(context);
      final directory = await getDownloadsDirectory();
      if (directory == null) {
        if (!mounted) return;
        messenger.showSnackBar(const SnackBar(content: Text('无法获取下载目录')));
        return;
      }

      // 对应原项目 viewModel.saveImage(webPic)
      await _viewModel.saveImage(
        webPic,
        directory.path,
        onSuccess: (msg) {
          if (!mounted) return;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(msg)));
        },
        onError: (msg) {
          if (!mounted) return;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(msg)));
        },
      );
    } catch (e) {
      AppLog().put('保存图片失败: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('保存图片失败: $e')));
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
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(msg)));
        },
        onError: (msg) {
          if (!mounted) return;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(msg)));
        },
      );
    } catch (e) {
      AppLog().put('选择文件夹保存图片失败: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('选择文件夹保存图片失败: $e')));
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
        _controller!.goBack();
        return;
      }
    }

    // 3. 关闭页面
    if (mounted) {
      Navigator.of(context).pop();
    }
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
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text('无法打开 URL: $url')));
            }
          }
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text('打开浏览器失败: $e')));
          }
        }
        break;

      // 复制URL（对应原项目 Line 115: sendToClip(viewModel.baseUrl)）
      case 'copy_url':
        final url = _currentUrl.isNotEmpty ? _currentUrl : widget.url;
        await Clipboard.setData(ClipboardData(text: url));
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('已复制URL')));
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
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text('已禁用书源')));
            Navigator.of(context).pop();
          }
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text('禁用书源失败: $e')));
          }
        }
        break;

      // 删除书源（对应原项目 Line 133-143）
      case 'delete_source':
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('删除书源'),
            content: Text('确定要删除书源 "${widget.sourceName}" 吗？'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('取消'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                style: TextButton.styleFrom(foregroundColor: Colors.red),
                child: const Text('删除'),
              ),
            ],
          ),
        );
        if (confirmed == true) {
          try {
            await SourceHelp.deleteSource(widget.sourceKey, 0);
            if (mounted) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('已删除书源')));
              Navigator.of(context).pop();
            }
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text('删除书源失败: $e')));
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
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      // 非全屏模式：恢复系统 UI
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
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
            AppLog().put('WebView: 通过 AnalyzeUrl 重新获取成功 (${htmlContent.length} 字符)');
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
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('自动保存失败: $e')));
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
Future<void> navigateToWebViewVerification({
  required BuildContext context,
  required String url,
  required String title,
  required String sourceKey,
  required String sourceName,
  bool? saveResult = false,
  bool? refetchAfterSuccess = true,
  Map<String, String> headerMap = const {},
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
      ),
    ),
  );
}
