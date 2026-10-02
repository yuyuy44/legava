/// 词典对话框 - 对应原 Android 项目的 DictDialog.kt
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:legava/helpers/webview_env.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'dict_view_model.dart';
import '../association/on_line_import_activity.dart';

/// 判断字符串是否包含 HTML 标签
bool _containsHtmlTags(String text) {
  final htmlTagRegex = RegExp(r'<[a-zA-Z][^>]*>');
  return htmlTagRegex.hasMatch(text);
}

/// 词典对话框
class DictDialog extends ConsumerStatefulWidget {
  final String word;

  const DictDialog({super.key, required this.word});

  @override
  ConsumerState<DictDialog> createState() => _DictDialogState();
}

class _DictDialogState extends ConsumerState<DictDialog>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 0, vsync: this);

    // 初始化数据
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(
        ref.read(dictViewModelProvider(widget.word).notifier).initData().then((
          _,
        ) {
          final state = ref.read(dictViewModelProvider(widget.word));
          if (state.enabledRules.isNotEmpty && mounted) {
            // 释放旧的 TabController，避免资源泄漏
            _tabController.dispose();
            setState(() {
              _tabController = TabController(
                length: state.enabledRules.length,
                vsync: this,
              );
              _tabController.addListener(_onTabSelected);
            });
            // 首个词典自动查询 - 显式传入索引 0，绕过 indexIsChanging 检查
            _onTabSelected(0);
          }
        }),
      );
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _onTabSelected([int? explicitIndex]) {
    // 如果没有显式指定索引，使用 TabController 的当前索引
    // 显式指定索引时跳过 indexIsChanging 检查（用于手动触发首次查询）
    if (explicitIndex == null && _tabController.indexIsChanging) return;

    final state = ref.read(dictViewModelProvider(widget.word));
    final tabIndex = explicitIndex ?? _tabController.index;
    if (tabIndex < state.enabledRules.length) {
      final dictRule = state.enabledRules[tabIndex];
      unawaited(
        ref.read(dictViewModelProvider(widget.word).notifier).dict(dictRule),
      );
    }
  }

  /// 根据内容类型构建结果展示 Widget
  /// 包含 HTML 标签时使用 InAppWebView 渲染，纯文本使用 SelectableText
  /// 对应原项目 binding.tvDict.setHtml(it) 使用 Html.fromHtml 渲染
  Widget _buildResultContent(String result) {
    if (_containsHtmlTags(result)) {
      return InAppWebView(
        webViewEnvironment: WebViewEnv.instance,
        initialData: InAppWebViewInitialData(data: result, encoding: 'utf-8'),
        initialSettings: InAppWebViewSettings(
          javaScriptEnabled: false,
          supportZoom: false,
          useWideViewPort: false,
          transparentBackground: true,
          useShouldOverrideUrlLoading: true,
        ),
        shouldOverrideUrlLoading: (controller, navigationAction) async {
          final url = navigationAction.request.url;
          if (url != null) {
            final scheme = url.scheme.toLowerCase();
            // 拦截 legado:// 和 yuedu:// scheme，导航到在线导入页面
            // 对应原项目 WebViewActivity.shouldOverrideUrlLoading
            if (scheme == 'legado' || scheme == 'yuedu') {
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
            // 非 http/https 协议，尝试用外部浏览器打开
            if (scheme != 'http' && scheme != 'https') {
              try {
                final uri = Uri.parse(url.toString());
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              } catch (_) {}
              return NavigationActionPolicy.CANCEL;
            }
          }
          return NavigationActionPolicy.ALLOW;
        },
        // 对应原项目 onReceivedSslError handler?.proceed()
        onReceivedServerTrustAuthRequest: (controller, challenge) async {
          return ServerTrustAuthResponse(
            action: ServerTrustAuthResponseAction.PROCEED,
          );
        },
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: SelectableText(
        result,
        style: Theme.of(context).textTheme.bodyMedium,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(dictViewModelProvider(widget.word));
    final screenSize = MediaQuery.of(context).size;

    // 对应原项目 setLayout(MATCH_PARENT, WRAP_CONTENT)
    return Dialog(
      child: SizedBox(
        width: screenSize.width * 0.9,
        height: screenSize.height * 0.8,
        child: Column(
          children: [
            // TabBar
            if (state.enabledRules.isNotEmpty)
              TabBar(
                controller: _tabController,
                isScrollable: state.enabledRules.length > 4,
                tabAlignment: state.enabledRules.length <= 4
                    ? TabAlignment.fill
                    : TabAlignment.start,
                tabs: state.enabledRules
                    .map((rule) => Tab(text: rule.name))
                    .toList(),
              ),

            // 内容区域
            Expanded(
              child: state.isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : state.dictResult != null
                  ? _buildResultContent(state.dictResult!)
                  : Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.search_off,
                            size: 64,
                            color: Colors.grey,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'no_dict_result'.getString(context),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
