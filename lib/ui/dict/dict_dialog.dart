/// 词典对话框 - 对应原 Android 项目的 DictDialog.kt
library;

import 'dart:async';

import '../../constants/app_schemes.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_all/webview_all.dart';
import 'package:legava/helpers/webview/webview_utils.dart';
import 'package:url_launcher/url_launcher.dart';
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
  /// 导航拦截：legado/yuedu 跳导入页，其它 scheme 交系统
  Future<NavigationDecision> _handleNavigationRequest(
    NavigationRequest request,
  ) async {
    // 子框架（iframe/广告）交给 WebView 自己处理：iOS 的 WKWebView 会对
    // 每个子框架都回调，若在这里拦截或弹提示，会拖慢词典页加载。
    if (!shouldHandleNavigationRequest(request)) {
      return NavigationDecision.navigate;
    }
    final uri = Uri.tryParse(request.url);
    if (uri == null) return NavigationDecision.navigate;
    final scheme = uri.scheme.toLowerCase();
    if (isInternalScheme(scheme)) {
      if (mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => OnLineImportActivity(url: request.url),
          ),
        );
      }
      return NavigationDecision.prevent;
    }
    if (scheme == 'http' || scheme == 'https') {
      return NavigationDecision.navigate;
    }
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (_) {}
    return NavigationDecision.prevent;
  }

  Widget _buildResultContent(String result) {
    if (_containsHtmlTags(result)) {
      return SimpleHtmlWebView(
        html: result,
        javaScriptEnabled: false,
        onNavigationRequest: _handleNavigationRequest,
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
