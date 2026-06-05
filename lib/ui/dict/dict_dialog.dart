/// 词典对话框 - 对应原 Android 项目的 DictDialog.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'dict_view_model.dart';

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
      ref.read(dictViewModelProvider.notifier).initData().then((_) {
        final state = ref.read(dictViewModelProvider);
        if (state.enabledRules.isNotEmpty && mounted) {
          setState(() {
            _tabController = TabController(
              length: state.enabledRules.length,
              vsync: this,
            );
            _tabController.addListener(_onTabSelected);
          });
        }
      });
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _onTabSelected() {
    if (_tabController.indexIsChanging) return;

    final state = ref.read(dictViewModelProvider);
    if (_tabController.index < state.enabledRules.length) {
      final dictRule = state.enabledRules[_tabController.index];
      ref.read(dictViewModelProvider.notifier).dict(dictRule, widget.word);
    }
  }

  /// 根据内容类型构建结果展示 Widget
  /// 包含 HTML 标签时使用 InAppWebView 渲染，纯文本使用 SelectableText
  /// 对应原项目 binding.tvDict.setHtml(it) 使用 Html.fromHtml 渲染
  Widget _buildResultContent(String result) {
    if (_containsHtmlTags(result)) {
      return InAppWebView(
        initialData: InAppWebViewInitialData(
          data: result,
          mimeType: 'text/html',
          encoding: 'utf-8',
        ),
        initialSettings: InAppWebViewSettings(
          javaScriptEnabled: false,
          supportZoom: false,
          useWideViewPort: false,
          transparentBackground: true,
        ),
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
    final state = ref.watch(dictViewModelProvider);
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
                            '暂无词典结果',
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
